// ==UserScript==
// @name         CubeRealm Hold-to-Autoclick + Rainbow Key HUD
// @namespace    https://cuberealm.io/
// @version      3.1
// @description  Press P to arm, then hold left/right mouse to auto-click. Rainbow key visualizer.
// @match        https://cuberealm.io/*
// @match        https://*.cuberealm.io/*
// @run-at       document-start
// @grant        none
// ==/UserScript==

(function () {
  'use strict';

  // ---------- CONFIG ----------
  const CONFIG = {
    toggleKey: 'KeyP',
    cps: { left: 1.5, right: 1.5 }, // clicks per second for each button
    holdMs: 60,                     // how long each click stays pressed
    gapMs: 40,                      // release time before each new press
    hudScale: 1,
    hudPosition: 'bottom-left',     // bottom-left | bottom-right | top-left | top-right
  };
  // ----------------------------

  const SIDES = {
    left:  { button: 0, mask: 1 },
    right: { button: 2, mask: 2 },
  };

  let armed = false;
  const held = { left: false, right: false };   // what your real mouse is doing
  const loops = { left: null, right: null };    // running autoclick loops
  const keyEls = {};
  let hud = null;
  const sent = { left: 0, right: 0 };           // simulated clicks so far

  // ---------- Synthetic input ----------
  function fire(type, side) {
    const target = document.pointerLockElement || document.querySelector('canvas') || document.body;
    if (!target) return;
    const r = target.getBoundingClientRect();
    const x = r.left + r.width / 2;
    const y = r.top + r.height / 2;
    const init = {
      bubbles: true, cancelable: true, composed: true, view: window,
      clientX: x, clientY: y,
      button: SIDES[side].button,
      buttons: type === 'down' ? SIDES[side].mask : 0,
    };
    target.dispatchEvent(new PointerEvent('pointer' + type, {
      ...init, pointerId: 1, pointerType: 'mouse', isPrimary: true,
    }));
    target.dispatchEvent(new MouseEvent('mouse' + type, init));
  }

  // ---------- Autoclick loop ----------
  // Each cycle: release -> short gap -> press -> hold -> release -> wait.
  // The first release matters because the game still thinks you're holding.
  function startLoop(side) {
    if (!armed || !held[side] || loops[side]) return;
    const loop = { timer: null };
    loops[side] = loop;
    const period = 1000 / CONFIG.cps[side];
    const later = (ms, fn) => {
      loop.timer = setTimeout(() => { if (loops[side] === loop) fn(); }, ms);
    };

    function cycle() {
      fire('up', side);
      later(CONFIG.gapMs, () => {
        fire('down', side);
        sent[side]++;
        paintStatus();
        later(CONFIG.holdMs, () => {
          fire('up', side);
          later(Math.max(10, period - CONFIG.gapMs - CONFIG.holdMs), cycle);
        });
      });
    }

    // Your real press counts as the first click.
    later(Math.max(10, period - CONFIG.gapMs), cycle);
    paintMouse(side);
  }

  function stopLoop(side) {
    const loop = loops[side];
    if (!loop) return;
    clearTimeout(loop.timer);
    loops[side] = null;
    fire('up', side); // never leave a fake button stuck down
    paintMouse(side);
  }

  function press(side) {
    held[side] = true;
    paintMouse(side);
    startLoop(side);
  }

  function release(side) {
    held[side] = false;
    stopLoop(side);
    paintMouse(side);
  }

  function setArmed(on) {
    armed = on;
    ['left', 'right'].forEach((side) => (on ? startLoop(side) : stopLoop(side)));
    paintStatus();
  }

  // ---------- Real mouse ----------
  const sideOf = (button) => (button === 0 ? 'left' : button === 2 ? 'right' : null);

  function onDown(e) {
    const side = sideOf(e.button);
    if (e.isTrusted && side && !held[side]) press(side);
  }
  function onUp(e) {
    const side = sideOf(e.button);
    if (e.isTrusted && side) release(side);
  }
  // Catches releases the game swallowed (menus, pointer lock changes).
  function onMove(e) {
    if (!e.isTrusted) return;
    if (held.left && !(e.buttons & 1)) release('left');
    if (held.right && !(e.buttons & 2)) release('right');
  }

  ['mousedown', 'pointerdown'].forEach((t) => window.addEventListener(t, onDown, true));
  ['mouseup', 'pointerup'].forEach((t) => window.addEventListener(t, onUp, true));
  ['mousemove', 'pointermove'].forEach((t) => window.addEventListener(t, onMove, true));

  // ---------- Keyboard ----------
  const CODE_TO_KEY = {
    KeyW: 'W', KeyA: 'A', KeyS: 'S', KeyD: 'D',
    ControlLeft: 'Ctrl', ControlRight: 'Ctrl',
    ShiftLeft: 'Shift', ShiftRight: 'Shift',
  };

  const isTyping = (el) =>
    el && (el.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(el.tagName));

  window.addEventListener('keydown', (e) => {
    const id = CODE_TO_KEY[e.code];
    if (id) light(id, true);
    if (e.code === CONFIG.toggleKey && !e.repeat && !e.altKey && !e.metaKey && !isTyping(e.target)) {
      if (e.ctrlKey) e.preventDefault(); // Ctrl-sprinting + P shouldn't print
      setArmed(!armed);
    }
  }, true);

  window.addEventListener('keyup', (e) => {
    const id = CODE_TO_KEY[e.code];
    if (id) light(id, false);
  }, true);

  function releaseAll() {
    release('left');
    release('right');
    Object.values(CODE_TO_KEY).forEach((id) => light(id, false));
  }
  window.addEventListener('blur', releaseAll);
  document.addEventListener('visibilitychange', () => { if (document.hidden) releaseAll(); });

  // ---------- HUD ----------
  const CSS = `
    #crk-hud {
      position: fixed; z-index: 2147483647; pointer-events: none; user-select: none;
      display: grid; grid-template-columns: repeat(6, 22px); grid-auto-rows: 44px; gap: 6px;
      font: 700 13px/1 system-ui, "Segoe UI", sans-serif; color: #fff;
    }
    .crk-key {
      position: relative; isolation: isolate;
      display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 3px;
      border-radius: 9px; transition: transform .08s ease;
      text-shadow: 0 1px 3px rgba(0,0,0,.8);
    }
    .crk-key::before, .crk-key::after { content: ""; position: absolute; z-index: -1; transition: .12s ease; }
    /* rainbow edge: each column is offset so the colour sweeps across the board */
    .crk-key::before {
      inset: 0; border-radius: 9px;
      background: linear-gradient(120deg, hsl(var(--h) 100% 62%), hsl(calc(var(--h) + 60) 100% 62%));
      animation: crk-hue 4s linear infinite;
    }
    .crk-key::after { inset: 1.5px; border-radius: 7.5px; background: rgba(12,13,20,.88); }
    .crk-key.on { transform: scale(.94); }
    .crk-key.on::before { box-shadow: 0 0 14px hsl(var(--h) 100% 62%); }
    .crk-key.on::after { background: rgba(12,13,20,.28); }
    .crk-key small { font-size: 9px; letter-spacing: 1px; opacity: .65; }
    .crk-key.auto small { opacity: 1; }
    #crk-status {
      grid-column: 1 / -1; height: 24px; border-radius: 7px; align-self: start;
      display: flex; align-items: center; justify-content: center; gap: 7px;
      background: rgba(12,13,20,.88); font-size: 10px; letter-spacing: 1.5px;
    }
    #crk-status i { width: 7px; height: 7px; border-radius: 50%; background: #666b7a; }
    #crk-status.armed i { background: #3dff8b; box-shadow: 0 0 8px #3dff8b; }
    @keyframes crk-hue { to { filter: hue-rotate(360deg); } }
  `;

  function light(id, on) {
    if (keyEls[id]) keyEls[id].classList.toggle('on', on);
  }

  function paintMouse(side) {
    const el = keyEls[side];
    if (!el) return;
    el.classList.toggle('on', held[side]);
    el.classList.toggle('auto', !!loops[side]);
    el.querySelector('small').textContent =
      loops[side] ? `${CONFIG.cps[side]} CPS` : side === 'left' ? 'LEFT' : 'RIGHT';
  }

  function paintStatus() {
    const el = hud && hud.querySelector('#crk-status');
    if (!el) return;
    el.classList.toggle('armed', armed);
    el.querySelector('span').textContent =
      `AUTO ${armed ? 'ON' : 'OFF'} · L ${sent.left} · R ${sent.right}`;
  }

  function buildHud() {
    if (document.getElementById('crk-hud')) return;

    const style = document.createElement('style');
    style.textContent = CSS;
    (document.head || document.documentElement).appendChild(style);

    hud = document.createElement('div');
    hud.id = 'crk-hud';
    const [v, h] = CONFIG.hudPosition.split('-');
    hud.style[v] = '16px';
    hud.style[h] = '16px';
    hud.style.transformOrigin = `${v} ${h}`;
    hud.style.transform = `scale(${CONFIG.hudScale})`;

    // id, label, row, start column, column span, hue, subtitle
    [
      ['W', 'W', 1, 3, 2, 90],
      ['A', 'A', 2, 1, 2, 0],
      ['S', 'S', 2, 3, 2, 90],
      ['D', 'D', 2, 5, 2, 180],
      ['Shift', 'SHIFT', 3, 1, 3, 30],
      ['Ctrl', 'CTRL', 3, 4, 3, 150],
      ['left', 'LMB', 4, 1, 3, 30, 'LEFT'],
      ['right', 'RMB', 4, 4, 3, 150, 'RIGHT'],
    ].forEach(([id, label, row, col, span, hue, sub]) => {
      const k = document.createElement('div');
      k.className = 'crk-key';
      k.style.gridArea = `${row} / ${col} / auto / span ${span}`;
      k.style.setProperty('--h', hue);
      k.innerHTML = `<span>${label}</span>` + (sub ? `<small>${sub}</small>` : '');
      hud.appendChild(k);
      keyEls[id] = k;
    });

    const status = document.createElement('div');
    status.id = 'crk-status';
    status.innerHTML = '<i></i><span></span>';
    hud.appendChild(status);

    document.body.appendChild(hud);
    paintStatus();
  }

  if (document.body) buildHud();
  else document.addEventListener('DOMContentLoaded', buildHud);
})();
