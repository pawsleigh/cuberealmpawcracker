// ==UserScript==
// @name         CubeRealm Hold-to-Autoclick + Rainbow Key HUD
// @namespace    https://cuberealm.io/
// @version      2.1
// @description  Hold left/right mouse to auto-click at 1.5 CPS, with a rainbow WASD/Ctrl/Shift/mouse visualizer
// @match        https://cuberealm.io/*
// @match        https://*.cuberealm.io/*
// @run-at       document-start
// @grant        none
// ==/UserScript==

(function () {
  'use strict';

  // ---------- CONFIG ----------
  const CONFIG = {
    clicksPerSecond: 1.5,       // auto-click speed while a mouse button is held
    holdMs: 40,                 // how long each synthetic click is held down
    hudScale: 1,                // size of the visualizer
    hudPosition: 'bottom-left', // 'bottom-left' | 'bottom-right' | 'top-left' | 'top-right'
    debug: true,                // shows a tiny counter under the HUD (set false once it works)
  };
  // -----------------------------

  const BUTTON = { left: 0, right: 2 };
  const BUTTONS_MASK = { left: 1, right: 2 };
  const timers = { left: null, right: null };
  const keyEls = {};
  const stats = { realDown: 0, sent: 0 };
  let debugEl = null;

  function updateDebug() {
    if (debugEl) {
      debugEl.textContent = `${location.host} | real downs: ${stats.realDown} | auto clicks sent: ${stats.sent}`;
    }
  }

  function getTarget() {
    return document.pointerLockElement || document.querySelector('canvas') || document.body || document;
  }

  function fire(type, side) {
    const target = getTarget();
    const r = target.getBoundingClientRect
      ? target.getBoundingClientRect()
      : { left: 0, top: 0, width: innerWidth, height: innerHeight };
    const x = r.left + r.width / 2;
    const y = r.top + r.height / 2;
    const init = {
      bubbles: true, cancelable: true, composed: true, view: window,
      clientX: x, clientY: y, screenX: x, screenY: y,
      button: BUTTON[side],
      buttons: type.endsWith('down') ? BUTTONS_MASK[side] : 0,
    };
    // pointer event first, then the classic mouse event (same order a real click uses)
    try {
      target.dispatchEvent(new PointerEvent(type.replace('mouse', 'pointer'), {
        ...init, pointerId: 1, pointerType: 'mouse', isPrimary: true,
      }));
    } catch (e) {}
    target.dispatchEvent(new MouseEvent(type, init));
    if (type === 'mouseup' && side === 'right') {
      target.dispatchEvent(new MouseEvent('contextmenu', init));
    }
  }

  function clickOnce(side) {
    fire('mousedown', side);
    stats.sent++;
    updateDebug();
    setTimeout(() => fire('mouseup', side), CONFIG.holdMs);
  }

  function startAuto(side) {
    if (timers[side]) return; // already running
    timers[side] = setInterval(() => clickOnce(side), 1000 / CONFIG.clicksPerSecond);
    setKeyOn(side, true);
  }

  function stopAuto(side) {
    if (timers[side]) clearInterval(timers[side]);
    timers[side] = null;
    setKeyOn(side, false);
  }

  // ---------- Real mouse: holding starts autoclick ----------
  // isTrusted filters out the synthetic events this script creates.
  // Listening on both window and document, in capture phase, at document-start,
  // so the game can't swallow the events before we see them.
  function onDown(e) {
    if (!e.isTrusted) return;
    if (e.button !== 0 && e.button !== 2) return;
    stats.realDown++;
    updateDebug();
    startAuto(e.button === 0 ? 'left' : 'right');
  }
  function onUp(e) {
    if (!e.isTrusted) return;
    if (e.button === 0) stopAuto('left');
    else if (e.button === 2) stopAuto('right');
  }
  // Safety net: if a mouseup gets swallowed (pointer lock, menus), the next
  // real mouse movement tells us the button is no longer held.
  function onMove(e) {
    if (!e.isTrusted) return;
    if (timers.left && !(e.buttons & 1)) stopAuto('left');
    if (timers.right && !(e.buttons & 2)) stopAuto('right');
  }

  [window, document].forEach((t) => {
    t.addEventListener('mousedown', onDown, true);
    t.addEventListener('pointerdown', onDown, true);
    t.addEventListener('mouseup', onUp, true);
    t.addEventListener('pointerup', onUp, true);
    t.addEventListener('mousemove', onMove, true);
    t.addEventListener('pointermove', onMove, true);
  });

  function releaseAll() {
    stopAuto('left');
    stopAuto('right');
    Object.keys(keyEls).forEach((k) => keyEls[k].classList.remove('on'));
  }
  window.addEventListener('blur', releaseAll);
  document.addEventListener('visibilitychange', () => { if (document.hidden) releaseAll(); });

  // ---------- Rainbow HUD ----------
  const css = `
    #crk-hud {
      position: fixed; z-index: 2147483647; pointer-events: none;
      font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
      transform-origin: var(--origin);
      transform: scale(var(--scale));
      user-select: none;
    }
    #crk-hud .row { display: flex; gap: 18px; align-items: flex-end; }
    #crk-hud .keys { display: grid; grid-template-columns: repeat(3, 46px); gap: 6px; }
    #crk-hud .mouse { display: grid; grid-template-columns: repeat(2, 56px); gap: 6px; }
    #crk-hud .dbg { margin-top: 6px; font: 10px/1.2 monospace; color: #fff; opacity: .7;
      background: rgba(10,10,16,.6); padding: 2px 6px; border-radius: 4px; width: max-content; }
    .crk-key {
      position: relative; height: 46px; padding: 2px; border-radius: 10px;
      background: linear-gradient(90deg, #ff3b3b, #ff9f1c, #ffe14d, #3bff6a, #2ee6ff, #4b6bff, #b44bff, #ff3bd0, #ff3b3b);
      background-size: 300% 100%;
      animation: crk-flow 4s linear infinite;
      opacity: .45;
      transition: opacity .12s ease, transform .12s ease, filter .12s ease;
    }
    .crk-key .in {
      width: 100%; height: 100%; border-radius: 8px;
      display: flex; flex-direction: column; align-items: center; justify-content: center;
      background: rgba(10, 10, 16, .82);
      color: #fff; font-weight: 700; font-size: 14px; letter-spacing: .5px;
      transition: background .12s ease;
    }
    .crk-key .sub { font-size: 8px; font-weight: 600; letter-spacing: 1.5px; opacity: 0; height: 0; transition: opacity .12s ease; }
    .crk-key.mouse-key { height: 56px; }
    .crk-key.wide { grid-column: span 2; }
    .crk-key.blank { visibility: hidden; }
    .crk-key.on {
      opacity: 1; transform: translateY(2px) scale(.97);
      filter: drop-shadow(0 0 8px rgba(255, 255, 255, .35));
      animation: crk-flow 1.6s linear infinite;
    }
    .crk-key.on .in { background: rgba(10, 10, 16, .25); text-shadow: 0 0 6px rgba(0,0,0,.6); }
    .crk-key.on .sub { opacity: .95; height: 10px; margin-top: 2px; }
    @keyframes crk-flow { from { background-position: 0% 0; } to { background-position: 300% 0; } }
  `;

  function setKeyOn(id, on) {
    const el = keyEls[id];
    if (el) el.classList.toggle('on', on);
  }

  function buildHud() {
    if (document.getElementById('crk-hud')) return;
    const style = document.createElement('style');
    style.textContent = css;
    (document.head || document.documentElement).appendChild(style);

    const hud = document.createElement('div');
    hud.id = 'crk-hud';
    const pos = CONFIG.hudPosition;
    hud.style.setProperty('--scale', CONFIG.hudScale);
    hud.style.setProperty('--origin', pos.replace('-', ' '));
    hud.style[pos.includes('bottom') ? 'bottom' : 'top'] = '16px';
    hud.style[pos.includes('left') ? 'left' : 'right'] = '16px';

    const row = document.createElement('div'); row.className = 'row';
    const keysWrap = document.createElement('div'); keysWrap.className = 'keys';
    const mouseWrap = document.createElement('div'); mouseWrap.className = 'mouse';
    row.appendChild(keysWrap); row.appendChild(mouseWrap);
    hud.appendChild(row);

    function makeKey(id, label, parent, cls) {
      const k = document.createElement('div');
      k.className = 'crk-key' + (cls ? ' ' + cls : '');
      k.innerHTML = `<div class="in"><span>${label}</span><span class="sub">AUTO</span></div>`;
      parent.appendChild(k);
      if (id) keyEls[id] = k;
    }
    function blank() {
      const b = document.createElement('div');
      b.className = 'crk-key blank';
      keysWrap.appendChild(b);
    }

    blank(); makeKey('KeyW', 'W', keysWrap); blank();
    makeKey('KeyA', 'A', keysWrap); makeKey('KeyS', 'S', keysWrap); makeKey('KeyD', 'D', keysWrap);
    makeKey('Ctrl', 'Ctrl', keysWrap);
    makeKey('Shift', 'Shift', keysWrap, 'wide');
    makeKey('left', 'L Click', mouseWrap, 'mouse-key');
    makeKey('right', 'R Click', mouseWrap, 'mouse-key');

    if (CONFIG.debug) {
      debugEl = document.createElement('div');
      debugEl.className = 'dbg';
      hud.appendChild(debugEl);
      updateDebug();
    }

    document.body.appendChild(hud);
  }

  if (document.body) buildHud();
  else document.addEventListener('DOMContentLoaded', buildHud);

  const CODE_TO_KEY = {
    KeyW: 'KeyW', KeyA: 'KeyA', KeyS: 'KeyS', KeyD: 'KeyD',
    ControlLeft: 'Ctrl', ControlRight: 'Ctrl',
    ShiftLeft: 'Shift', ShiftRight: 'Shift',
  };
  window.addEventListener('keydown', (e) => {
    const id = CODE_TO_KEY[e.code];
    if (id) setKeyOn(id, true);
  }, true);
  window.addEventListener('keyup', (e) => {
    const id = CODE_TO_KEY[e.code];
    if (id) setKeyOn(id, false);
  }, true);
})();
