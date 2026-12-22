(() => {
  'use strict';
  const $ = id => document.getElementById(id);
  const appName = document.title;
  const settingsKey = 'little-interval'; // Retain preferences from earlier versions.
  const fields = ['workMin', 'workSec', 'restMin', 'restSec', 'rounds'];
  const clock = new IntervalTimer();
  let soundEnabled = true;
  let audio;
  let renderedIndex = -1;
  let renderedState = '';
  let renderedTime = '';
  const pad = n => String(n).padStart(2, '0');
  const formatTime = seconds => `${pad(Math.floor(seconds / 60))}:${pad(seconds % 60)}`;

  // A damped switch impact, low body resonance, and a quiet mechanical rebound.
  function playSound(type = 'start') {
    if (!soundEnabled) return;
    try {
      audio ||= new (window.AudioContext || window.webkitAudioContext)();
      if (audio.state === 'suspended') audio.resume();
      const click = (at, strength) => {
        const buffer = audio.createBuffer(1, Math.ceil(audio.sampleRate * .055), audio.sampleRate);
        const samples = buffer.getChannelData(0);
        for (let i = 0; i < samples.length; i++) samples[i] = (Math.random() * 2 - 1) * Math.exp(-i / (audio.sampleRate * .009));
        const impact = audio.createBufferSource();
        impact.buffer = buffer;
        const filter = audio.createBiquadFilter();
        filter.type = 'lowpass';
        filter.frequency.value = 2400;
        filter.Q.value = .65;
        const impactGain = audio.createGain();
        impactGain.gain.value = .48 * strength;
        impact.connect(filter).connect(impactGain).connect(audio.destination);
        impact.start(at);
        impact.onended = () => { impact.disconnect(); filter.disconnect(); impactGain.disconnect(); };

        const body = audio.createOscillator();
        const bodyGain = audio.createGain();
        body.type = 'triangle';
        body.frequency.setValueAtTime(type === 'pause' ? 155 : 190, at);
        body.frequency.exponentialRampToValueAtTime(78, at + .065);
        bodyGain.gain.setValueAtTime(0, at);
        bodyGain.gain.linearRampToValueAtTime(.23 * strength, at + .002);
        bodyGain.gain.exponentialRampToValueAtTime(.0001, at + .075);
        body.connect(bodyGain).connect(audio.destination);
        body.start(at);
        body.stop(at + .08);
        body.onended = () => { body.disconnect(); bodyGain.disconnect(); };
      };
      const at = audio.currentTime + .005;
      click(at, .8);
      click(at + .024, .23);
      if (type === 'complete') click(at + .16, .65);
    } catch (_) { /* The timer also works on browsers without Web Audio. */ }
  }

  const digitSegments = {
    '0': 'abcdef', '1': 'bc', '2': 'abged', '3': 'abgcd',
    '4': 'fgbc', '5': 'afgcd', '6': 'afgecd', '7': 'abc', '8': 'abcdefg', '9': 'abfgcd'
  };
  const segmentRects = {
    a: [6, 0, 18, 6], b: [24, 6, 6, 18], c: [24, 30, 6, 18],
    d: [6, 48, 18, 6], e: [0, 30, 6, 18], f: [0, 6, 6, 18], g: [6, 24, 18, 6]
  };
  function drawDigits(phase, seconds) {
    const text = formatTime(seconds);
    const svg = $(phase + '-digits');
    if (svg.dataset.time === text) return;
    svg.dataset.time = text;
    $(phase + '-time').textContent = text;
    const fragment = document.createDocumentFragment();
    let offset = 0;
    const rect = (x, y, width, height, on) => {
      const shape = document.createElementNS('http://www.w3.org/2000/svg', 'rect');
      for (const [key, value] of Object.entries({ x, y, width, height })) shape.setAttribute(key, value);
      shape.setAttribute('class', 'digit-segment' + (on ? ' on' : ''));
      fragment.append(shape);
    };
    for (const character of text) {
      if (character === ':') {
        rect(offset + 3, 15, 6, 6, true);
        rect(offset + 3, 33, 6, 6, true);
        offset += 18;
      } else {
        for (const [segment, [x, y, width, height]] of Object.entries(segmentRects)) rect(offset + x, y, width, height, digitSegments[character].includes(segment));
        offset += 36;
      }
    }
    svg.setAttribute('viewBox', `0 0 ${offset - 6} 54`);
    svg.replaceChildren(fragment);
  }

  function announce(message) { $('announcement').textContent = message; }
  function readConfig() {
    for (const id of fields) {
      const input = $(id);
      const fallback = id === 'rounds' ? 1 : 0;
      input.value = Math.max(Number(input.min), Math.min(Number(input.max), Math.round(Number(input.value) || fallback)));
    }
    for (const phase of ['work', 'rest']) {
      if (+$(phase + 'Min').value === 0 && +$(phase + 'Sec').value === 0) $(phase + 'Sec').value = 1;
    }
    return { work: +$('workMin').value * 60 + +$('workSec').value, rest: +$('restMin').value * 60 + +$('restSec').value, rounds: +$('rounds').value };
  }
  function save() {
    try { localStorage.setItem(settingsKey, JSON.stringify({ ...clock.config, soundEnabled })); } catch (_) {}
    window.webkit?.messageHandlers?.interval?.postMessage({ type: 'settings', settings: { ...clock.config, soundEnabled } });
  }
  function updatePlan() {
    clock.reset(readConfig());
    const { work, rest, rounds } = clock.config;
    const total = (work + rest) * rounds;
    const hours = Math.floor(total / 3600), minutes = Math.floor(total % 3600 / 60), seconds = total % 60;
    $('session-total').textContent = 'Total ' + [hours && `${hours}h`, minutes && `${minutes}m`, seconds && `${seconds}s`].filter(Boolean).join(' ');
    save();
    render();
  }

  function render() {
    const { phase, round, state, config, phaseIndex } = clock;
    const complete = state === 'complete';
    const seconds = Math.ceil(clock.remaining / 1000);
    const time = formatTime(seconds);
    const changed = time !== renderedTime || state !== renderedState || phaseIndex !== renderedIndex;
    const progress = complete ? 1 : Math.min(1, Math.max(0, 1 - clock.remaining / clock.duration));
    for (const side of ['work', 'rest']) {
      const active = side === phase && !complete;
      drawDigits(side, complete ? 0 : active ? seconds : config[side]);
      $(side + '-display').classList.toggle('active', active);
      $(side + '-state').textContent = complete ? 'DONE' : active ? { ready: 'READY', running: 'ACTIVE', paused: 'PAUSED' }[state] : 'STANDBY';
      $(side + '-progress').style.width = `${complete ? 100 : active ? progress * 100 : 0}%`;
      const paddle = $(side + '-paddle');
      paddle.disabled = complete ? side !== 'work' : !active;
      const lastRest = phase === 'rest' && round === config.rounds;
      const action = complete ? 'Restart session' : state === 'running' ? lastRest ? 'Complete session' : `End ${phase} and start ${phase === 'work' ? 'rest' : 'work'}` : `${state === 'paused' ? 'Resume' : 'Start'} ${side} timer`;
      const label = paddle.disabled ? `${side === 'work' ? 'Work' : 'Rest'} paddle inactive` : action;
      paddle.setAttribute('aria-label', label);
      paddle.title = label;
    }
    if (changed) document.title = state === 'ready' ? appName : complete ? `Complete — ${appName}` : `${time} · ${phase === 'work' ? 'Work' : 'Rest'} — ${appName}`;
    $('round-label').textContent = `${round} / ${config.rounds}`;
    $('round-label').setAttribute('aria-label', `Round ${round} of ${config.rounds}`);
    if (state !== renderedState || phaseIndex !== renderedIndex) {
      $('timer-panel').classList.toggle('running', state === 'running');
      $('timer-panel').classList.toggle('resting', phase === 'rest');
      $('timer-panel').classList.toggle('completed', complete);
      $('status').textContent = { ready: 'READY', running: 'RUNNING', paused: 'PAUSED', complete: 'COMPLETE' }[state];
      $('start-label').textContent = { ready: 'Start', running: 'Pause', paused: 'Resume', complete: 'Restart' }[state];
      $('start-icon').textContent = state === 'running' ? 'Ⅱ' : '▶';
      $('start').setAttribute('aria-label', { ready: 'Start session', running: 'Pause timer', paused: 'Resume timer', complete: 'Start a new session' }[state]);
      $('skip').disabled = state === 'ready' || complete;
      const locked = state === 'running' || state === 'paused';
      for (const id of fields) $(id).disabled = locked;
      document.querySelectorAll('[data-adjust]').forEach(button => { button.disabled = locked; });
      $('settings-note').textContent = locked ? 'Reset to edit.' : '';
      renderedState = state;
      renderedIndex = phaseIndex;
    }
    if (changed) window.webkit?.messageHandlers?.interval?.postMessage({ type: 'state', state, phase, time, round, rounds: config.rounds });
    renderedTime = time;
  }

  function toggle() {
    if (clock.state === 'running') {
      clock.pause();
      playSound('pause');
      announce(clock.state === 'complete' ? 'Session complete.' : 'Timer paused.');
    } else {
      clock.start();
      playSound('start');
      announce(`${clock.phase === 'work' ? 'Work' : 'Rest'} timer started. Round ${clock.round} of ${clock.config.rounds}.`);
    }
    render();
  }
  $('start').addEventListener('click', toggle);
  $('reset').addEventListener('click', () => {
    clock.reset();
    renderedState = '';
    renderedTime = '';
    playSound('pause');
    announce('Session reset.');
    render();
  });
  function skip() {
    clock.skip();
    playSound(clock.state === 'complete' ? 'complete' : 'phase');
    announce(clock.state === 'complete' ? 'Session complete.' : `${clock.phase} interval. Round ${clock.round}.`);
    render();
  }
  $('skip').addEventListener('click', skip);
  for (const side of ['work', 'rest']) $(side + '-paddle').addEventListener('click', () => {
    if (clock.state === 'running') skip();
    else toggle();
  });
  function renderSound() {
    $('sound').setAttribute('aria-pressed', String(soundEnabled));
    $('sound').setAttribute('aria-label', `Turn sound ${soundEnabled ? 'off' : 'on'}`);
    $('sound').title = `Turn sound ${soundEnabled ? 'off' : 'on'}`;
  }
  $('sound').addEventListener('click', () => { soundEnabled = !soundEnabled; renderSound(); playSound(); save(); });
  document.querySelectorAll('[data-adjust]').forEach(button => button.addEventListener('click', () => {
    const [id, step] = button.dataset.adjust.split(':');
    const input = $(id);
    input.value = Math.max(+input.min, Math.min(+input.max, +input.value + +step));
    renderedState = '';
    updatePlan();
  }));
  for (const id of fields) $(id).addEventListener('change', () => { renderedState = ''; updatePlan(); });
  document.addEventListener('keydown', event => {
    if (event.code === 'Space' && !event.repeat && !/INPUT|TEXTAREA|BUTTON|SELECT|A/.test(event.target.tagName)) { event.preventDefault(); toggle(); }
  });
  try {
    const saved = window.dualTimerSettings || JSON.parse(localStorage.getItem(settingsKey));
    if (saved && typeof saved === 'object') {
      for (const phase of ['work', 'rest']) {
        if (Number.isFinite(saved[phase]) && saved[phase] > 0) {
          $(phase + 'Min').value = Math.floor(saved[phase] / 60);
          $(phase + 'Sec').value = saved[phase] % 60;
        }
      }
      if (Number.isFinite(saved.rounds)) $('rounds').value = saved.rounds;
      if (typeof saved.soundEnabled === 'boolean') soundEnabled = saved.soundEnabled;
    }
  } catch (_) {}
  renderSound();
  const native = window.webkit?.messageHandlers?.interval;
  if (native) document.body.classList.add('native');
  function toggleSettings() {
    const open = $('settings').hidden;
    $('settings').hidden = !open;
    $('settings-toggle').setAttribute('aria-expanded', String(open));
  }
  $('settings-toggle').addEventListener('click', toggleSettings);
  $('close-window').addEventListener('click', () => native?.postMessage({ type: 'close' }));
  // Report the visible case and button positions in WebKit points from the top left.
  if (native) new ResizeObserver(() => {
    const shell = document.querySelector('.case-outline').getBoundingClientRect();
    const controls = document.querySelector('.control-bar').getBoundingClientRect();
    const button = $('minimize-slot').getBoundingClientRect();
    native.postMessage({
      type: 'resize', height: Math.ceil($('timer-panel').getBoundingClientRect().height),
      faces: [shell.left, shell.top, shell.width, controls.top - shell.top],
      minimize: [button.left, button.top, button.width, button.height]
    });
  }).observe($('timer-panel'));
  updatePlan();
  function tick() {
    if (clock.state !== 'running') return;
    if (clock.tick()) {
      playSound(clock.state === 'complete' ? 'complete' : 'phase');
      announce(clock.state === 'complete' ? 'All rounds complete.' : `${clock.phase === 'work' ? 'Work' : 'Rest'}. Round ${clock.round} of ${clock.config.rounds}.`);
    }
    render();
  }
  window.dualTimerTick = tick;
  setInterval(tick, 100);
})();
