// ==UserScript==
// @name         CubeRealm Hold-to-Autoclick + Rainbow Key HUD
// @namespace    https://cuberealm.io/
// @version      2.0
// @description  Hold left/right mouse to auto-click at 1.5 CPS, with a rainbow WASD/Ctrl/Shift/mouse visualizer
// @match        https://cuberealm.io/*
// @run-at       document-idle
// @grant        none
// ==/UserScript==

(function () {
  'use strict';

  // ---------- CONFIG ----------
  const CONFIG = {
    clicksPerSecond: 1.5, // auto-click speed while a mouse button is held
    holdMs: 40,           // how long each synthetic click is held down
    hudScale: 1,          // size of the visualizer
    hudPosition: 'bottom-left', // 'bottom-left' | 'bottom-right' | 'top-left' | 'top-right'
  };
  // -----------------------------

  const BUTTON = { left: 0, right: 2 };
  const BUTTONS_MASK = { left: 1, right: 2 };
  const held = { left: false, right: false };
  const timers = { left: null, right: null };

  function getTarget() {
    return document.pointerLockElement || document.querySelector('canvas') || document.body;
  }

  function fire(type, side) {
    const target = getTarget();
    const r = target.getBoundingClientRect
      ? target.getBoundingClientRect()
      : { left: 0, top: 0, width: innerWidth, height: innerHeight };
    const x = r.left + r.width / 2;
    const y = r.top + r.height / 2;
    const init = {
      bubbles: true, cancelable: true, view: window,
      clientX: x, clientY: y, screenX: x, screenY: y,
      button: BUTTON[side],
      buttons: type === 'mousedown' ? BUTTONS_MASK[side] : 0,
    };
    target.dispatchEvent(new MouseEvent(type, init));
    try {
      target.dispatchEvent(new PointerEvent(type.replace('mouse', 'pointer'), {
        ...init, pointerId: 1, pointerType: 'mouse', isPrimary: true,
      }));
    } catch (e) {}
    if (type === 'mouseup' && side === 'right') {
      target.dispatchEvent(new MouseEvent('contextmenu', init));
    }
  }

  function clickOnce(side) {
    fire('mousedown', side);
    setTimeout(() => fire('mouseup', side), CONFIG.holdMs);
  }

  function startAuto(side) {
    stopAuto(side);
    held[side] = true;
    const interval = 1000 / CONFIG.clicksPerSecond;
    timers[side] = setInterval(() => clickOnce(side), interval);
    setMouseKey(side, true);
  }

  function stopAuto(side) {
    if (timers[side]) clearInterval(timers[side]);
    timers[side] = null;
    held[side] = false;
    setMouseKey(side, false);
  }

  // ---------- Real mouse: holding starts autoclick ----------
  // e.isTrusted filters out the synthetic events this script creates.
  window.addEventListener('mousedown', (e) => {
    if (!e.isTrusted) return;
    if (e.button === 0) startAuto('left');
    else if (e.button === 2) startAuto('right');
  }, true);

  window.addEventListener('mouseup', (e) => {
    if (!e.isTrusted) return;
    if (e.button === 0) stopAuto('left');
    else if (e.button === 2) stopAuto('right');
  }, true);

  function releaseAll() {
    stopAuto('left');
    stopAuto('right');
    Object.keys(keyEls).forEach((k) => keyEls[k].classList.remove('on'));
  }
  window.addEventListener('blur', releaseAll);
  document.addEventListener('visibilitychange', () => { if (document.hidden) releaseAll(); });
  document.addEventListener('pointerlockchange', () => {
    // pointer lock changes can swallow the mouseup; make sure nothing sticks
    if (!document.pointerLockElement) releaseAll();
  });

  // ---------- Rainbow HUD ----------
  const css = `
    #crk-hud {
      position: fixed; z-index: 2147483647; pointer-events: none;
      display: flex; gap: 18px; align-items: flex-end;
      font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
      transform-origin: var(--origin);
      transform: scale(var(--scale));
      user-select: none;
    }
    #crk-hud .keys { display: grid; grid-template-columns: repeat(3, 46px); gap: 6px; }
    #crk-hud .mouse { display: grid; grid-template-columns: repeat(2, 56px); gap: 6px; }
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
  const style = document.createElement('style');
  style.textContent = css;
  document.head.appendChild(style);

  const hud = document.createElement('div');
  hud.id = 'crk-hud';
  const pos = CONFIG.hudPosition;
  hud.style.setProperty('--scale', CONFIG.hudScale);
  hud.style.setProperty('--origin', pos.replace('-', ' '));
  hud.style[pos.includes('bottom') ? 'bottom' : 'top'] = '16px';
  hud.style[pos.includes('left') ? 'left' : 'right'] = '16px';

  const keysWrap = document.createElement('div'); keysWrap.className = 'keys';
  const mouseWrap = document.createElement('div'); mouseWrap.className = 'mouse';
  hud.appendChild(keysWrap);
  hud.appendChild(mouseWrap);

  const keyEls = {};
  function makeKey(id, label, parent, cls) {
    const k = document.createElement('div');
    k.className = 'crk-key' + (cls ? ' ' + cls : '');
    k.innerHTML = `<div class="in"><span>${label}</span><span class="sub">AUTO</span></div>`;
    parent.appendChild(k);
    if (id) keyEls[id] = k;
    return k;
  }
  function blank() { const b = document.createElement('div'); b.className = 'crk-key blank'; keysWrap.appendChild(b); }

  blank(); makeKey('KeyW', 'W', keysWrap); blank();
  makeKey('KeyA', 'A', keysWrap); makeKey('KeyS', 'S', keysWrap); makeKey('KeyD', 'D', keysWrap);
  makeKey('Ctrl', 'Ctrl', keysWrap);
  makeKey('Shift', 'Shift', keysWrap, 'wide');
  makeKey('left', 'L Click', mouseWrap, 'mouse-key');
  makeKey('right', 'R Click', mouseWrap, 'mouse-key');

  document.body.appendChild(hud);

  function setMouseKey(side, on) {
    const el = keyEls[side];
    if (el) el.classList.toggle('on', on);
  }

  const CODE_TO_KEY = {
    KeyW: 'KeyW', KeyA: 'KeyA', KeyS: 'KeyS', KeyD: 'KeyD',
    ControlLeft: 'Ctrl', ControlRight: 'Ctrl',
    ShiftLeft: 'Shift', ShiftRight: 'Shift',
  };
  window.addEventListener('keydown', (e) => {
    const id = CODE_TO_KEY[e.code];
    if (id) keyEls[id].classList.add('on');
  }, true);
  window.addEventListener('keyup', (e) => {
    const id = CODE_TO_KEY[e.code];
    if (id) keyEls[id].classList.remove('on');
  }, true);
})();
