const CACHE = 'longlast-v45';
const ASSETS = [
  './index.html',
  './css/styles.css',
  './manifest.json',
  './icons/app_icon.jpg',
  './assets/fonts/Cinzel-Black.ttf',
  './assets/fonts/Cinzel-Bold.ttf',
  './assets/fonts/PirataOne-Regular.ttf',
  './assets/fonts/ReggaeOne-Regular.ttf',
  './js/ui/cover_fx.js',
  './js/core/custom_heroes.js',
  './js/data/arena_maps.js',
  './assets/cover_art.jpg',
  './assets/vanguard.jpg',
  './assets/ironclad.jpg',
  './assets/skirmisher.jpg',
  './assets/arcanist.jpg',
  './assets/sunweaver.jpg',
  './assets/warg.jpg',
  './assets/orc.jpg',
  './assets/alchemist.jpg',
  './assets/sentinel.jpg',
  './assets/knight.jpg',
  './assets/bombardier.jpg',
  './assets/gatebreaker.jpg',
  './assets/reel_eater.jpg',
  './assets/mirror_queen.jpg',
  './assets/time_warden.jpg',
  './assets/wild.jpg',
  './assets/coin.jpg',
  './assets/bg_meadow.jpg',
  './assets/bg_cavern.jpg',
  './assets/bg_canyon.jpg',
  './assets/bg_winter.jpg',
  './js/data/legal.js',
  './js/data/emotes.js',
  './js/ui/app.js',
  './js/ui/battle_renderer.js',
  './js/ui/slot_renderer.js',
  './js/ui/sprites.js',
  './js/ui/art_views.js',
  './js/data/content.js',
  './js/core/combat.js',
  './js/core/slot_engine.js',
  './js/core/payline.js',
  './js/core/units.js',
  './js/core/economy.js',
  './js/core/rewards.js',
  './js/core/shop.js',
  './js/core/map.js',
  './js/core/rng.js',
  './js/core/registry.js',
  './js/core/save.js',
  './js/core/audio.js',
  './js/core/accounts.js',
  './js/core/achievements.js',
];

self.addEventListener('install', (e) => {
  e.waitUntil(
    caches.open(CACHE)
      .then((c) => Promise.allSettled(ASSETS.map((u) => c.add(u))))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k)))).then(() => self.clients.claim()));
});

self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  const isCode = /\.(html|css|js|json)$/i.test(url.pathname) || url.pathname.endsWith('/');
  if (isCode) {
    e.respondWith(
      fetch(e.request)
        .then((res) => {
          if (res && res.ok) {
            const copy = res.clone();
            caches.open(CACHE).then((c) => c.put(e.request, copy)).catch(() => {});
          }
          return res;
        })
        .catch(() => caches.match(e.request))
    );
    return;
  }
  e.respondWith(caches.match(e.request).then((hit) => hit || fetch(e.request)));
});
