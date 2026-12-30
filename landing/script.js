(() => {
  const ARENAS = [
    {
      id: 'sunlit_glade',
      name: 'Sunlit Glade',
      tag: 'ARENA 1 · MEADOW',
      img: 'assets/bg_meadow.jpg',
      desc: 'Open sunlit roads hiding goblin ambushes, ancient shrines, and merchant supply caches.',
      meta: '10 Map Nodes · Campaign Start · Balanced Rewards',
    },
    {
      id: 'deep_cavern',
      name: 'Deep Cavern',
      tag: 'ARENA 2 · VOID',
      img: 'assets/bg_cavern.jpg',
      desc: 'Echoing underground vaults stalked by void assassins and guarded by the Mirror Queen.',
      meta: '10 Map Nodes · Boss: Mirror Queen · Rare Relics',
    },
    {
      id: 'redrock_canyon',
      name: 'Redrock Canyon',
      tag: 'ARENA 3 · VOLCANIC',
      img: 'assets/bg_canyon.jpg',
      desc: 'Sun-scorched sandstone ridges culminating at the crater of the Ash Colossus.',
      meta: '10 Map Nodes · Boss: Ash Colossus · High Loot',
    },
    {
      id: 'frostveil_citadel',
      name: 'Frostveil Citadel',
      tag: 'ARENA 4 · FROZEN',
      img: 'assets/bg_winter.jpg',
      desc: 'Snow-choked watchtowers and glacial vaults leading to the high citadel summit.',
      meta: '10 Map Nodes · High Armor Foes · Winter Shrines',
    },
    {
      id: 'sky_citadel',
      name: 'Sky Citadel',
      tag: 'ARENA 5 · AERIAL',
      img: 'assets/bg_sky.jpg',
      desc: 'Golden cloud bridges suspended above the horizon where aerial champions clash.',
      meta: '10 Map Nodes · Escalating Speed · Bonus Embers',
    },
    {
      id: 'sunken_sanctum',
      name: 'Sunken Sanctum',
      tag: 'ARENA 6 · AQUATIC',
      img: 'assets/bg_sunken.jpg',
      desc: 'Flooded temple halls filled with ancient mechanisms and forgotten treasures.',
      meta: '10 Map Nodes · Relic Vaults · Tactical Positioning',
    },
    {
      id: 'obsidian_caldera',
      name: 'Obsidian Caldera',
      tag: 'ARENA 7 · MAGMA',
      img: 'assets/bg_obsidian.jpg',
      desc: 'Volcanic black-glass bridges where elite squads test maxed synergies and swords.',
      meta: '10 Map Nodes · Elite Gauntlet · Forged Steel',
    },
    {
      id: 'starlight_nexus',
      name: 'Starlight Nexus',
      tag: 'ARENA 8 · COSMIC',
      img: 'assets/bg_starlight.jpg',
      desc: 'The astral apex of LongLast — endless scaling challenges for true masters.',
      meta: '10 Map Nodes · Endgame Threat · Infinite Mode Ready',
    },
  ];

  // Mobile nav toggle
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

  // Interactive 8-arena showcase
  const tabsEl = document.getElementById('arenaTabs');
  const imgEl = document.getElementById('arenaImg');
  const tagEl = document.getElementById('arenaTag');
  const titleEl = document.getElementById('arenaTitle');
  const descEl = document.getElementById('arenaDesc');
  const metaEl = document.getElementById('arenaMeta');

  function selectArena(index) {
    const a = ARENAS[index];
    if (!a || !imgEl) return;
    tabsEl.querySelectorAll('.arena-tab').forEach((btn, i) => {
      const active = i === index;
      btn.classList.toggle('active', active);
      btn.setAttribute('aria-selected', String(active));
    });
    imgEl.style.opacity = '0.35';
    window.setTimeout(() => {
      imgEl.src = a.img;
      imgEl.alt = `${a.name} arena`;
      tagEl.textContent = a.tag;
      titleEl.textContent = a.name;
      descEl.textContent = a.desc;
      metaEl.textContent = a.meta;
      imgEl.style.opacity = '1';
    }, 120);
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

  // Scroll reveal
  const reveals = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((e) => {
          if (e.isIntersecting) {
            e.target.classList.add('in');
            io.unobserve(e.target);
          }
        });
      },
      { threshold: 0.12 }
    );
    reveals.forEach((el) => io.observe(el));
  } else {
    reveals.forEach((el) => el.classList.add('in'));
  }

  // Subtle floating embers on hero
  const canvas = document.getElementById('emberCanvas');
  if (canvas && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    const ctx = canvas.getContext('2d');
    let w = 0, h = 0;
    const sparks = [];
    const resize = () => {
      w = canvas.width = canvas.offsetWidth || window.innerWidth;
      h = canvas.height = canvas.offsetHeight || window.innerHeight;
    };
    resize();
    window.addEventListener('resize', resize);
    for (let i = 0; i < 34; i++) {
      sparks.push({
        x: Math.random() * w,
        y: Math.random() * h,
        r: 1 + Math.random() * 2.2,
        vx: (Math.random() - 0.5) * 14,
        vy: -16 - Math.random() * 28,
        a: 0.25 + Math.random() * 0.55,
      });
    }
    let last = performance.now();
    const tick = (now) => {
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      ctx.clearRect(0, 0, w, h);
      for (const s of sparks) {
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        if (s.y < -10) { s.y = h + 10; s.x = Math.random() * w; }
        if (s.x < -10) s.x = w + 10;
        if (s.x > w + 10) s.x = -10;
        ctx.beginPath();
        ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
        ctx.fillStyle = `rgba(255, 198, 92, ${s.a})`;
        ctx.fill();
      }
      requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  }

  const yr = document.getElementById('year');
  if (yr) yr.textContent = String(new Date().getFullYear());
})();
