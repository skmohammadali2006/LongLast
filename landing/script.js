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

  // Interactive Character Swipe Deck
  const stage = document.getElementById('deckStage');
  if (stage) {
    const dName = document.getElementById('deckName');
    const dRole = document.getElementById('deckRole');
    const dDesc = document.getElementById('deckDesc');
    const dCount = document.getElementById('deckCount');
    const dPills = document.getElementById('deckPills');
    const btnPrev = document.getElementById('deckPrev');
    const btnNext = document.getElementById('deckNext');

    let idx = 0;
    const n = CHARACTERS.length;
    const cards = [];

    CHARACTERS.forEach((c, i) => {
      const el = document.createElement('div');
      el.className = 'swipe-card';
      el.innerHTML = `<img src="${c.img}" alt="${c.name}" draggable="false" /><div class="swipe-card-body"><div class="swipe-card-top"><strong>${c.name}</strong><span>${c.role}</span></div><p>${c.desc}</p></div>`;
      stage.appendChild(el);
      cards.push(el);

      if (dPills) {
        const pill = document.createElement('button');
        pill.type = 'button';
        pill.className = 'deck-pill';
        pill.textContent = c.name;
        pill.addEventListener('click', () => { idx = i; layout(); });
        dPills.appendChild(pill);
      }
    });

    let dragX = 0;
    let dragging = false;
    let startX = 0;
    let startTime = 0;

    function layout(skipIdx = -1, exitDir = 0) {
      const cur = CHARACTERS[idx];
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
          el.style.opacity = '0.72';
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
      const elapsed = Math.max(1, performance.now() - startTime);
      const velocity = Math.abs(dragX) / elapsed;
      if (Math.abs(dragX) > 70 || velocity > 0.45) {
        const dir = dragX < 0 ? 1 : -1;
        const prev = idx;
        idx = (idx + dir + n) % n;
        layout(prev, dragX < 0 ? -1 : 1);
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

  // Interactive Arenas
  const tabsEl = document.getElementById('arenaTabs');
  const imgEl = document.getElementById('arenaImg');
  const tagEl = document.getElementById('arenaTag');
  const titleEl = document.getElementById('arenaTitle');
  const descEl = document.getElementById('arenaDesc');

  function selectArena(index) {
    const a = ARENAS[index];
    if (!a || !imgEl) return;
    tabsEl.querySelectorAll('.arena-tab').forEach((btn, i) => {
      const active = i === index;
      btn.classList.toggle('active', active);
      btn.setAttribute('aria-selected', String(active));
    });
    imgEl.style.opacity = '0.4';
    window.setTimeout(() => {
      imgEl.src = a.img;
      imgEl.alt = a.name;
      tagEl.textContent = a.tag;
      titleEl.textContent = a.name;
      descEl.textContent = a.desc;
      imgEl.style.opacity = '1';
    }, 100);
  }

  if (tabsEl) {
    ARENAS.forEach((a, i) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `arena-tab${i === 0 ? ' active' : ''}`;
      btn.setAttribute('role', 'tab');
      btn.setAttribute('aria-selected', String(i === 0));
      btn.textContent = a.name;
      btn.addEventListener('click', () => selectArena(i));
      tabsEl.appendChild(btn);
    });
  }

  const yr = document.getElementById('year');
  if (yr) yr.textContent = String(new Date().getFullYear());
})();
