import test from 'node:test'
import assert from 'node:assert/strict'
import { createServer } from 'node:net'
import { execFile, spawn } from 'node:child_process'
import { once } from 'node:events'
import { promisify } from 'node:util'
import { fileURLToPath } from 'node:url'
import { createService } from '../service.mjs'
import { parseListeners } from '../unix.mjs'
import { parseWindows } from '../windows.mjs'

const run = promisify(execFile)
const bin = fileURLToPath(new URL('../bin.mjs', import.meta.url))
const listener = { port: 3000, pid: 42, name: 'node', address: '127.0.0.1', folder: null }

test('lsof handles multiple sockets, wildcard addresses, and IPv6', () => {
  const fields = [
    'p42', 'cnode', '\nf10', 'tIPv4', 'n127.0.0.1:3000',
    '\nf11', 'tIPv6', 'n[::1]:3001', '\np43', 'cdb', '\nf2', 'tIPv6', 'n*:5432'
  ]
  assert.deepEqual(parseListeners(fields.join('\0')), [
    listener,
    { ...listener, port: 3001, address: '::1' },
    { port: 5432, pid: 43, name: 'db', address: '::', folder: null }
  ])
  assert.deepEqual(parseListeners(''), [])
})

test('Windows handles missing names and no listening sockets', () => {
  assert.deepEqual(parseWindows('[]'), [])
  assert.deepEqual(parseWindows('[{"port":3000,"pid":42,"address":"127.0.0.1","name":null}]'), [
    { ...listener, name: 'Unknown' }
  ])
})

test('shared service sorts rows, hides itself, and rechecks ownership before signalling', async () => {
  const signals = []
  const rows = [{ ...listener, port: 4000 }, listener, { ...listener, pid: process.pid }]
  const service = createService(async () => rows, (...args) => signals.push(args))
  assert.deepEqual(await service.list(), [listener, rows[0]])
  for (const pid of [0, 1, -1, process.pid, '42']) {
    await assert.rejects(service.stop({ ...listener, pid }), /protected/)
  }
  await assert.rejects(service.stop({ ...listener, name: 'Unknown' }), /protected/)
  await assert.rejects(service.stop({ ...listener, name: 'other' }), /changed/)
  await service.stop(listener)
  assert.deepEqual(signals, [[42, 'SIGTERM']])
})

test('CLI rejects invalid port arguments before scanning', async () => {
  for (const port of ['0', '65536', '3000abc', '-1']) {
    await assert.rejects(run(process.execPath, [bin, port]), /Expected a port/)
  }
})

test('CLI finds a live TCP listener and refuses a piped stop', async t => {
  const server = createServer()
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve))
  t.after(() => server.close())
  const port = String(server.address().port)
  const { stdout } = await run(process.execPath, [bin, port, '--json'])
  const rows = JSON.parse(stdout)
  assert.equal(rows.length, 1)
  assert.equal(rows[0].pid, process.pid)
  assert.equal(rows[0].address, '127.0.0.1')
  await assert.rejects(run(process.execPath, [bin, 'stop', port]), /interactive terminal/)
  assert.equal(server.listening, true)
})

test('service stops only a disposable child that still owns its port', { timeout: 30000 }, async t => {
  const child = spawn(process.execPath, ['-e', `
    const server = require('node:net').createServer()
    server.listen(0, '127.0.0.1', () => process.send(server.address().port))
  `], { stdio: ['ignore', 'ignore', 'inherit', 'ipc'] })
  t.after(() => {
    if (child.exitCode === null && child.signalCode === null) child.kill()
  })
  const [port] = await once(child, 'message')
  const service = createService()
  const listener = (await service.list()).find(row => row.port === port && row.pid === child.pid)
  assert.ok(listener)
  const exited = once(child, 'exit')
  await service.stop(listener)
  await exited
  await assert.rejects(service.stop(listener), /changed/)
})
