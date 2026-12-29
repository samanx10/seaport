#!/usr/bin/env node
import { createInterface } from 'node:readline/promises'
import { createService } from './service.mjs'
import { createRequire } from 'node:module'

const { version } = createRequire(import.meta.url)('./package.json')

const help = `Usage: seaport [port] [--json]
       seaport stop <port>
       seaport ui [--no-open]
       seaport tui

List local TCP listeners, inspect a port, or stop its owner.
Use --json for machine-readable output.`

function parsePort(value) {
  if (!/^\d+$/.test(value) || Number(value) < 1 || Number(value) > 65535) {
    throw new Error('Expected a port from 1 to 65535.')
  }
  return Number(value)
}

function safe(text) {
  return text.replace(/[\x00-\x1f\x7f-\x9f]/g, '?')
}

function print(rows) {
  if (!rows.length) {
    console.log('No listening TCP ports found.')
    return
  }
  console.log('PORT    PID      ADDRESS                     PROCESS      FOLDER')
  for (const row of rows) {
    const fields = [
      String(row.port).padEnd(7),
      String(row.pid).padEnd(8),
      row.address.padEnd(27),
      safe(row.name).padEnd(12),
      safe(row.folder ?? '')
    ]
    console.log(fields.join(' ').trimEnd())
  }
}

async function stop(service, port) {
  const rows = (await service.list()).filter(row => row.port === port)
  if (!rows.length) throw new Error(`No listener found on port ${port}.`)
  if (new Set(rows.map(row => row.pid)).size > 1) {
    throw new Error(`Multiple processes own port ${port}. Select one in seaport tui or seaport ui.`)
  }
  if (!process.stdin.isTTY || !process.stdout.isTTY) {
    throw new Error('Stopping a process requires an interactive terminal.')
  }
  const row = rows[0]
  const prompt = createInterface({ input: process.stdin, output: process.stdout })
  try {
    const action = process.platform === 'win32' ? 'Force stop' : 'Stop'
    const answer = await prompt.question(
      `${action} ${safe(row.name)} (PID ${row.pid}) on port ${port}? This affects all its ports. [y/N] `
    )
    if (!/^y(es)?$/i.test(answer.trim())) return console.log('Cancelled.')
    await service.stop(row)
    console.log(`Requested termination of PID ${row.pid}.`)
  } finally {
    prompt.close()
  }
}

async function main(args) {
  if (args.length === 1 && ['--help', '-h'].includes(args[0])) return console.log(help)
  if (args.length === 1 && ['--version', '-v'].includes(args[0])) return console.log(version)
  const service = createService()
  if (args[0] === 'ui' && (args.length === 1 || args.length === 2 && args[1] === '--no-open')) {
    const { startWeb } = await import('./server.mjs')
    return startWeb(service, args.length === 1)
  }
  if (args[0] === 'tui' && args.length === 1) {
    const { runTui } = await import('./tui.mjs')
    return runTui(service)
  }
  if (args[0] === 'stop' && args.length === 2) return stop(service, parsePort(args[1]))
  const json = args.includes('--json')
  const values = args.filter(arg => arg !== '--json')
  if (values.length > 1 || args.length - values.length > 1) throw new Error(help)
  const port = values.length ? parsePort(values[0]) : null
  const rows = (await service.list()).filter(row => port === null || row.port === port)
  if (json) console.log(JSON.stringify(rows))
  else print(rows)
  if (port && !rows.length) process.exitCode = 1
}

try {
  await main(process.argv.slice(2))
} catch (error) {
  console.error(`seaport: ${error.message}`)
  process.exitCode = 1
}
