(() => {
  'use strict';
  const $ = id => document.getElementById(id);
  const fields = ['workMin', 'workSec', 'restMin', 'restSec', 'rounds'];
  const clock = new IntervalTimer();
  let soundEnabled = true;
  let audio;
  let renderedIndex = -1;
  let renderedState = '';
  let renderedTime = '';
  const pad = n => String(n).padStart(2, '0');
  const formatTime = seconds => `${pad(Math.floor(seconds / 60))}:${pad(seconds % 60)}`;

  // A short, rounded wooden click, with a quieter second tap on pause.
  function playSound(type = 'start') {
    if (!soundEnabled) return;
    try {
      audio ||= new (window.AudioContext || window.webkitAudioContext)();
      if (audio.state === 'suspended') audio.resume();
      const notes = type === 'complete' ? [659, 784, 988] : type === 'phase' ? [660, 880] : type === 'pause' ? [390, 280] : [560, 740];
      notes.forEach((frequency, index) => {
        const oscillator = audio.createOscillator();
        const gain = audio.createGain();
        const at = audio.currentTime + index * (type === 'complete' || type === 'phase' ? .14 : .035);
        oscillator.type = 'sine';
        oscillator.frequency.setValueAtTime(frequency, at);
        oscillator.frequency.exponentialRampToValueAtTime(frequency * .65, at + .075);
        gain.gain.setValueAtTime(0, at);
        gain.gain.linearRampToValueAtTime(.12, at + .003);
        gain.gain.exponentialRampToValueAtTime(.001, at + (type === 'complete' ? .28 : .09));
        oscillator.connect(gain);
        gain.connect(audio.destination);
        oscillator.start(at);
        oscillator.stop(at + .3);
      });
    } catch (_) { /* The timer also works on browsers without Web Audio. */ }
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
    try { localStorage.setItem('little-interval', JSON.stringify({ ...clock.config, soundEnabled })); } catch (_) {}
    window.webkit?.messageHandlers?.interval?.postMessage({ type: 'settings', settings: { ...clock.config, soundEnabled } });
  }
  function updatePlan() {
    clock.reset(readConfig());
    const { work, rest, rounds } = clock.config;
    const total = (work + rest) * rounds;
    const hours = Math.floor(total / 3600), minutes = Math.floor(total % 3600 / 60), seconds = total % 60;
    $('session-total').textContent = [hours && `${hours}h`, minutes && `${minutes}m`, seconds && `${seconds}s`].filter(Boolean).join(' ') + ' total';
    $('timeline').replaceChildren();
    for (let round = 0; round < rounds; round++) {
      const group = document.createElement('div');
      group.className = 'timeline-round';
      for (const phase of ['work', 'rest']) {
        const segment = document.createElement('div');
        segment.className = `timeline-segment ${phase}`;
        segment.style.flex = clock.config[phase];
        segment.title = `Round ${round + 1}: ${phase}, ${formatTime(clock.config[phase])}`;
        segment.setAttribute('aria-label', segment.title);
        segment.append(document.createElement('span'));
        group.append(segment);
      }
      $('timeline').append(group);
    }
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
    $('watch-hand').style.transform = `rotate(${progress * 360}deg)`;
    if (time !== renderedTime) {
      $('watch-time').textContent = time;
      document.title = state === 'ready' ? 'Little Interval — Work. Rest. Repeat.' : complete ? 'Nicely done! — Little Interval' : `${time} · ${phase === 'work' ? 'Work' : 'Rest'} — Little Interval`;
      renderedTime = time;
    }
    $('round-label').textContent = `ROUND ${pad(round)} / ${pad(config.rounds)}`;
    const segments = $('timeline').querySelectorAll('.timeline-segment');
    segments.forEach((segment, index) => {
      segment.classList.toggle('done', complete || index < phaseIndex);
      segment.classList.toggle('current', !complete && state !== 'ready' && index === phaseIndex);
      segment.firstElementChild.style.width = !complete && index === phaseIndex ? `${progress * 100}%` : '0%';
    });
    if (state !== renderedState || phaseIndex !== renderedIndex) {
      $('timer-panel').classList.toggle('running', state === 'running');
      $('timer-panel').classList.toggle('resting', phase === 'rest');
      $('timer-panel').classList.toggle('completed', complete);
      $('work-chip').classList.toggle('active', phase === 'work' && !complete);
      $('rest-chip').classList.toggle('active', phase === 'rest' && !complete);
      $('status').lastChild.textContent = ' ' + ({ ready: 'READY WHEN YOU ARE', running: phase === 'work' ? 'A LITTLE FOCUS TIME' : 'TAKE A LITTLE BREATHER', paused: 'TAKE YOUR TIME · PAUSED', complete: 'ALL DONE. NICELY DONE.' }[state]);
      $('watch-phase').textContent = complete ? 'NICELY DONE!' : state === 'paused' ? 'ON A LITTLE PAUSE' : phase === 'work' ? 'LET’S FOCUS' : 'BREATHE EASY';
      $('start-label').textContent = { ready: 'Let’s begin', running: 'Pause timer', paused: 'Keep going', complete: 'Go again' }[state];
      $('start-icon').textContent = state === 'running' ? 'Ⅱ' : '▶';
      $('start').setAttribute('aria-label', { ready: 'Start session', running: 'Pause timer', paused: 'Resume timer', complete: 'Start a new session' }[state]);
      $('skip').disabled = state === 'ready' || complete;
      const locked = state === 'running' || state === 'paused';
      for (const id of fields) $(id).disabled = locked;
      document.querySelectorAll('[data-adjust]').forEach(button => { button.disabled = locked; });
      $('settings-note').textContent = locked ? 'Reset the session to adjust your rhythm.' : 'Yours to adjust until you press start.';
      $('session-caption').textContent = complete ? 'You made time for yourself. That counts.' : `${config.rounds} round${config.rounds === 1 ? '' : 's'}. A fresh start with every one.`;
      $('session-progress').textContent = complete ? 'GOOD WORK ✦' : state === 'ready' ? 'LET’S DO THIS ↗' : `${Math.min(phaseIndex, config.rounds * 2)} / ${config.rounds * 2} INTERVALS DONE`;
      renderedState = state;
      renderedIndex = phaseIndex;
    }
    if (changed) window.webkit?.messageHandlers?.interval?.postMessage({ type: 'state', state, phase, time, round, rounds: config.rounds });
  }

  function toggle() {
    if (clock.state === 'running') {
      clock.pause();
      playSound('pause');
      announce(clock.state === 'complete' ? 'Session complete. Nicely done!' : 'Timer paused.');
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
    announce('Session reset. Ready when you are.');
    render();
  });
  $('skip').addEventListener('click', () => {
    clock.skip();
    playSound(clock.state === 'complete' ? 'complete' : 'phase');
    announce(clock.state === 'complete' ? 'Session complete. Nicely done!' : `${clock.phase} interval. Round ${clock.round}.`);
    render();
  });
  function renderSound() {
    $('sound').setAttribute('aria-pressed', String(soundEnabled));
    $('sound').setAttribute('aria-label', `Turn sound ${soundEnabled ? 'off' : 'on'}`);
    $('sound').querySelector('span').textContent = `Sound ${soundEnabled ? 'on' : 'off'}`;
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
  const ticks = $('dial-ticks');
  for (let n = 0; n < 60; n++) {
    const tick = document.createElementNS('http://www.w3.org/2000/svg', 'rect');
    const major = n % 5 === 0;
    tick.setAttribute('x', major ? '198' : '199');
    tick.setAttribute('y', '76');
    tick.setAttribute('width', major ? '4' : '2');
    tick.setAttribute('height', major ? '11' : '5');
    tick.setAttribute('fill', major ? '#66715d' : '#aeb29b');
    tick.setAttribute('transform', `rotate(${n * 6} 200 214)`);
    ticks.append(tick);
  }
  try {
    const saved = window.littleIntervalSettings || JSON.parse(localStorage.getItem('little-interval'));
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
  if (window.webkit?.messageHandlers?.interval) document.querySelector('.brand').addEventListener('click', event => event.preventDefault());
  updatePlan();
  function tick() {
    if (clock.state !== 'running') return;
    if (clock.tick()) {
      playSound(clock.state === 'complete' ? 'complete' : 'phase');
      announce(clock.state === 'complete' ? 'All rounds complete. Nicely done!' : `${clock.phase === 'work' ? 'Time to focus' : 'Time for a breather'}. Round ${clock.round} of ${clock.config.rounds}.`);
    }
    render();
  }
  window.littleIntervalTick = tick;
  setInterval(tick, 100);
})();
