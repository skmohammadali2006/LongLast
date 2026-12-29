# LongLast v1.0.0 — itch.io Publishing, Android Signing & Auto-Update Guide

Follow this checklist once before publishing **v1.0.0** so every future update (**v1.0.1**, **v1.1.0**, …) installs cleanly on top of player devices **without wiping save data**.

---

## 1. Android Build & Permanent Release Signing

Never change these values after publishing v1.0.0:

| Setting | Value | Where it lives |
| --- | --- | --- |
| Package Name (`bundle-id`) | `com.longlast.love2d` | `.github/workflows/build-love2d-android.yml` |
| LÖVE Save Identity | `fateforge_love2d` | `love2d/conf.lua` |
| Initial `versionCode` | `1` (increment to `2`, `3`, … on each release!) | `.github/workflows/build-love2d-android.yml` |
| Initial `versionName` / `CURRENT_VERSION` | `1.0.0` | `build-love2d-android.yml`, `love2d/src/core/updater.lua`, `js/core/updater.js` |
| Output Format | `.apk` (NOT `.aab`) | GitHub Actions artifact `longlast-love2d-android-apk` |

### Generate & Back Up Your Permanent Release Keystore

Run this **once** on a trusted computer and back up `longlast-release.jks` + passwords in **multiple safe places** (cloud drive + offline USB/password manager):

```bash
keytool -genkeypair -v \
  -keystore longlast-release.jks \
  -alias longlast \
  -keyalg RSA -keysize 2048 -validity 10000
```

Encode the keystore to a single-line Base64 string:

```bash
openssl base64 -A -in longlast-release.jks -out longlast-release.b64.txt
```

### Add Signing Secrets to GitHub Actions

In your GitHub repo → **Settings → Secrets and variables → Actions → New repository secret**:

- `ANDROID_KEYSTORE_BASE64` — contents of `longlast-release.b64.txt`
- `ANDROID_KEYSTORE_ALIAS` — `longlast`
- `ANDROID_KEYSTORE_STOREPASSWORD` — your keystore store password
- `ANDROID_KEYSTORE_KEYPASSWORD` — your key password

Once these 4 secrets exist, `.github/workflows/build-love2d-android.yml` automatically signs every APK with your exact permanent release key!

> **Never commit `*.jks`, `*.keystore`, or `*.b64.txt` into Git.**

---

## 2. Configure the In-Game Auto-Update Checker

Both codebases already contain the non-blocking startup updater with a 4-second timeout and silent offline fallback:

- **LÖVE2D APK:** `love2d/src/core/updater.lua`
- **HTML5 Preview:** `js/core/updater.js`

Before cutting your v1.0.0 build, set these two lines in **both** files:

```lua
M.ITCH_TARGET   = "yourname/longlast"
M.ITCH_GAME_URL = "https://yourname.itch.io/longlast"
```

```js
export const ITCH_TARGET = 'yourname/longlast';
export const ITCH_GAME_URL = 'https://yourname.itch.io/longlast';
```

The checker queries itch.io's official unauthenticated Wharf API:

```text
https://api.itch.io/wharf/latest?target=yourname/longlast&channel_name=android
```

If `"latest"` is higher than `CURRENT_VERSION`, players get a non-blocking modal with **Update Now** (opens your itch.io page in their browser) and **Later** (continues playing immediately). If offline or unconfigured, it fails silently with zero lockout.

> **Note for LÖVE2D Android TLS:** Stock LÖVE2D 11.5 bundles `socket.http` but not LuaSec (`ssl.https`). The updater safely checks `pcall(require, "ssl.https")` inside a background `love.thread` so it never crashes or blocks offline players; if you later bundle `luasec` into your Android build, HTTPS checks activate automatically with zero code changes.

---

## 3. itch.io Page & `butler` Deployment

1. **Create your itch.io project as a Draft:** Set pricing, payment options, and payout/tax details if selling the game.
2. **Install `butler` and sign in:**
   - Download from https://itch.io/docs/butler/installing.html
   - Run `butler login`
3. **Push your signed v1.0.0 APK (do NOT use the web uploader):**
   ```bash
   butler push dist/longlast-love2d.apk yourname/longlast:android --userversion 1.0.0
   ```
   Or use the helper script:
   ```bash
   chmod +x scripts/deploy_itch.sh
   ./scripts/deploy_itch.sh dist/longlast-love2d.apk yourname/longlast 1.0.0
   ```
4. **Optional automatic CI deploy on Git tags (`v*`):**
   Add these two GitHub Actions secrets:
   - `BUTLER_API_KEY` — API key from https://itch.io/user/settings/api-keys
   - `ITCH_TARGET` — `yourname/longlast`
   Then pushing a tag like `git tag v1.0.0 && git push origin v1.0.0` builds, signs, and pushes the APK straight to itch.io with `--userversion 1.0.0`!
5. **Mark the upload as Android:** In your itch.io dashboard (**Edit game**), check the **Android** platform checkbox next to the `android` file, then **Publish**!

---

## 4. Releasing Future Updates (v1.0.1, v1.1.0, …)

1. Increment `version-code` in `.github/workflows/build-love2d-android.yml` (`1` → `2` → `3` …).
2. Update `version-string` + `CURRENT_VERSION` in `updater.lua` and `updater.js` (`1.0.0` → `1.0.1`).
3. Keep `bundle-id` (`com.longlast.love2d`), `t.identity` (`fateforge_love2d`), and your Release Keystore **unchanged**.
4. Build signed APK and push via `butler push ... yourname/longlast:android --userversion 1.0.1`.
