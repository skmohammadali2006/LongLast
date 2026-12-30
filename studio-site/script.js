(() => {
  const $ = (id) => document.getElementById(id);

  // Mobile navigation
  const navToggle = $("navToggle");
  const nav = $("mainNav");
  if (navToggle && nav) {
    navToggle.addEventListener("click", () => {
      const open = nav.classList.toggle("open");
      navToggle.setAttribute("aria-expanded", String(open));
      navToggle.setAttribute("aria-label", open ? "Close navigation" : "Open navigation");
    });
    nav.querySelectorAll("a").forEach((link) => {
      link.addEventListener("click", () => {
        nav.classList.remove("open");
        navToggle.setAttribute("aria-expanded", "false");
      });
    });
    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape") {
        nav.classList.remove("open");
        navToggle.setAttribute("aria-expanded", "false");
      }
    });
  }

  const year = $("year");
  if (year) year.textContent = String(new Date().getFullYear());

  // Original LongLast character roster from the former game landing page.
  const characters = [
    { name:"Vanguard", role:"Frontline", img:"/assets/vanguard.jpg", desc:"Balanced sword duelist built to hold the centre row and scale with forged blades." },
    { name:"Ironclad", role:"Tank", img:"/assets/ironclad.jpg", desc:"Heavy shield guardian who absorbs frontline pressure while ranged allies fire." },
    { name:"Skirmisher", role:"Ranger", img:"/assets/skirmisher.jpg", desc:"Fast bow fighter specialising in steady backline damage and critical hits." },
    { name:"Arcanist", role:"Fire Mage", img:"/assets/arcanist.jpg", desc:"Casts sweeping fire blasts across clustered waves and elite ambushes." },
    { name:"Sunweaver", role:"Healer", img:"/assets/sunweaver.jpg", desc:"Keeps frontline fighters standing longer with radiant healing and wards." },
    { name:"Sky Knight", role:"Elite", img:"/assets/knight.jpg", desc:"High-impact champion that hits hard through late-run armour." },
    { name:"Alchemist", role:"Support", img:"/assets/alchemist.jpg", desc:"Blends volatile flasks for burn damage, debuffs and utility across lanes." },
    { name:"Sentinel", role:"Warden", img:"/assets/sentinel.jpg", desc:"Armoured disruptor trained to counter casters and anchor boss waves." },
    { name:"Bombardier", role:"Siege", img:"/assets/bombardier.jpg", desc:"Explosive specialist that clears stacked swarms with splash strikes." },
    { name:"Alpha Warg", role:"Pack", img:"/assets/warg.jpg", desc:"Fast melee hunter that punishes exposed ranged enemies and sustains through lifesteal." },
    { name:"Iron Warchief", role:"Mercenary", img:"/assets/orc.jpg", desc:"Heavy axe brute built for brawling frontline clashes and critical hits." }
  ];

  // The original roster art uses a magenta key background. Reuse the game's
  // original cutout treatment so the real character artwork stays intact.
  const keyed = new Map();
  function keySpriteToCard(src, imageElement) {
    if (keyed.has(src)) {
      imageElement.src = keyed.get(src);
      return;
    }
    const source = new Image();
    source.decoding = "async";
    source.onload = () => {
      try {
        const width = Math.min(600, source.naturalWidth || 600);
        const height = Math.min(600, source.naturalHeight || 600);
        const canvas = document.createElement("canvas");
        canvas.width = width;
        canvas.height = height;
        const context = canvas.getContext("2d", { willReadFrequently:true });
        context.drawImage(source, 0, 0, width, height);
        const pixels = context.getImageData(0, 0, width, height);
        const data = pixels.data;
        let removed = 0;
        let minX = width, minY = height, maxX = 0, maxY = 0;

        for (let y = 0; y < height; y++) {
          for (let x = 0; x < width; x++) {
            const offset = (y * width + x) * 4;
            const red = data[offset], green = data[offset + 1], blue = data[offset + 2];
            const magenta =
              (red > 155 && blue > 155 && green < 118 && Math.abs(red - blue) < 92) ||
              (red > 125 && blue > 125 && green < 85 && red - green > 65 && blue - green > 65) ||
              (red > 170 && blue > 140 && green < 130 && red - green > 50 && blue - green > 30);

            if (magenta) {
              data[offset + 3] = 0;
              removed++;
              continue;
            }

            if (red > green + 30 && blue > green + 26 && red > 85 && blue > 80) {
              data[offset] = Math.round((red + green) * 0.5);
              data[offset + 2] = Math.round((blue + green) * 0.5);
            }

            if (data[offset + 3] > 20) {
              minX = Math.min(minX, x);
              minY = Math.min(minY, y);
              maxX = Math.max(maxX, x);
              maxY = Math.max(maxY, y);
            }
          }
        }

        if (removed < width * height * 0.03) return;
        context.putImageData(pixels, 0, 0);

        if (maxX <= minX || maxY <= minY) {
          minX = 0; minY = 0; maxX = width - 1; maxY = height - 1;
        }

        const cropWidth = maxX - minX + 1;
        const cropHeight = maxY - minY + 1;
        const outputWidth = 480, outputHeight = 420;
        const scale = Math.min((outputWidth * 0.92) / cropWidth, (outputHeight * 0.94) / cropHeight);
        const drawWidth = Math.round(cropWidth * scale);
        const drawHeight = Math.round(cropHeight * scale);
        const output = document.createElement("canvas");
        output.width = outputWidth;
        output.height = outputHeight;
        const out = output.getContext("2d");
        const gradient = out.createLinearGradient(0, 0, 0, outputHeight);
        gradient.addColorStop(0, "#e8f4fc");
        gradient.addColorStop(0.68, "#cbe7f8");
        gradient.addColorStop(1, "#b8dcef");
        out.fillStyle = gradient;
        out.fillRect(0, 0, outputWidth, outputHeight);
        out.imageSmoothingEnabled = true;
        out.imageSmoothingQuality = "high";
        out.drawImage(canvas, minX, minY, cropWidth, cropHeight,
          Math.round((outputWidth - drawWidth) / 2),
          Math.round(outputHeight - drawHeight - 3), drawWidth, drawHeight);

        const result = output.toDataURL("image/jpeg", 0.91);
        keyed.set(src, result);
        imageElement.src = result;
      } catch (_) {
        // Keep the original source visible if browser canvas processing fails.
      }
    };
    source.onerror = () => {};
    source.src = src;
  }

  // Character cards and horizontal gallery
  const characterTrack = $("characterTrack");
  if (characterTrack) {
    characters.forEach((character) => {
      const card = document.createElement("article");
      card.className = "character-card";
      const art = document.createElement("div");
      art.className = "character-art";
      const img = document.createElement("img");
      img.src = character.img;
      img.alt = character.name + " character artwork";
      img.loading = "lazy";
      img.decoding = "async";
      img.draggable = false;
      art.appendChild(img);
      keySpriteToCard(character.img, img);

      const info = document.createElement("div");
      info.className = "character-info";
      const role = document.createElement("span");
      role.className = "character-role";
      role.textContent = character.role;
      const name = document.createElement("h3");
      name.textContent = character.name;
      const desc = document.createElement("p");
      desc.textContent = character.desc;
      info.append(role, name, desc);
      card.append(art, info);
      characterTrack.appendChild(card);
    });
  }

  function scrollGallery(track, direction, amount = 460) {
    if (!track) return;
    track.scrollBy({ left: direction * amount, behavior:"smooth" });
  }
  $("characterPrev")?.addEventListener("click", () => scrollGallery(characterTrack, -1));
  $("characterNext")?.addEventListener("click", () => scrollGallery(characterTrack, 1));

  // Eight arenas. All artwork is taken from the existing LongLast asset set.
  const arenas = [
    { name:"Sunlit Glade", desc:"Meadow roads with goblin ambushes, shrines and merchant supply caches.", img:"/assets/bg_meadow.jpg" },
    { name:"Deep Cavern", desc:"Underground vaults patrolled by void assassins and the Mirror Queen.", img:"/assets/bg_cavern.jpg" },
    { name:"Redrock Canyon", desc:"Sandstone ridges leading straight into the crater of the Ash Colossus.", img:"/assets/bg_canyon.jpg" },
    { name:"Frostveil Citadel", desc:"Snowed-in watchtowers and glacial vaults climbing toward the summit.", img:"/assets/bg_winter.jpg" },
    { name:"Sky Citadel", desc:"High stone bridges suspended above the clouds.", img:"/assets/bg_sky.jpg" },
    { name:"Sunken Sanctum", desc:"Flooded temple halls packed with relics and tight choke points.", img:"/assets/bg_sunken.jpg" },
    { name:"Obsidian Caldera", desc:"Volcanic black-glass crossings built for late-run squads.", img:"/assets/bg_obsidian.jpg" },
    { name:"Starlight Nexus", desc:"Endgame arena where Infinite Mode scaling hits hardest.", img:"/assets/bg_starlight.jpg" }
  ];
  const arenaImage = $("arenaImage");
  const arenaName = $("arenaName");
  const arenaDescription = $("arenaDescription");
  const arenaTag = $("arenaTag");
  const arenaTabs = $("arenaTabs");
  let activeArena = 0;

  function showArena(index) {
    activeArena = (index + arenas.length) % arenas.length;
    const arena = arenas[activeArena];
    if (arenaImage) {
      arenaImage.style.opacity = "0.2";
      const next = new Image();
      next.onload = () => {
        arenaImage.src = arena.img;
        arenaImage.alt = arena.name + " arena artwork";
        arenaImage.style.opacity = "1";
      };
      next.onerror = () => { arenaImage.style.opacity = "1"; };
      next.src = arena.img;
    }
    if (arenaName) arenaName.textContent = arena.name;
    if (arenaDescription) arenaDescription.textContent = arena.desc;
    if (arenaTag) arenaTag.textContent = "ARENA " + String(activeArena + 1).padStart(2, "0") + " / 08";
    arenaTabs?.querySelectorAll("button").forEach((button, i) => {
      button.classList.toggle("active", i === activeArena);
      button.setAttribute("aria-pressed", String(i === activeArena));
    });
  }

  if (arenaTabs) {
    arenas.forEach((arena, index) => {
      const button = document.createElement("button");
      button.type = "button";
      button.className = "arena-tab";
      button.textContent = arena.name;
      button.addEventListener("click", () => showArena(index));
      arenaTabs.appendChild(button);
    });
  }
  $("arenaPrev")?.addEventListener("click", () => showArena(activeArena - 1));
  $("arenaNext")?.addEventListener("click", () => showArena(activeArena + 1));
  showArena(0);

  // Boss portraits from the original LongLast roster art.
  const bosses = [
    { name:"Gatebreaker", role:"Siege Juggernaut", img:"/assets/gatebreaker.jpg", desc:"Crushing heavy bruiser that slams the frontline with high-damage shockwaves." },
    { name:"Mirror Queen", role:"Illusion Sovereign", img:"/assets/mirror_queen.jpg", desc:"Deceptive cavern ruler that pressures your backline with arcane volleys." },
    { name:"Time Warden", role:"Chrono Sentinel", img:"/assets/time_warden.jpg", desc:"Relentless guardian that manipulates combat pacing across prolonged waves." },
    { name:"Reel Eater", role:"Slot Devourer", img:"/assets/reel_eater.jpg", desc:"Endgame horror built to corrupt your board and test maxed squads." }
  ];

  const bossGrid = $("bossGrid");
  if (bossGrid) {
    bosses.forEach((boss) => {
      const card = document.createElement("article");
      card.className = "boss-card";
      const art = document.createElement("div");
      art.className = "boss-art";
      const img = document.createElement("img");
      img.src = boss.img;
      img.alt = boss.name + " boss artwork";
      img.loading = "lazy";
      img.decoding = "async";
      img.draggable = false;
      art.appendChild(img);
      keySpriteToCard(boss.img, img);

      const info = document.createElement("div");
      info.className = "boss-info";
      const role = document.createElement("span");
      role.textContent = boss.role;
      const name = document.createElement("h3");
      name.textContent = boss.name;
      const desc = document.createElement("p");
      desc.textContent = boss.desc;
      info.append(role, name, desc);
      card.append(art, info);
      bossGrid.appendChild(card);
    });
  }
})();