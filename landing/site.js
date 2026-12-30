(() => {
  const CHARACTERS = [
    { name: 'Vanguard', role: 'Frontline', img: 'assets/vanguard.jpg', desc: 'Balanced sword duelist built to hold the center row and scale with forged blades.' },
    { name: 'Ironclad', role: 'Tank', img: 'assets/ironclad.jpg', desc: 'Heavy shield guardian who absorbs frontline pressure while ranged allies fire.' },
    { name: 'Skirmisher', role: 'Ranger', img: 'assets/skirmisher.jpg', desc: 'Fast bow fighter specializing in steady backline damage and critical hits.' },
    { name: 'Arcanist', role: 'Fire Mage', img: 'assets/arcanist.jpg', desc: 'Casts sweeping fire blasts across clustered waves and elite ambushes.' },
    { name: 'Sunweaver', role: 'Healer', img: 'assets/sunweaver.jpg', desc: 'Keeps frontline fighters standing longer with steady radiant healing and wards.' },
    { name: 'Sky Knight', role: 'Elite', img: 'assets/knight.jpg', desc: 'High-impact champion that hits hard through late-run armor.' },
    { name: 'Alchemist', role: 'Support', img: 'assets/alchemist.jpg', desc: 'Blends volatile flasks for burn damage, debuffs, and utility across lanes.' },
    { name: 'Sentinel', role: 'Warden', img: 'assets/sentinel.jpg', desc: 'Armored disruptor trained to counter casters and anchor boss waves.' },
    { name: 'Bombardier', role: 'Siege', img: 'assets/bombardier.jpg', desc: 'Explosive specialist that clears stacked swarms with splash strikes.' },
    { name: 'Alpha Warg', role: 'Pack', img: 'assets/warg.jpg', desc: 'Fast melee hunter that punishes exposed ranged enemies and sustains via lifesteal.' },
    { name: 'Iron Warchief', role: 'Mercenary', img: 'assets/orc.jpg', desc: 'Heavy axe brute built for brawling frontline clashes and crits.' },
  ];

  const BOSSES = [
    { name: 'Gatebreaker', role: 'Siege Juggernaut', img: 'assets/gatebreaker.jpg', desc: 'Crushing heavy bruiser that slams the frontline with high-damage shockwaves.' },
    { name: 'Mirror Queen', role: 'Illusion Sovereign', img: 'assets/mirror_queen.jpg', desc: 'Deceptive cavern ruler that pressures your backline with arcane volleys.' },
    { name: 'Time Warden', role: 'Chrono Sentinel', img: 'assets/time_warden.jpg', desc: 'Relentless guardian that manipulates combat pacing across prolonged waves.' },
    { name: 'Reel Eater', role: 'Slot Devourer', img: 'assets/reel_eater.jpg', desc: 'Endgame horror built to corrupt your board and test maxed squads.' },
  ];

  const ARENAS = [
    { name: 'Sunlit Glade', tag: 'Arena 1', img: 'assets/bg_meadow.jpg', desc: 'Meadow roads with goblin ambushes, shrines, and merchant supply caches.' },
    { name: 'Deep Cavern', tag: 'Arena 2', img: 'assets/bg_cavern.jpg', desc: 'Underground vaults patrolled by void assassins and the Mirror Queen.' },
    { name: 'Redrock Canyon', tag: 'Arena 3', img: 'assets/bg_canyon.jpg', desc: 'Sandstone ridges leading straight into the crater of the Ash Colossus.' },
    { name: 'Frostveil Citadel', tag: 'Arena 4', img: 'assets/bg_winter.jpg', desc: 'Snowed-in watchtowers and glacial vaults climbing toward the summit.' },
    { name: 'Sky Citadel', tag: 'Arena 5', img: 'assets/bg_sky.jpg', desc: 'High stone bridges suspended above the clouds.' },
    { name: 'Sunken Sanctum', tag: 'Arena 6', img: 'assets/bg_sunken.jpg', desc: 'Flooded temple halls packed with relics and tight choke points.' },
    { name: 'Obsidian Caldera', tag: 'Arena 7', img: 'assets/bg_obsidian.jpg', desc: 'Volcanic black-glass crossings built for late-run squads.' },
    { name: 'Starlight Nexus', tag: 'Arena 8', img: 'assets/bg_starlight.jpg', desc: 'Endgame arena where Infinite Mode scaling hits hardest.' },
  ];

  // Mobile nav
  const navToggle = document.getElementById('navToggle');
  const navLinks = document.getElementById('navLinks');
  if (navToggle && navLinks) {
    navToggle.addEventListener('click', () => {
      const open = navLinks.classList.toggle('open');
      navToggle.setAttribute('aria-expanded', String(open));
    });
    navLinks.querySelectorAll('a').forEach((a) => {
      a.addEventListener('click', () => {
        navLinks.classList.remove('open');
        navToggle.setAttribute('aria-expanded', 'false');
      });
    });
  }

  // Tactile Web Audio swipe SFX (distinct pitch per deck: hero / arena / boss)
  let audioCtx = null;
  let sfxOn = true;
  function getAudioCtx() {
    if (!sfxOn) return null;
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return null;
    if (!audioCtx) audioCtx = new AC();
    if (audioCtx.state === 'suspended') audioCtx.resume().catch(() => {});
    return audioCtx;
  }
  function playSwipeSfx(kind = 'hero', dir = 1) {
    const ctx = getAudioCtx();
    if (!ctx) return;
    try {
      const now = ctx.currentTime;
      const dur = kind === 'arena' ? 0.14 : kind === 'boss' ? 0.16 : 0.095;
      // Short filtered noise card-flick
      const bufSize = Math.floor(ctx.sampleRate * dur);
      const buf = ctx.createBuffer(1, bufSize, ctx.sampleRate);
      const data = buf.getChannelData(0);
      for (let i = 0; i < bufSize; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / bufSize);
      const noise = ctx.createBufferSource();
      noise.buffer = buf;

      const filter = ctx.createBiquadFilter();
      filter.type = 'bandpass';
      const startF = kind === 'boss' ? 320 : kind === 'arena' ? 520 : 950;
      const endF = dir > 0 ? startF * 1.9 : startF * 0.58;
      filter.frequency.setValueAtTime(startF, now);
      filter.frequency.exponentialRampToValueAtTime(Math.max(120, endF), now + dur);
      filter.Q.value = kind === 'hero' ? 1.8 : 1.2;

      const ng = ctx.createGain();
      ng.gain.setValueAtTime(0.001, now);
      ng.gain.linearRampToValueAtTime(kind === 'boss' ? 0.14 : 0.10, now + 0.015);
      ng.gain.exponentialRampToValueAtTime(0.001, now + dur);
      noise.connect(filter).connect(ng).connect(ctx.destination);
      noise.start(now);

      // Subtle tactile tick tone
      const osc = ctx.createOscillator();
      const og = ctx.createGain();
      osc.type = kind === 'boss' ? 'triangle' : 'sine';
      const baseHz = kind === 'boss' ? 120 : kind === 'arena' ? 210 : 390;
      osc.frequency.setValueAtTime(baseHz, now);
      osc.frequency.exponentialRampToValueAtTime(baseHz * (dir > 0 ? 1.22 : 0.84), now + 0.055);
      og.gain.setValueAtTime(0.001, now);
      og.gain.linearRampToValueAtTime(kind === 'boss' ? 0.08 : 0.05, now + 0.008);
      og.gain.exponentialRampToValueAtTime(0.001, now + 0.065);
      osc.connect(og).connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 0.07);
    } catch {}
  }

  document.querySelectorAll('[data-sfx-toggle]').forEach((btn) => {
    btn.addEventListener('click', () => {
      sfxOn = !sfxOn;
      document.querySelectorAll('[data-sfx-toggle]').forEach((b) => {
        b.textContent = sfxOn ? 'Sound: On' : 'Sound: Off';
        b.classList.toggle('on', sfxOn);
        b.setAttribute('aria-pressed', String(sfxOn));
      });
      if (sfxOn) playSwipeSfx('hero', 1);
    });
  });

  // Remove magenta/pink chroma-key background & tightly frame each sprite over pale sky blue
  const keyedCache = new Map();
  function keySpriteToSkyBlue(src, imgEl) {
    if (keyedCache.has(src)) {
      imgEl.src = keyedCache.get(src);
      return;
    }
    const probe = new Image();
    probe.decoding = 'async';
    probe.onload = () => {
      try {
        const sw = Math.min(512, probe.naturalWidth || 512);
        const sh = Math.min(512, probe.naturalHeight || 512);
        const tmp = document.createElement('canvas');
        tmp.width = sw;
        tmp.height = sh;
        const tctx = tmp.getContext('2d');
        tctx.drawImage(probe, 0, 0, sw, sh);
        const id = tctx.getImageData(0, 0, sw, sh);
        const d = id.data;
        let minX = sw, minY = sh, maxX = 0, maxY = 0;
        let removed = 0;

        for (let y = 0; y < sh; y++) {
          for (let x = 0; x < sw; x++) {
            const i = (y * sw + x) * 4;
            const r = d[i], g = d[i + 1], b = d[i + 2];
            const isMag = (r > 155 && b > 155 && g < 118 && Math.abs(r - b) < 92)
              || (r > 125 && b > 125 && g < 85 && (r - g) > 65 && (b - g) > 65)
              || (r > 170 && b > 140 && g < 130 && r - g > 50 && b - g > 30);
            if (isMag) {
              d[i + 3] = 0;
              removed++;
              continue;
            }
            // Defringe pink/magenta edge bleed on borders
            if (r > g + 30 && b > g + 26 && r > 85 && b > 80) {
              d[i] = Math.round((r + g) * 0.5);
              d[i + 2] = Math.round((b + g) * 0.5);
            }
            if (d[i + 3] > 20) {
              if (x < minX) minX = x;
              if (y < minY) minY = y;
              if (x > maxX) maxX = x;
              if (y > maxY) maxY = y;
            }
          }
        }
        // Only apply crop if magenta/pink backdrop was actually detected
        if (removed < sw * sh * 0.03) return;
        tctx.putImageData(id, 0, 0);
        if (maxX <= minX || maxY <= minY) { minX = 0; minY = 0; maxX = sw - 1; maxY = sh - 1; }
        const cw = maxX - minX + 1;
        const ch = maxY - minY + 1;
        const outW = 480, outH = 420;
        const scale = Math.min((outW * 0.92) / cw, (outH * 0.94) / ch);
        const dw = Math.round(cw * scale);
        const dh = Math.round(ch * scale);

        const out = document.createElement('canvas');
        out.width = outW;
        out.height = outH;
        const octx = out.getContext('2d');
        const grad = octx.createLinearGradient(0, 0, 0, outH);
        grad.addColorStop(0, '#e7f4fd');
        grad.addColorStop(0.68, '#cbe7fa');
        grad.addColorStop(1, '#b6dcf6');
        octx.fillStyle = grad;
        octx.fillRect(0, 0, outW, outH);
        octx.imageSmoothingEnabled = true;
        octx.imageSmoothingQuality = 'high';
        octx.drawImage(tmp, minX, minY, cw, ch, Math.round((outW - dw) / 2), Math.round(outH - dh - 4), dw, dh);

        const dataUrl = out.toDataURL('image/jpeg', 0.9);
        keyedCache.set(src, dataUrl);
        imgEl.src = dataUrl;
      } catch {}
    };
    probe.src = src;
  }

  // Reusable swipeable stacked deck (Characters & Bosses)
  function initSwipeDeck({ items, stageId, nameId, roleId, descId, countId, pillsId, prevId, nextId, sfxKind }) {
    const stage = document.getElementById(stageId);
    if (!stage) return;
    const dName = document.getElementById(nameId);
    const dRole = document.getElementById(roleId);
    const dDesc = document.getElementById(descId);
    const dCount = document.getElementById(countId);
    const dPills = document.getElementById(pillsId);
    const btnPrev = document.getElementById(prevId);
    const btnNext = document.getElementById(nextId);

    let idx = 0;
    const n = items.length;
    const cards = [];

    items.forEach((c, i) => {
      const el = document.createElement('div');
      el.className = 'swipe-card';
      el.innerHTML = `<img src="${c.img}" alt="${c.name}" draggable="false" /><div class="swipe-card-body"><div class="swipe-card-top"><strong>${c.name}</strong><span>${c.role}</span></div><p>${c.desc}</p></div>`;
      const imgEl = el.querySelector('img');
      if (imgEl) keySpriteToSkyBlue(c.img, imgEl);
      stage.appendChild(el);
      cards.push(el);

      if (dPills) {
        const pill = document.createElement('button');
        pill.type = 'button';
        pill.className = 'deck-pill';
        pill.textContent = c.name;
        pill.addEventListener('click', () => {
          if (i !== idx) {
            const d = i > idx ? 1 : -1;
            idx = i;
            layout();
            playSwipeSfx(sfxKind, d);
          }
        });
        dPills.appendChild(pill);
      }
    });

    let dragX = 0;
    let dragging = false;
    let startX = 0;
    let startTime = 0;

    function layout(skipIdx = -1, exitDir = 0) {
      const cur = items[idx];
      if (dName) dName.textContent = cur.name;
      if (dRole) dRole.textContent = cur.role;
      if (dDesc) dDesc.textContent = cur.desc;
      if (dCount) dCount.textContent = `${idx + 1} / ${n}`;
      if (dPills) {
        dPills.querySelectorAll('.deck-pill').forEach((p, i) => p.classList.toggle('active', i === idx));
      }

      cards.forEach((el, i) => {
        el.classList.remove('dragging');
        const offset = (i - idx + n) % n;
        if (i === skipIdx && exitDir !== 0) {
          el.style.zIndex = 20;
          el.style.opacity = '0';
          el.style.transform = `translate3d(${exitDir * 440}px, 24px, 0) rotate(${exitDir * 18}deg) scale(0.96)`;
          el.style.pointerEvents = 'none';
          return;
        }
        if (offset === 0) {
          el.style.zIndex = 10;
          el.style.opacity = '1';
          el.style.transform = 'translate3d(0px, 0px, 0) rotate(0deg) scale(1)';
          el.style.pointerEvents = 'auto';
        } else if (offset === 1) {
          el.style.zIndex = 9;
          el.style.opacity = '0.92';
          el.style.transform = 'translate3d(16px, 12px, 0) rotate(3deg) scale(0.95)';
          el.style.pointerEvents = 'none';
        } else if (offset === 2) {
          el.style.zIndex = 8;
          el.style.opacity = '0.7';
          el.style.transform = 'translate3d(30px, 24px, 0) rotate(6deg) scale(0.9)';
          el.style.pointerEvents = 'none';
        } else if (offset === n - 1) {
          el.style.zIndex = 7;
          el.style.opacity = '0';
          el.style.transform = 'translate3d(-32px, 14px, 0) rotate(-6deg) scale(0.92)';
          el.style.pointerEvents = 'none';
        } else {
          el.style.zIndex = 1;
          el.style.opacity = '0';
          el.style.transform = 'translate3d(0px, 30px, 0) scale(0.86)';
          el.style.pointerEvents = 'none';
        }
      });
    }

    function step(dir) {
      const prev = idx;
      idx = (idx + dir + n) % n;
      layout(prev, dir > 0 ? -1 : 1);
      playSwipeSfx(sfxKind, dir);
    }

    if (btnNext) btnNext.addEventListener('click', () => step(1));
    if (btnPrev) btnPrev.addEventListener('click', () => step(-1));

    stage.addEventListener('pointerdown', (e) => {
      if (e.button && e.button !== 0) return;
      dragging = true;
      startX = e.clientX;
      dragX = 0;
      startTime = performance.now();
      cards[idx].classList.add('dragging');
      stage.setPointerCapture?.(e.pointerId);
    });
    stage.addEventListener('pointermove', (e) => {
      if (!dragging) return;
      dragX = e.clientX - startX;
      const rot = Math.max(-18, Math.min(18, dragX * 0.06));
      cards[idx].style.transform = `translate3d(${dragX}px, ${Math.abs(dragX) * 0.08}px, 0) rotate(${rot}deg) scale(1.01)`;
    });
    function endDrag() {
      if (!dragging) return;
      dragging = false;
      const velocity = Math.abs(dragX) / Math.max(1, performance.now() - startTime);
      if (Math.abs(dragX) > 65 || velocity > 0.42) {
        const dir = dragX < 0 ? 1 : -1;
        const prev = idx;
        idx = (idx + dir + n) % n;
        layout(prev, dragX < 0 ? -1 : 1);
        playSwipeSfx(sfxKind, dir);
      } else {
        layout();
      }
      dragX = 0;
    }
    stage.addEventListener('pointerup', endDrag);
    stage.addEventListener('pointercancel', endDrag);
    stage.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight') step(1);
      if (e.key === 'ArrowLeft') step(-1);
    });

    layout();
  }

  initSwipeDeck({
    items: CHARACTERS, stageId: 'deckStage', nameId: 'deckName', roleId: 'deckRole',
    descId: 'deckDesc', countId: 'deckCount', pillsId: 'deckPills', prevId: 'deckPrev', nextId: 'deckNext', sfxKind: 'hero',
  });
  initSwipeDeck({
    items: BOSSES, stageId: 'bossStage', nameId: 'bossName', roleId: 'bossRole',
    descId: 'bossDesc', countId: 'bossCount', pillsId: 'bossPills', prevId: 'bossPrev', nextId: 'bossNext', sfxKind: 'boss',
  });

  // Swipeable Wide Arena Deck
  const arenaStage = document.getElementById('arenaStage');
  if (arenaStage) {
    const tabsEl = document.getElementById('arenaTabs');
    const aCount = document.getElementById('arenaCount');
    const aPrev = document.getElementById('arenaPrev');
    const aNext = document.getElementById('arenaNext');
    let aIdx = 0;
    const an = ARENAS.length;
    const aCards = [];

    ARENAS.forEach((a, i) => {
      const card = document.createElement('div');
      card.className = 'arena-card';
      card.innerHTML = `<img src="${a.img}" alt="${a.name}" draggable="false" /><div class="arena-card-cap"><div><h3>${a.name}</h3><p>${a.desc}</p></div><span class="tag">${a.tag}</span></div>`;
      arenaStage.appendChild(card);
      aCards.push(card);

      if (tabsEl) {
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'arena-tab';
        btn.textContent = a.name;
        btn.addEventListener('click', () => {
          if (i !== aIdx) {
            const d = i > aIdx ? 1 : -1;
            aIdx = i;
            renderArenas();
            playSwipeSfx('arena', d);
          }
        });
        tabsEl.appendChild(btn);
      }
    });

    let dragX = 0, dragging = false, startX = 0, startTime = 0;

    function renderArenas(skipIdx = -1, exitDir = 0) {
      if (aCount) aCount.textContent = `${aIdx + 1} / ${an}`;
      if (tabsEl) {
        tabsEl.querySelectorAll('.arena-tab').forEach((b, i) => b.classList.toggle('active', i === aIdx));
      }
      aCards.forEach((el, i) => {
        el.classList.remove('dragging');
        const off = (i - aIdx + an) % an;
        if (i === skipIdx && exitDir !== 0) {
          el.style.zIndex = 20;
          el.style.opacity = '0';
          el.style.transform = `translate3d(${exitDir * 480}px, 0, 0) rotate(${exitDir * 6}deg) scale(0.96)`;
          el.style.pointerEvents = 'none';
          return;
        }
        if (off === 0) {
          el.style.zIndex = 10;
          el.style.opacity = '1';
          el.style.transform = 'translate3d(0, 0, 0) scale(1)';
          el.style.pointerEvents = 'auto';
        } else if (off === 1) {
          el.style.zIndex = 8;
          el.style.opacity = '0.35';
          el.style.transform = 'translate3d(40px, 8px, 0) scale(0.96)';
          el.style.pointerEvents = 'none';
        } else {
          el.style.zIndex = 1;
          el.style.opacity = '0';
          el.style.transform = 'translate3d(-40px, 8px, 0) scale(0.94)';
          el.style.pointerEvents = 'none';
        }
      });
    }

    function stepArena(dir) {
      const prev = aIdx;
      aIdx = (aIdx + dir + an) % an;
      renderArenas(prev, dir > 0 ? -1 : 1);
      playSwipeSfx('arena', dir);
    }

    if (aPrev) aPrev.addEventListener('click', () => stepArena(-1));
    if (aNext) aNext.addEventListener('click', () => stepArena(1));

    arenaStage.addEventListener('pointerdown', (e) => {
      if (e.button && e.button !== 0) return;
      dragging = true;
      startX = e.clientX;
      dragX = 0;
      startTime = performance.now();
      aCards[aIdx].classList.add('dragging');
      arenaStage.setPointerCapture?.(e.pointerId);
    });
    arenaStage.addEventListener('pointermove', (e) => {
      if (!dragging) return;
      dragX = e.clientX - startX;
      const rot = Math.max(-8, Math.min(8, dragX * 0.02));
      aCards[aIdx].style.transform = `translate3d(${dragX}px, 0, 0) rotate(${rot}deg) scale(1.005)`;
    });
    function endArena() {
      if (!dragging) return;
      dragging = false;
      const vel = Math.abs(dragX) / Math.max(1, performance.now() - startTime);
      if (Math.abs(dragX) > 65 || vel > 0.42) {
        const dir = dragX < 0 ? 1 : -1;
        const prev = aIdx;
        aIdx = (aIdx + dir + an) % an;
        renderArenas(prev, dragX < 0 ? -1 : 1);
        playSwipeSfx('arena', dir);
      } else {
        renderArenas();
      }
      dragX = 0;
    }
    arenaStage.addEventListener('pointerup', endArena);
    arenaStage.addEventListener('pointercancel', endArena);
    arenaStage.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight') stepArena(1);
      if (e.key === 'ArrowLeft') stepArena(-1);
    });

    renderArenas();
  }

  const yr = document.getElementById('year');
  if (yr) yr.textContent = String(new Date().getFullYear());
})();
