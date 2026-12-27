(() => {
  'use strict';
  const $ = selector => document.querySelector(selector);
  const search = $('#portSearch');
  const list = $('#list');
  const ports = [
    { port: 3000, name: 'next dev', framework: 'Next.js', pid: 28471, directory: '~/dev/my-app', icon: 'globe', http: '200 OK · 12ms' },
    { port: 5173, name: 'vite', framework: 'Vite', pid: 31108, directory: '~/dev/dashboard', icon: 'bolt', http: '200 OK · 8ms' },
    { port: 5432, name: 'postgres', framework: 'PostgreSQL', pid: 2778, directory: '/opt/homebrew/var/postgresql', icon: 'database' },
    { port: 6379, name: 'redis-server', framework: 'Redis', pid: 4812, directory: '/opt/homebrew/var/db/redis', icon: 'layers' },
    { port: 27017, name: 'mongod', framework: 'MongoDB', pid: 2210, directory: '/opt/homebrew/var/mongodb', icon: 'leaf' }
  ];
  const paths = {
    globe: '<circle cx="10" cy="10" r="8"/><ellipse cx="10" cy="10" rx="3.5" ry="8"/><path d="M2 10h16"/>',
    bolt: '<path d="M11 1 3 12h6l-1 7 9-12h-7Z"/>',
    database: '<ellipse cx="10" cy="5" rx="7" ry="3"/><path d="M3 5v10c0 4 14 4 14 0V5M3 10c0 4 14 4 14 0"/>',
    layers: '<path d="m2 6 8-4 8 4-8 4ZM2 10l8 4 8-4M2 14l8 4 8-4"/>',
    leaf: '<path d="M10 2Q0 12 10 17Q20 12 10 2Zm0 7v10"/>',
    share: '<circle cx="5" cy="10" r="2.5"/><circle cx="15" cy="4" r="2.5"/><circle cx="15" cy="16" r="2.5"/><path d="m7 9 6-4m-6 6 6 4"/>',
    stop: '<circle cx="10" cy="10" r="8"/><rect x="7" y="7" width="6" height="6" rx="1" fill="currentColor"/>',
    copy: '<rect x="7" y="7" width="10" height="10" rx="2"/><path d="M4 13c-1 0-2-1-2-2V4q0-2 2-2h7q2 0 2 2"/>',
    check: '<path d="m3 10 5 5 9-10"/>',
    reset: '<path d="M17 8a7 7 0 1 0-1 6M17 3v5h-5"/>',
    contrast: '<circle cx="10" cy="10" r="8"/><path fill="currentColor" d="M10 2a8 8 0 0 1 0 16Z"/>'
  };
  const icon = name => `<svg viewBox="0 0 20 20" width="17" height="17" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths[name]}</svg>`;
  let selected = 3000;
  const shared = new Set();
  let toastTimer;
  function say(message) {
    const toast = $('#toast');
    toast.textContent = message;
    toast.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toast.classList.remove('show'), 2800);
  }
  async function copy(value, button) {
    try {
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(value);
      } else {
        throw new Error('Clipboard API unavailable');
      }
    } catch {
      const field = document.createElement('textarea');
      field.value = value;
      field.readOnly = true;
      field.style.position = 'fixed';
      field.style.opacity = '0';
      document.body.append(field);
      let copied = false;
      try {
        field.select();
        copied = document.execCommand('copy');
      } catch {
        copied = false;
      } finally {
        field.remove();
      }
      if (!copied) {
        say('Clipboard unavailable. Select and copy the address manually.');
        return false;
      }
    }
    if (button && !button.hasAttribute('data-copied')) {
      const original = [...button.childNodes];
      button.dataset.copied = '';
      if (button.hasAttribute('data-copy-port')) button.innerHTML = icon('check');
      else button.textContent = 'Copied';
      setTimeout(() => {
        button.replaceChildren(...original);
        delete button.dataset.copied;
      }, 1600);
    }
    say('Copied to clipboard.');
    return true;
  }
  window.SeaPort = { say, copy, text: value => value };
  function row(p) {
    const live = shared.has(p.port);
    const sharing = live ? 'Stop sharing' : 'Share';
    return `<div class="demo-row ${selected === p.port ? 'selected' : ''}">
      <button type="button" class="demo-select" data-port="${p.port}" aria-pressed="${selected === p.port}">
        <span class="process-glyph" data-icon="${p.icon}">${icon(p.icon)}</span>
        <span class="demo-port">${p.port}</span>
        <span class="demo-process">${p.name}</span>
        <span class="demo-pid">${p.pid}</span>
      </button>
      <button type="button" class="row-copy" data-copy-port="${p.port}" aria-label="Copy localhost URL for port ${p.port}" title="Copy http://localhost:${p.port}">${icon('copy')}</button>
      <button type="button" class="row-share" data-share="${p.port}" aria-pressed="${live}" aria-label="${sharing} port ${p.port} in demo" title="${sharing} port ${p.port} in demo">${icon(live ? 'stop' : 'share')}</button>
    </div>`;
  }
  function render() {
    const query = search.value.trim().toLowerCase();
    const visible = ports.filter(p => `${p.port} ${p.name} ${p.pid} ${p.framework}`.toLowerCase().includes(query));
    if (visible.length && !visible.some(p => p.port === selected)) selected = visible[0].port;
    list.innerHTML = visible.map(row).join('') || '<div class="empty-result">No matching ports.<button type="button" id="clearSearch">Clear search</button></div>';
    $('#popMeta').textContent = window.MF.ports(visible.length);
    const p = visible.find(p => p.port === selected);
    $('#demoDetail').innerHTML = p ? `
      <div><span>Directory</span><b>${p.directory}</b></div>
      <div><span>${p.http ? 'HTTP' : 'Protocol'}</span><b class="ok">${p.http || 'TCP / IPv4 + IPv6'}</b></div>
      <div><span>${shared.has(p.port) ? 'Demo tunnel' : 'Address'}</span><b>${shared.has(p.port) ? 'https://port-' + p.port + '.example.com' : 'http://localhost:' + p.port}</b></div>` : '';
    document.querySelectorAll('[data-dock]').forEach(button => {
      const active = Number(button.dataset.dock) === selected;
      button.classList.toggle('selected', active);
      button.setAttribute('aria-pressed', String(active));
    });
    dispatchEvent(new CustomEvent('portchange', { detail: { selected, shared: [...shared] } }));
  }
  list.addEventListener('click', event => {
    const button = event.target.closest('button');
    if (!button) return;
    const { port, share, copyPort } = button.dataset;
    if (copyPort) return copy(`http://localhost:${copyPort}`, button);
    if (button.id === 'clearSearch') {
      search.value = '';
      render();
      search.focus({ preventScroll: true });
      return;
    }
    selected = Number(port || share);
    if (share) {
      if (shared.has(selected)) shared.delete(selected);
      else shared.add(selected);
      say(`Demo tunnel ${shared.has(selected) ? 'opened' : 'closed'} for port ${selected}.`);
    }
    render();
    list.querySelector(`[data-${share ? 'share' : 'port'}="${selected}"]`).focus({ preventScroll: true });
  });
  document.addEventListener('click', event => {
    const button = event.target.closest('[data-dock]');
    if (!button) return;
    selected = Number(button.dataset.dock);
    search.value = '';
    render();
  });
  search.addEventListener('input', render);
  $('#rescan').innerHTML = icon('reset');
  $('#rescan').addEventListener('click', () => {
    search.value = '';
    selected = 3000;
    shared.clear();
    render();
    say('Demo reset. Five example ports are listening.');
  });
  $('#appearance').innerHTML = icon('contrast');
  $('#appearance').addEventListener('click', event => {
    const light = $('#pop').classList.toggle('light');
    event.currentTarget.setAttribute('aria-pressed', String(light));
    event.currentTarget.setAttribute('aria-label', `Switch demo to ${light ? 'dark' : 'light'} mode`);
  });
  document.querySelectorAll('.copybrew').forEach(button => button.addEventListener('click', () => copy('brew trust samanx10/tap && brew install --cask samanx10/tap/seaport', button)));
  addEventListener('keydown', event => {
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k' && !event.target.closest('input,textarea,[contenteditable=true]')) {
      event.preventDefault();
      search.focus();
    }
  });
  render();
})();
