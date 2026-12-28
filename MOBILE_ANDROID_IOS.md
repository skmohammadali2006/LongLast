# Running & Packaging FATEFORGE for Android and iOS

## Option 1: Instant Offline App (PWA — Zero Store Required)
Serve `/scratch/fateforge/` over HTTPS (e.g., GitHub Pages, Netlify, or Cloudflare Pages):
- **Android (Chrome):** Open URL → Menu (`⋮`) → **Add to Home screen / Install app**.
- **iOS (Safari):** Open URL → **Share** → **Add to Home Screen**.
- Full-screen standalone mode, offline Service Worker caching (`sw.js`), safe-area insets, and touch-optimized controls work out of the box.

## Option 2: Native `.apk` / `.aab` (Android) & `.ipa` (iOS) via Capacitor
On a desktop/Mac with Node + `pnpm` (plus Android Studio for Android, Xcode for iOS):
```bash
pnpm add @capacitor/core @capacitor/cli @capacitor/android @capacitor/ios
npx cap add android
npx cap add ios
npx cap sync
npx cap open android   # build signed APK / AAB in Android Studio
npx cap open ios       # build signed IPA in Xcode
```
Uses the included `capacitor.config.json`, `manifest.json`, and `icons/icon-192.png` / `icon-512.png`.

## Option 3: Native LÖVE2D (`fateforge.love`)
- **Android:** Open `fateforge.love` in **LÖVE for Android** (Play Store / F-Droid), or fuse it into an APK via `love-android`.
- **iOS:** Open `fateforge.love` in **LÖVE for iOS** (App Store), or build via the official `love-apple-dependencies` Xcode template.
