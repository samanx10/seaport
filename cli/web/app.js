const byId = id => document.getElementById(id)
const token = location.hash.slice(1)
const table = document.querySelector('table')
const body = table.tBodies[0]
const dialog = document.querySelector('dialog')
const search = byId('search')
const refresh = byId('refresh')
const status = byId('status')
const message = byId('message')
const confirm = byId('confirm')
let rows = []
let selected
let scanning = false
let ready = false
let stopping = false

async function request(path, row) {
  const headers = { 'X-Seaport-Token': token }
  if (row) headers['Content-Type'] = 'application/json'
  const response = await fetch(path, {
    method: row ? 'POST' : 'GET',
    headers,
    body: row && JSON.stringify(row),
  })
  if (response.status === 403) throw new Error('Session expired. Open the URL printed by seaport ui.')
  if (!response.ok) throw new Error((await response.json()).error)
  if (response.status !== 204) return response.json()
}

function endpoint(row) {
  const host = row.address.includes(':') ? `[${row.address}]` : row.address
  return `${host}:${row.port}`
}

function showConfirmation(visible) {
  for (const id of ['warning', 'cancel', 'confirm']) byId(id).hidden = !visible
  for (const id of ['copy', 'stop']) byId(id).hidden = visible
  message.textContent = ''
  byId(visible ? 'cancel' : 'stop').focus()
}

function inspect(row) {
  selected = row
  byId('title').textContent = `Port ${row.port}`
  for (const key of ['name', 'pid', 'address', 'folder']) {
    byId(key).textContent = row[key] ?? 'Unavailable'
    if (key === 'folder') byId(key).textContent = byId(key).textContent.replaceAll('/', '/\u200b')
  }
  showConfirmation(false)
  dialog.showModal()
}

function render() {
  if (!ready) return
  const query = search.value.trim().toLowerCase()
  const matches = rows.filter(row => Object.values(row).some(value =>
    String(value ?? '').toLowerCase().includes(query)
  ))
  byId('count').textContent = matches.length
  table.hidden = !matches.length
  status.textContent = matches.length ? '' : query ? 'No matches. Clear the filter to see all ports.' : 'No listening ports.'
  const fragment = document.createDocumentFragment()
  for (const row of matches) {
    const tr = fragment.appendChild(document.createElement('tr'))
    for (const key of ['port', 'name', 'pid', 'address', 'folder']) {
      const cell = tr.insertCell()
      cell.className = key
      cell.textContent = row[key] ?? 'Unavailable'
      cell.title = cell.textContent
      if (key === 'name') {
        const address = cell.appendChild(document.createElement('small'))
        address.textContent = row.address
      }
    }
    const button = tr.insertCell().appendChild(document.createElement('button'))
    button.type = 'button'
    button.textContent = '›'
    button.setAttribute('aria-label', `Inspect ${row.name} on port ${row.port}, PID ${row.pid}, ${row.address}`)
    tr.addEventListener('click', () => {
      button.focus()
      inspect(row)
    })
  }
  body.replaceChildren(fragment)
}

async function scan() {
  if (scanning || stopping) return
  scanning = true
  refresh.disabled = true
  try {
    const next = await request('/api/ports')
    ready = true
    if (JSON.stringify(rows) !== JSON.stringify(next) || table.hidden || status.textContent) {
      rows = next
      render()
    }
    byId('updated').textContent = `Updated ${new Date().toLocaleTimeString()}`
  } catch (error) {
    rows = []
    ready = false
    table.hidden = true
    byId('count').textContent = ''
    byId('updated').textContent = ''
    status.textContent = error instanceof TypeError ? 'Connection lost. Start seaport ui again.' : error.message
  } finally {
    scanning = false
    refresh.disabled = false
  }
}

search.addEventListener('input', render)
refresh.addEventListener('click', scan)
byId('close').addEventListener('click', () => dialog.close())
byId('stop').addEventListener('click', () => showConfirmation(true))
byId('cancel').addEventListener('click', () => showConfirmation(false))
dialog.addEventListener('cancel', event => {
  if (stopping) event.preventDefault()
})
byId('copy').addEventListener('click', async () => {
  try {
    await navigator.clipboard.writeText(endpoint(selected))
    message.textContent = 'Address copied.'
  } catch {
    message.textContent = `Copy this address manually: ${endpoint(selected)}`
  }
})
if (navigator.platform.startsWith('Win')) {
  byId('warning').textContent = 'Windows will force this process to stop and close all its ports. Unsaved work may be lost.'
}
confirm.addEventListener('click', async () => {
  stopping = true
  for (const button of dialog.querySelectorAll('button')) button.disabled = true
  message.textContent = 'Stopping process…'
  try {
    await request('/api/stop', selected)
    dialog.close()
    stopping = false
    await scan()
  } catch (error) {
    message.textContent = error.message
  } finally {
    stopping = false
    for (const button of dialog.querySelectorAll('button')) button.disabled = false
  }
})

await scan()
setInterval(() => {
  if (!document.hidden && !dialog.open && !table.contains(document.activeElement)) scan()
}, 5000)
