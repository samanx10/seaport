import { emitKeypressEvents } from 'node:readline'
import { stripVTControlCharacters } from 'node:util'

const reset = '\x1b[0m'
const dim = '\x1b[2m'
const bold = '\x1b[1m'
const inverse = '\x1b[7m'

function clean(value) {
  return stripVTControlCharacters(String(value)).replace(/[\p{Cc}\p{Cf}]/gu, ' ')
}

function fit(value, width) {
  const chars = [...clean(value)]
  if (chars.length > width) return chars.slice(0, width - 1).join('') + '…'
  return chars.join('') + ' '.repeat(width - chars.length)
}

function identity(row) {
  return row && [row.port, row.pid, row.address].join('/')
}

export async function runTui(service) {
  const { stdin, stdout } = process
  if (!stdin.isTTY || !stdout.isTTY) {
    throw new Error('Run seaport tui in an interactive terminal.')
  }

  let rows = []
  let selected = 0
  let query = ''
  let mode = 'list'
  let status = 'Scanning ports…'
  let busy = false
  let closed = false

  function matches() {
    const filter = query.toLowerCase()
    return rows.filter(row => [row.port, row.name, row.pid, row.address, row.folder]
      .some(value => String(value ?? '').toLowerCase().includes(filter)))
  }

  function render() {
    if (closed) return
    const width = stdout.columns - 1
    const height = stdout.rows
    if (width < 36 || height < 11) {
      stdout.write('\x1b[H\x1b[2JResize terminal to 37 × 11.')
      return
    }

    const visible = matches()
    const current = visible[selected]
    const title = `  Seaport   /   Listening ports   ${visible.length}`
    const filter = `  Search  ${query}${mode === 'search' ? '▏' : ''}`
    const lines = [bold + fit(title, width) + reset, fit(filter, width), dim + '─'.repeat(width) + reset]

    if (mode === 'inspect' || mode === 'confirm') {
      const details = [
        `  PID ${current.pid}   /   ${current.name}`,
        `  Port       ${current.port}`,
        `  Address    ${current.address}`,
        `  Folder     ${current.folder ?? 'Unavailable'}`,
        mode === 'confirm' ? '  Stop this process and all its ports?' : '',
        mode === 'confirm' && process.platform === 'win32' ? '  Windows will force termination.' : '',
      ]
      lines.push(...details.map(line => fit(line, width)))
    } else {
      const nameWidth = Math.min(22, width - 19)
      const addressWidth = width >= 60 ? 18 : 0
      const folderWidth = width >= 76 ? width - 19 - nameWidth - addressWidth : 0
      const columns = (port, name, pid, address, folder) => {
        const head = '  ' + fit(port, 8) + fit(name, nameWidth) + fit(pid, 9)
        const host = addressWidth ? fit(address, addressWidth) : ''
        return head + host + (folderWidth ? fit(folder, folderWidth) : '')
      }
      lines.push(dim + columns('PORT', 'PROCESS', 'PID', 'ADDRESS', 'FOLDER') + reset)
      const capacity = height - 7
      const start = Math.max(0, Math.min(selected - Math.floor(capacity / 2), visible.length - capacity))
      for (const [index, row] of visible.slice(start, start + capacity).entries()) {
        const line = columns(row.port, row.name, row.pid, row.address, row.folder ?? 'Unavailable')
        lines.push(index + start === selected ? inverse + line + reset : line)
      }
      if (!visible.length && !status) lines.push(query ? '  No matches. Esc clears search.' : '  No listening ports.')
    }

    while (lines.length < height - 2) lines.push('')
    const hints = {
      list: width < 65 ? '↑↓ / Find ↵ View s Stop r Scan q' : '↑↓ Move   / Search   Enter Inspect   s Stop   r Refresh   q Quit',
      search: 'Type to filter   Enter Apply   Esc Clear',
      inspect: 'Esc Back   s Stop   q Quit',
      confirm: 'y Stop process   Esc Cancel',
    }
    lines.push(fit('  ' + status, width), dim + fit('  ' + hints[mode], width) + reset)
    stdout.write('\x1b[H\x1b[2J' + lines.join('\r\n'))
  }

  async function refresh(target) {
    if (busy) return
    busy = true
    status = target ? 'Stopping process…' : 'Scanning ports…'
    render()
    try {
      const previous = identity(matches()[selected])
      if (target) await service.stop(target)
      rows = await service.list()
      const visible = matches()
      const next = visible.findIndex(row => identity(row) === previous)
      selected = next < 0 ? Math.max(0, Math.min(selected, visible.length - 1)) : next
      status = target ? `Stop requested for PID ${target.pid}.` : ''
    } catch (error) {
      status = error.message
    } finally {
      busy = false
      render()
    }
  }

  function onKey(text, key) {
    if (key.ctrl && key.name === 'c') return quit()
    if (busy || closed) return
    const visible = matches()
    const current = visible[selected]
    if (mode === 'search') {
      if (key.name === 'return' || key.name === 'escape') {
        mode = 'list'
        if (key.name === 'escape') query = ''
      } else if (key.name === 'backspace') {
        query = [...query].slice(0, -1).join('')
      } else if (text && !key.ctrl && !key.meta && !/\p{Cc}/u.test(text)) {
        query += text
      }
      selected = 0
    } else if (mode === 'confirm') {
      if (key.name === 'y') {
        mode = 'list'
        return refresh(current)
      }
      if (key.name === 'escape' || key.name === 'n') mode = 'list'
    } else if (key.name === 'q') {
      return quit()
    } else if (key.name === 'escape') {
      if (mode === 'list') {
        query = ''
        selected = 0
      }
      mode = 'list'
    } else if (key.name === 's' && current) {
      mode = 'confirm'
    } else if (mode === 'list') {
      if (text === '/') mode = 'search'
      if (key.name === 'return' && current) mode = 'inspect'
      if (key.name === 'down' || key.name === 'j') selected = Math.min(selected + 1, Math.max(visible.length - 1, 0))
      if (key.name === 'up' || key.name === 'k') selected = Math.max(selected - 1, 0)
      if (key.name === 'r') return refresh()
    }
    render()
  }

  let quit
  const done = new Promise(resolve => { quit = resolve; })
  const wasRaw = stdin.isRaw
  emitKeypressEvents(stdin)
  stdin.setRawMode(true)
  stdin.resume()
  stdout.write('\x1b[?1049h\x1b[?25l')
  stdin.on('keypress', onKey)
  stdout.on('resize', render)
  process.on('SIGTERM', quit)
  process.on('SIGINT', quit)
  try {
    void refresh()
    await done
  } finally {
    closed = true
    stdin.off('keypress', onKey)
    stdout.off('resize', render)
    process.off('SIGINT', quit)
    process.off('SIGTERM', quit)
    stdin.setRawMode(wasRaw)
    stdin.pause()
    stdout.write(reset + '\x1b[?25h\x1b[?1049l')
  }
}
