import { execFile } from 'node:child_process'
import { promisify } from 'node:util'

const run = promisify(execFile)
const script = `
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$names = @{}
Get-Process | ForEach-Object { $names[$_.Id] = $_.ProcessName }
$rows = @(Get-NetTCPConnection -State Listen | ForEach-Object {
  @{
    port = $_.LocalPort
    address = $_.LocalAddress
    pid = $_.OwningProcess
    name = $names[[int]$_.OwningProcess]
  }
})
ConvertTo-Json -InputObject $rows -Compress
`

export function parseWindows(output) {
  return JSON.parse(output).map(row => ({ ...row, name: row.name || 'Unknown', folder: null }))
}

export async function scanWindows() {
  const { stdout } = await run('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', script], {
    windowsHide: true, timeout: 15000, maxBuffer: 8 * 1024 * 1024
  })
  return parseWindows(stdout)
}
