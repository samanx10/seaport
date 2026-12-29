import { execFile } from 'node:child_process'
import { promisify } from 'node:util'

const run = promisify(execFile)

async function lsof(args) {
  try {
    const { stdout } = await run('lsof', args, { timeout: 10000, maxBuffer: 8 * 1024 * 1024 })
    return stdout
  } catch (error) {
    // lsof exits with status 1 when no files match.
    if (error.code === 1 && !error.stdout && !error.stderr) return ''
    if (error.code === 'ENOENT') throw new Error('Install lsof to scan ports on macOS or Linux.')
    throw error
  }
}

function* files(output) {
  let pid, name, file
  for (const field of output.split('\0')) {
    const record = field.replace(/^\n/, '')
    const tag = record[0]
    const value = record.slice(1)
    if (tag === 'p') pid = Number(value)
    if (tag === 'c') name = value
    if (tag === 'f') file = { pid, name }
    if (tag === 't' && file) file.type = value
    if (tag === 'n' && file) yield { ...file, path: value }
  }
}

export function parseListeners(output) {
  const rows = []
  for (const { pid, name, path, type } of files(output)) {
    const match = /^(.+):(\d+)$/.exec(path)
    if (!match) continue
    const address = match[1] === '*' ? (type === 'IPv6' ? '::' : '0.0.0.0') : match[1].replace(/^\[|\]$/g, '')
    rows.push({ pid, name, address, port: Number(match[2]), folder: null })
  }
  return rows
}

export async function scanUnix() {
  const rows = parseListeners(await lsof(['-nP', '-iTCP', '-sTCP:LISTEN', '-F0pcftn']))
  if (!rows.length) return rows
  const pids = [...new Set(rows.map(row => row.pid))]
  const folders = new Map()
  const output = await lsof(['-a', '-p', pids.join(','), '-d', 'cwd', '-F0pfn'])
  for (const file of files(output)) folders.set(file.pid, file.path)
  return rows.map(row => ({ ...row, folder: folders.get(row.pid) ?? null }))
}
