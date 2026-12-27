(function () {
  'use strict';
  const strings = {
      copy: 'Copy', copied: 'Copied', open: 'open', tunnel: 'tunnel', stop: 'stop', starting: 'starting', kill: 'kill', confirm: 'confirm', confirmq: 'confirm?', live: 'live',
      nothing: 'Nothing is listening', lastscan: ' · last scan {t} ago', qr: 'QR for your phone',
      'a.open': 'Open localhost:{p} in the browser', 'a.share': 'Share port {p}', 'a.unshare': 'Stop sharing port {p}', 'a.kill': 'Kill PID {pid}', 'a.kill2': 'Click again to kill PID {pid}',
      'b.ready': 'Tunnel ready, its public URL is copied to the clipboard', 'b.new': 'New listener: {name} on port {p}', 'b.killed': 'Killed PID {pid} on port {p}',
      'b.opens': 'Opens http://localhost:{p} in your browser', 'b.stopped': 'Tunnel for port {p} stopped', 'b.none': 'Scanned. Nothing new is listening',
      's.cf': 'Start Cloudflare Tunnel', 's.ng': 'Start ngrok tunnel', 's.starting': 'Starting tunnel…', 's.open': 'Open', 's.copyurl': 'Copy URL', 's.stop': 'stop',
      's.ready': 'Tunnel ready, {u} copied to clipboard'
  };
  document.documentElement.lang = 'en';
  document.documentElement.dir = 'ltr';
  try { localStorage.removeItem('seaport.lang'); } catch (_) {}
  window.MF = {
    t: (key, values) => (strings[key] ?? key).replace(/\{(\w+)\}/g, (match, name) => values?.[name] ?? match),
    ports: count => count + (count === 1 ? ' port' : ' ports')
  };
})();
