import test from 'node:test'
import assert from 'node:assert/strict'
import { startWeb } from '../server.mjs'

test('loopback API requires the session token and blocks foreign origins and traversal', async t => {
  const row = { port: 3000, pid: 42, name: 'node', address: '127.0.0.1', folder: null }
  const stops = []
  const service = { list: async () => [row], stop: async item => stops.push(item) }
  const { server, url } = await startWeb(service, false)
  t.after(() => server.close())
  const { origin, hash } = new URL(url)
  assert.equal(server.address().address, '127.0.0.1')
  const headers = { 'X-Seaport-Token': hash.slice(1), 'Content-Type': 'application/json' }
  const ports = origin + '/api/ports'
  const stop = origin + '/api/stop'
  assert.equal((await fetch(ports)).status, 403)
  assert.equal((await fetch(ports, { headers: { ...headers, Origin: 'https://example.com' } })).status, 403)
  assert.equal((await fetch(origin + '/%2e%2e%2fpackage.json')).status, 404)
  assert.deepEqual(await (await fetch(ports, { headers })).json(), [row])
  const options = { method: 'POST', body: JSON.stringify(row) }
  assert.equal((await fetch(stop, options)).status, 403)
  assert.equal((await fetch(stop, { ...options, headers, body: '{' })).status, 400)
  assert.deepEqual(stops, [])
  assert.equal((await fetch(stop, { ...options, headers })).status, 204)
  assert.deepEqual(stops, [row])
})
