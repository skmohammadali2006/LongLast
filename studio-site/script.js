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
    { name:"Vanguard", role:"Frontline", img:"/assets/vanguard.jpg", desc:"Balanced melee fighter who holds the front row and scales with forged equipment." },
    { name:"Ironclad", role:"Tank", img:"/assets/ironclad.jpg", desc:"Shield bearer with high health and armour, built to absorb incoming damage." },
    { name:"Skirmisher", role:"Ranged", img:"/assets/skirmisher.jpg", desc:"Fast archer who deals steady damage from the back row." },
    { name:"Arcanist", role:"Mage", img:"/assets/arcanist.jpg", desc:"Spellcaster who damages several enemies with area magic." },
    { name:"Warg Rider", role:"Beast", img:"/assets/warg.jpg", desc:"Fast melee unit that closes distance and restores health when it strikes." },
    { name:"Ember Wisp", role:"Support", img:"/assets/sunweaver.jpg", desc:"Support spirit that heals the weakest ally and adds a protective shield." },
    { name:"Runeguard", role:"Guardian", img:"/assets/sentinel.jpg", desc:"Armoured defender who disrupts nearby enemies with a rune strike." },
    { name:"Plaguewright", role:"Alchemist", img:"/assets/alchemist.jpg", desc:"Uses poison effects to weaken groups of enemies over time." },
    { name:"Storm Knight", role:"Warrior", img:"/assets/knight.jpg", desc:"Heavy fighter with a powerful charge and high critical damage." },
    { name:"Bombardier", role:"Siege", img:"/assets/bombardier.jpg", desc:"Ranged attacker who damages several enemies with explosive shells." }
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

  // Swipeable arena cards, matching the character carousel interaction.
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
  const arenaTrack = $("arenaTrack");
  if (arenaTrack) {
    arenas.forEach((arena, index) => {
      const card = document.createElement("article");
      card.className = "arena-card";
      const img = document.createElement("img");
      img.src = arena.img;
      img.alt = arena.name + " arena artwork";
      img.loading = "lazy";
      const shade = document.createElement("div");
      shade.className = "arena-card-shade";
      const info = document.createElement("div");
      info.className = "arena-card-info";
      const tag = document.createElement("span");
      tag.textContent = "ARENA " + String(index + 1).padStart(2, "0") + " / 08";
      const title = document.createElement("h3");
      title.textContent = arena.name;
      const desc = document.createElement("p");
      desc.textContent = arena.desc;
      info.append(tag, title, desc);
      card.append(img, shade, info);
      arenaTrack.appendChild(card);
    });
  }
  $("arenaPrev")?.addEventListener("click", () => scrollGallery(arenaTrack, -1, 520));
  $("arenaNext")?.addEventListener("click", () => scrollGallery(arenaTrack, 1, 520));

  // Swipeable boss cards, using the original LongLast boss portraits.
  const bosses = [
    { name:"Gatebreaker", role:"Siege Juggernaut", img:"/assets/gatebreaker.jpg", desc:"Crushing heavy bruiser that slams the frontline with high-damage shockwaves." },
    { name:"Mirror Queen", role:"Illusion Sovereign", img:"/assets/mirror_queen.jpg", desc:"Deceptive cavern ruler that pressures your backline with arcane volleys." },
    { name:"Time Warden", role:"Chrono Sentinel", img:"/assets/time_warden.jpg", desc:"Relentless guardian that manipulates combat pacing across prolonged waves." },
    { name:"Reel Eater", role:"Slot Devourer", img:"/assets/reel_eater.jpg", desc:"Endgame horror built to corrupt your board and test maxed squads." }
  ];
  const bossTrack = $("bossTrack");
  if (bossTrack) {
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
      bossTrack.appendChild(card);
    });
  }
  $("bossPrev")?.addEventListener("click", () => scrollGallery(bossTrack, -1, 460));
  $("bossNext")?.addEventListener("click", () => scrollGallery(bossTrack, 1, 460));

  async function loadLiveSiteConfig() {
    try {
      const response = await fetch(
        "https://fwrjbabtgdatlfgxewby.supabase.co/functions/v1/habar-public-config",
        { method: "GET", headers: { Accept: "application/json" }, cache: "no-store" }
      );
      if (!response.ok) return;
      const payload = await response.json();
      const config = payload && payload.config;
      if (!config) return;

      const androidUrl = safeDownloadUrl(config.android_download_url);
      const windowsUrl = safeDownloadUrl(config.windows_download_url);

      if (androidUrl) {
        document.querySelectorAll('a[href*="build-love2d-android.yml"]').forEach((link) => {
          link.href = androidUrl;
        });
      }
      if (windowsUrl) {
        document.querySelectorAll('a[href*="build-love2d-windows.yml"]').forEach((link) => {
          link.href = windowsUrl;
        });
      }

      if (config.android_version) {
        document.querySelectorAll('[data-build-version="android"]').forEach((node) => {
          node.textContent = "v" + config.android_version;
        });
      }
      if (config.windows_version) {
        document.querySelectorAll('[data-build-version="windows"]').forEach((node) => {
          node.textContent = "v" + config.windows_version;
        });
      }

      const title = String(config.website_notice_title || "").trim();
      const message = String(config.website_notice_message || "").trim();
      if (config.website_notice_active === true && (title || message)) {
        const header = document.querySelector(".site-header");
        if (header) {
          const notice = document.createElement("aside");
          const level = ["info", "warning", "maintenance"].includes(config.website_notice_level)
            ? config.website_notice_level
            : "info";
          notice.className = "site-notice site-notice--" + level;
          notice.setAttribute("role", level === "info" ? "status" : "alert");
          const content = document.createElement("div");
          content.className = "site-notice__content";
          if (title) {
            const heading = document.createElement("strong");
            heading.textContent = title;
            content.appendChild(heading);
          }
          if (message) {
            const description = document.createElement("p");
            description.textContent = message;
            content.appendChild(description);
          }
          notice.appendChild(content);
          header.insertAdjacentElement("afterend", notice);
        }
      }
    } catch {
      // Static release links and website content remain available if config fetch fails.
    }
  }

  function safeDownloadUrl(value) {
    if (typeof value !== "string" || !value.trim()) return "";
    try {
      const url = new URL(value.trim());
      if (url.protocol !== "https:" || url.username || url.password) return "";
      return url.toString();
    } catch {
      return "";
    }
  }

  void loadLiveSiteConfig();

})();