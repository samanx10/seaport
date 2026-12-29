import { scanUnix } from './unix.mjs'
import { scanWindows } from './windows.mjs'

const scanners = { darwin: scanUnix, linux: scanUnix, win32: scanWindows }

/**
 * @typedef {{port: number, pid: number, name: string, address: string, folder: string | null}} Listener
 * @typedef {{list: () => Promise<Listener[]>, stop: (row: Listener) => Promise<void>}} PortService
 */

/** @returns {PortService} */
export function createService(scan = scanners[process.platform], signal = process.kill) {
  if (!scan) throw new Error(`Unsupported platform: ${process.platform}`)

  async function list() {
    const rows = await scan()
    return rows
      .filter(row => row.pid !== process.pid)
      .sort((a, b) => a.port - b.port || a.pid - b.pid || a.address.localeCompare(b.address))
  }

  async function stop(row) {
    const protectedPid = process.platform === 'win32' ? 4 : 1
    if (!Number.isSafeInteger(row?.pid) || row.pid <= protectedPid || row.pid === process.pid ||
        !row.name || row.name === 'Unknown') {
      throw new Error('Invalid or protected process')
    }
    // Check ownership again after confirmation, since the port may have changed hands.
    const current = await list()
    const match = current.some(item =>
      item.port === row.port && item.pid === row.pid && item.address === row.address &&
      item.name === row.name && item.folder === row.folder
    )
    if (!match) throw new Error('The listener changed. Refresh and try again.')
    signal(row.pid, 'SIGTERM')
  }

  return { list, stop }
}
