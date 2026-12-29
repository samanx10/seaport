import { createServer } from 'node:http'
import { randomBytes, timingSafeEqual } from 'node:crypto'
import { readFile } from 'node:fs/promises'
import { spawn } from 'node:child_process'

const types = {
  html: 'text/html; charset=utf-8',
  css: 'text/css; charset=utf-8',
  js: 'text/javascript; charset=utf-8',
  mjs: 'text/javascript; charset=utf-8',
  svg: 'image/svg+xml',
  png: 'image/png',
  woff2: 'font/woff2'
}

function json(response, status, data) {
  response.writeHead(status, { 'Content-Type': 'application/json' })
  response.end(JSON.stringify(data))
}

async function serveAsset(path, response) {
  const file = path === '/' ? 'index.html' : path.slice(1)
  const type = types[file.split('.').at(-1)]
  if (!type || !/^[a-zA-Z0-9_-]+\.[a-z0-9]+$/.test(file)) {
    return json(response, 404, { error: 'Not found' })
  }
  try {
    const data = await readFile(new URL(`./web/${file}`, import.meta.url))
    response.writeHead(200, { 'Content-Type': type })
    response.end(data)
  } catch {
    json(response, 404, { error: 'Not found' })
  }
}

async function stop(request, response, service) {
  if (request.headers['content-type']?.split(';')[0] !== 'application/json') {
    return json(response, 415, { error: 'Expected JSON' })
  }
  let body = ''
  request.setEncoding('utf8')
  for await (const chunk of request) {
    body += chunk
    if (body.length > 8192) return json(response, 413, { error: 'Request too large' })
  }
  let row
  try {
    row = JSON.parse(body)
  } catch {
    return json(response, 400, { error: 'Invalid JSON' })
  }
  try {
    await service.stop(row)
    response.writeHead(204).end()
  } catch (error) {
    json(response, 409, { error: error.message })
  }
}

function openBrowser(url) {
  const command = { darwin: 'open', win32: 'explorer.exe', linux: 'xdg-open' }[process.platform]
  const child = spawn(command, [url], { stdio: 'ignore', windowsHide: true })
  child.on('error', () => console.error('Open the URL above in your browser.'))
  child.unref()
}

export async function startWeb(service, open = true) {
  const token = randomBytes(32).toString('hex')
  const expected = Buffer.from(token)
  const server = createServer(async (request, response) => {
    response.setHeader('Cache-Control', 'no-store')
    response.setHeader('X-Content-Type-Options', 'nosniff')
    response.setHeader('Referrer-Policy', 'no-referrer')
    response.setHeader('Content-Security-Policy', "default-src 'self'; frame-ancestors 'none'; base-uri 'none'")
    if (request.headers.host !== host ||
        (request.headers.origin && request.headers.origin !== origin)) {
      return json(response, 403, { error: 'Forbidden' })
    }
    if (!request.url.startsWith('/api/')) {
      if (request.method !== 'GET') return json(response, 405, { error: 'Method not allowed' })
      return serveAsset(request.url, response)
    }
    const supplied = Buffer.from(request.headers['x-seaport-token'] ?? '')
    if (supplied.length !== expected.length || !timingSafeEqual(supplied, expected)) {
      return json(response, 403, { error: 'Invalid session token' })
    }
    try {
      if (request.url === '/api/ports' && request.method === 'GET') {
        return json(response, 200, await service.list())
      }
      if (request.url === '/api/stop' && request.method === 'POST') {
        return await stop(request, response, service)
      }
      json(response, 404, { error: 'Not found' })
    } catch (error) {
      json(response, 500, { error: error.message })
    }
  })
  await new Promise((resolve, reject) => {
    server.once('error', reject)
    server.listen(0, '127.0.0.1', resolve)
  })
  const host = `127.0.0.1:${server.address().port}`
  const origin = `http://${host}`
  const url = `${origin}/#${token}`
  console.log(`SeaPort running at ${url}\nPress Ctrl+C to stop.`)
  if (open) openBrowser(url)
  return { server, url }
}
