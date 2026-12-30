(() => {
  const ARENAS = [
    {
      name: 'Sunlit Glade',
      tag: 'Arena 1',
      img: 'assets/bg_meadow.jpg',
      desc: 'Meadow roads with goblin ambushes, shrines, and merchant supply caches.',
    },
    {
      name: 'Deep Cavern',
      tag: 'Arena 2',
      img: 'assets/bg_cavern.jpg',
      desc: 'Underground vaults patrolled by void assassins and the Mirror Queen.',
    },
    {
      name: 'Redrock Canyon',
      tag: 'Arena 3',
      img: 'assets/bg_canyon.jpg',
      desc: 'Sandstone ridges leading straight into the crater of the Ash Colossus.',
    },
    {
      name: 'Frostveil Citadel',
      tag: 'Arena 4',
      img: 'assets/bg_winter.jpg',
      desc: 'Snowed-in watchtowers and glacial vaults climbing toward the summit.',
    },
    {
      name: 'Sky Citadel',
      tag: 'Arena 5',
      img: 'assets/bg_sky.jpg',
      desc: 'High stone bridges suspended above the clouds.',
    },
    {
      name: 'Sunken Sanctum',
      tag: 'Arena 6',
      img: 'assets/bg_sunken.jpg',
      desc: 'Flooded temple halls packed with relics and tight choke points.',
    },
    {
      name: 'Obsidian Caldera',
      tag: 'Arena 7',
      img: 'assets/bg_obsidian.jpg',
      desc: 'Volcanic black-glass crossings built for late-run squads.',
    },
    {
      name: 'Starlight Nexus',
      tag: 'Arena 8',
      img: 'assets/bg_starlight.jpg',
      desc: 'Endgame arena where Infinite Mode scaling hits hardest.',
    },
  ];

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
