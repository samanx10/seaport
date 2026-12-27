(function () {
  'use strict';
  const $ = s => document.querySelector(s);
  const $$ = s => Array.from(document.querySelectorAll(s));
  const M = window.MF;
  const { text, copy, say } = window.SeaPort;
  const kBtn = $('#killBtn'), kRow = $('#killRow'), kSay = $('#killSay'), kShot = $('#killShot'), kAgain = $('#killAgain'), kFoot = $('#killFoot');
  let confirmation = false, killed = false, confirmTimer;
  function resetConfirmation() {
    confirmation = false;
    $('#killCancel').hidden = true;
    clearTimeout(confirmTimer);
    kBtn.classList.remove('confirm');
    kBtn.querySelector('b').textContent = M.t('kill');
    kBtn.setAttribute('aria-label', M.t('a.kill', { pid: 28471 }));
  }
  function killRender() {
    kRow.classList.toggle('gone', killed);
    kBtn.disabled = killed;
    kShot.classList.toggle('dead', killed);
    kAgain.hidden = !killed;
    kSay.classList.toggle('show', killed);
    kSay.textContent = text('Demo process stopped. Port 3000 is available.');
    kFoot.textContent = M.ports(killed ? 0 : 1);
  }
  kBtn.addEventListener('click', () => {
    if (!confirmation) {
      confirmation = true; kBtn.classList.add('confirm'); $('#killCancel').hidden = false;
      kBtn.querySelector('b').textContent = M.t('confirmq');
      kBtn.setAttribute('aria-label', M.t('confirmq') + ' ' + M.t('a.kill2', { pid: 28471 }));
      confirmTimer = setTimeout(resetConfirmation, 4000);
      return;
    }
    killed = true; resetConfirmation(); killRender(); kAgain.focus({ preventScroll: true });
  });
  $('#killCancel').addEventListener('click', () => { resetConfirmation(); kBtn.focus({ preventScroll: true }); });
  addEventListener('keydown', e => { if (e.key === 'Escape' && confirmation) { resetConfirmation(); kBtn.focus({ preventScroll: true }); } });
  kAgain.addEventListener('click', () => { killed = false; killRender(); kBtn.focus({ preventScroll: true }); });
  $('#copyLan').addEventListener('click', () => copy('http://192.168.1.20:3000', $('#copyLan')));

  const providers = { cf: 'https://example-name.trycloudflare.com', ng: 'https://example-name.ngrok-free.app' };
  let provider = 'cf', shareState = 'idle', shareTimer;
  function shareRender(focus) {
    const body = $('#shareBody');
    if (shareState === 'idle') body.innerHTML = `<button type="button" class="btn" data-action="start">↗ ${M.t(provider === 'cf' ? 's.cf' : 's.ng')}</button>`;
    if (shareState === 'starting') body.innerHTML = `<div class="starting" role="status">${M.t('s.starting')}</div>`;
    if (shareState === 'live') body.innerHTML = `<div class="cap">${text('EXAMPLE PUBLIC URL')}</div><div class="url" dir="ltr">${providers[provider]}</div><div class="acts"><button type="button" data-action="copy">${M.t('s.copyurl')}</button><button type="button" data-action="stop">${M.t('s.stop')}</button></div>`;
    $('#shareSay').classList.toggle('show', shareState === 'live');
    $('#shareSay').textContent = text('Demo tunnel connected. This is an example address.');
    $('#shareDemo').classList.toggle('connected', shareState === 'live');
    if (focus) body.querySelector('button')?.focus({ preventScroll: true });
  }
  $('#shareBody').addEventListener('click', e => {
    const button = e.target.closest('[data-action]');
    if (!button) return;
    if (button.dataset.action === 'start') {
      shareState = 'starting'; shareRender();
      shareTimer = setTimeout(() => { shareState = 'live'; shareRender(true); }, matchMedia('(prefers-reduced-motion:reduce)').matches ? 0 : 900);
    } else if (button.dataset.action === 'stop') { shareState = 'idle'; shareRender(true); say(text('Demo tunnel stopped.')); }
    else copy(providers[provider], button);
  });
  $$('#shareDemo [data-prov]').forEach(button => button.addEventListener('click', () => {
    provider = button.dataset.prov; clearTimeout(shareTimer); shareState = 'idle';
    $$('#shareDemo [data-prov]').forEach(b => b.setAttribute('aria-pressed', String(b === button)));
    shareRender();
  }));
  $('#duo').addEventListener('click', () => {
    const dark = $('#duo').getAttribute('aria-pressed') !== 'true';
    $('#duo').setAttribute('aria-pressed', String(dark)); $('#duo').dataset.theme = dark ? 'dark' : 'light';
  });
  $('#duo').dataset.theme = 'light';
  $('#sw').addEventListener('click', () => $('#sw').setAttribute('aria-checked', String($('#sw').getAttribute('aria-checked') !== 'true')));
  $$('#faq .q').forEach(q => q.querySelector('button').addEventListener('click', () => {
    const open = !q.classList.contains('open');
    $$('#faq .q').forEach(other => {
      const active = q === other && open;
      other.classList.toggle('open', active);
      other.querySelector('button').setAttribute('aria-expanded', String(active));
    });
  }));
  resetConfirmation(); killRender(); shareRender();
})();
