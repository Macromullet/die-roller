'use strict';

(() => {
  const {MAX,HALF,PIPS,clamp,randomBetween,body,bodyExtent} = RollRoom.geometry;
  const {dice:catalog,colors} = RollRoom.diceCatalog;
  const {DT,advance,launch,topFace} = RollRoom.createPhysics({onImpact:impact});
  const {rayTracer,canvasRenderer} = RollRoom;
  const $ = id => document.getElementById(id);
  const scene = $('scene');
  const picker = $('die-type');
  for (const [id,die] of Object.entries(catalog)) picker.add(new Option(die.label,id));

  let count = 2, dieType = 'd6', rollState = null, frameId = 0, lastFrame = 0, remainder = 0, sample = 0;
  const yaw = a => [0,Math.sin(a/2),0,Math.cos(a/2)];
  function staged(n) {
    return Array.from({length:n}, (_,i) => {
      const a = (i%2 ? -.38 : .32), q = yaw(a);
      const [x,y,z,w] = q, c = Math.SQRT1_2, s = (i%2 ? -1 : 1)*c;
      const d = body([(i-(n-1)*.5)*1.46,HALF,i%2 ? -.51 : .44],
        i%2 ? [x*c+w*s,y*c+z*s,z*c-y*s,w*c-x*s] : [x*c+y*s,y*c-x*s,z*c+w*s,w*c-z*s],
        undefined,undefined,catalog[dieType].shape);
      if (d.shape) d.p[1] = bodyExtent(d,1);
      return d;
    });
  }
  let dice = staged(count);
  const skipMotion = $('skip-motion');
  let renderer, canvas = $('canvas');
  function plainCanvas() {
    canvas = canvas.cloneNode(true);
    $('canvas').replaceWith(canvas);
    renderer = canvasRenderer(canvas);
    $('mode').textContent = renderer.label;
    invalidate();
  }
  try {
    const gl = canvas.getContext('webgl2',{alpha:false, antialias:false, depth:false, stencil:false});
    if (gl) {
      renderer = rayTracer(canvas,gl);
      canvas.addEventListener('webglcontextlost', e => {
        e.preventDefault();
        plainCanvas();
      }, {once:true});
    } else renderer = canvasRenderer(canvas);
  } catch (error) {
    console.warn('Ray tracing is unavailable; using the compatibility view.',error);
    plainCanvas();
  }
  $('mode').textContent = renderer.label;

  const storageKey = 'roll-room.history.v1';
  let recentRolls = [];
  try {
    const stored = JSON.parse(localStorage.getItem(storageKey));
    if (Array.isArray(stored)) recentRolls = stored
      .map(r => Array.isArray(r) ? {type:'d6',values:r} : r)
      .filter(r => r && Object.hasOwn(catalog,r.type) && Array.isArray(r.values) &&
        r.values.length>0 && r.values.length<=MAX && r.values.every(n =>
          Number.isInteger(n) && (r.type==='color' ? n>=0 && n<colors.length : n>=1 && n<=catalog[r.type].sides)))
      .slice(0,6);
  } catch { /* Local storage may be unavailable for file URLs. */ }
  const total = values => values.reduce((a,b) => a+b,0);
  function renderHistory() {
    $('empty').hidden = recentRolls.length > 0;
    $('clear').disabled = recentRolls.length === 0;
    $('history').tabIndex = recentRolls.length ? 0 : -1;
    $('history').replaceChildren(...recentRolls.map(({type,values}) => {
      const row = document.createElement('li'), split = document.createElement('span'), sum = document.createElement('strong');
      const color = type==='color';
      split.textContent = color ? values.map(i=>colors[i].name).join(', ') : values.join(' + ');
      sum.textContent = color ? catalog.color.label : type==='d6' ? total(values) : catalog[type].label+' · '+total(values);
      row.append(split,sum);
      return row;
    }));
  }
  function saveHistory() {
    try { localStorage.setItem(storageKey,JSON.stringify(recentRolls)); } catch {}
    renderHistory();
  }
  function showResult(values) {
    $('total').value = dieType==='color' ? '' : total(values);
    $('result').replaceChildren(...values.map(n => {
      if (dieType==='color') {
        const chip = document.createElement('span'), swatch = document.createElement('span');
        chip.className = 'face-color';
        swatch.className = 'face-swatch';
        swatch.style.backgroundColor = colors[n].hex;
        chip.append(swatch,colors[n].name);
        return chip;
      }
      const tile = document.createElement('span');
      if (dieType!=='d6') {
        tile.className = 'face-number';
        tile.textContent = n;
        return tile;
      }
      tile.className = 'pips';
      tile.setAttribute('role','img');
      tile.setAttribute('aria-label',String(n));
      for (const i of PIPS[n]) {
        const pip = document.createElement('span');
        pip.className = 'pip';
        pip.style.gridArea = (Math.floor(i/3)+1)+' / '+(i%3+1);
        tile.append(pip);
      }
      return tile;
    }));
  }
  let audio = null, soundOn = false, impactTime = -1, noiseBuffer = null;
  function impact(kind, speed) {
    if (!soundOn || !audio || audio.state !== 'running' || skipMotion.checked) return;
    const t = audio.currentTime;
    if (t-impactTime < .043) return;
    impactTime = t;
    const color = audio.createBiquadFilter(), source = audio.createBufferSource(), gain = audio.createGain();
    const strike = audio.createOscillator(), ring = audio.createGain();
    source.buffer = noiseBuffer;
    color.type = 'bandpass';
    color.frequency.value = kind === 'felt' ? 350 : kind === 'wood' ? 820 : 1900;
    color.Q.value = kind === 'felt' ? .65 : 1.1;
    const loudness = Math.min(.25,speed*.031);
    gain.gain.setValueAtTime(loudness,t);
    gain.gain.exponentialRampToValueAtTime(.001,t+.072);
    strike.frequency.value = (kind === 'felt' ? 114 : kind === 'wood' ? 246 : 620)*randomBetween(.8,1.2);
    ring.gain.setValueAtTime(loudness*.34,t);
    ring.gain.exponentialRampToValueAtTime(.001,t+.043);
    source.connect(color).connect(gain).connect(audio.destination);
    strike.connect(ring).connect(audio.destination);
    source.start(t); strike.start(t); strike.stop(t+.06);
  }
  const SoundContext = window.AudioContext || window.webkitAudioContext;
  if (!SoundContext) $('sound').hidden = true;
  $('sound').addEventListener('click', async () => {
    if (!SoundContext) return;
    soundOn = !soundOn;
    if (soundOn) {
      try {
        if (!audio) {
          audio = new SoundContext();
          noiseBuffer = audio.createBuffer(1,Math.ceil(audio.sampleRate*.09),audio.sampleRate);
          const data = noiseBuffer.getChannelData(0);
          for (let i=0; i<data.length; i++) data[i] = randomBetween(-1,1);
        }
        await audio.resume();
      } catch { soundOn = false; }
    }
    $('sound').setAttribute('aria-pressed',String(soundOn));
    $('sound-wave').setAttribute('d',soundOn
      ? 'M15 9a4 4 0 0 1 0 6m3-9a8 8 0 0 1 0 12' : 'm16 10 5 5m0-5-5 5');
  });
  function controlState() {
    $('count').value = count;
    picker.disabled = Boolean(rollState);
    const color = dieType==='color';
    $('result-heading').textContent = color ? 'Roll colors' : 'Roll total';
    $('total').hidden = color;
    $('less').disabled = Boolean(rollState) || count === 1;
    $('more').disabled = Boolean(rollState) || count === MAX;
    $('roll').setAttribute('aria-disabled',String(Boolean(rollState)));
    $('roll-text').textContent = rollState ? 'Rolling...' : 'Roll dice';
  }
  function schedule() {
    if (!frameId) frameId = requestAnimationFrame(frame);
  }
  function invalidate() {
    sample = 0;
    schedule();
  }
  function frame(now) {
    frameId = 0;
    if (rollState) {
      const elapsed = lastFrame ? (now-lastFrame)/1000 : 1/60;
      remainder += skipMotion.checked ? .22 : Math.min(.067,elapsed);
      lastFrame = now;
      while (remainder >= DT && rollState) {
        remainder -= DT;
        if (advance(rollState)) {
          const values = dice.map(d => {
            const result = topFace(d);
            return dieType==='color' ? result.face : result.value;
          });
          rollState = null;
          showResult(values);
          recentRolls = [{type:dieType,values},...recentRolls].slice(0,6);
          saveHistory();
          controlState();
          sample = 0;
        }
      }
      if (rollState && !skipMotion.checked) renderer.draw(dice,-1,now,dieType);
    }
    if (!rollState && sample < renderer.samples) renderer.draw(dice,sample++,now,dieType);
    if (rollState || sample < renderer.samples) schedule();
  }
  function roll() {
    if (rollState) return;
    dice = launch(count,catalog[dieType].shape);
    rollState = {dice,quiet:0};
    lastFrame = remainder = 0;
    $('total').value = '—';
    $('result').textContent = 'Waiting for the dice to settle...';
    controlState();
    schedule();
  }
  function resetTray() {
    dice = staged(count);
    $('total').value = '—';
    $('result').textContent = 'The tray is ready.';
    controlState();
    invalidate();
  }
  function changeCount(delta) {
    if (rollState) return;
    count = clamp(count+delta,1,MAX);
    resetTray();
  }
  picker.addEventListener('change',() => {
    if (rollState || !Object.hasOwn(catalog,picker.value)) return;
    dieType = picker.value;
    resetTray();
  });
  $('less').addEventListener('click',() => changeCount(-1));
  $('more').addEventListener('click',() => changeCount(1));
  $('roll').addEventListener('click',roll);
  $('clear').addEventListener('click',() => { recentRolls = []; saveHistory(); });
  document.addEventListener('keydown',e => {
    if (e.code !== 'Space' || e.repeat || e.altKey || e.ctrlKey || e.metaKey || e.shiftKey ||
        e.target?.closest?.('button,input,textarea,select,a,[contenteditable]')) return;
    e.preventDefault();
    roll();
  });
  new ResizeObserver(invalidate).observe(scene);
  renderHistory();
  controlState();
  invalidate();
})();
