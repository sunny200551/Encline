# Encline

Ephemeral, end-to-end encrypted peer-to-peer messaging with verifiable safety numbers.

- **Frontend (`frontend/`)**: Flutter (Web + Android)
- **Relay (`backend/`)**: Node.js + Express + Socket.IO signaling & encrypted fallback relay
- **Cryptography**: X25519 key agreement, Ed25519 identity signatures, ChaCha20-Poly1305 AEAD, SHA-256 KDF & safety numbers

> Encline does not use a blockchain or distributed ledger. Visual hash blocks and chain-link motifs represent cryptographic key pairing only.

---

## Security & Configuration Model

- **No hardcoded relay URLs or user-editable server fields**: Both `SIGNALING_URL` and `UPDATE_MANIFEST_URL` are compiled in at build time via `--dart-define-from-file=env/app.env.json`.
- **Isolated Update Endpoint**: `UPDATE_MANIFEST_URL` must use `https://` in release builds and must never point to the signaling relay host.
- **HTTPS / WSS enforced in release builds**: Plaintext `http://` fallback is permitted in debug builds only.
- **Same-origin Web Proxy**: On Vercel, the web client connects to `/realtime` over HTTP long-polling (`vercel.json` rewrites `/realtime` to `/socket.io/` on the backend host) while enforcing strict CSP (`frame-ancestors 'none'`, bundled local CanvasKit & Geist fonts), `X-Content-Type-Options: nosniff`, and `Referrer-Policy: no-referrer`.
- **Minimal Invite Links**: Invite links and QR codes contain only the room ID (`?room=<ID>`). Compare **Safety Numbers** out-of-band in chat to verify peers.
- **Key Material Storage**:
  - **Android (Native)**: Ed25519 identity private keys, active room secrets, and reconnection passcodes are stored via `flutter_secure_storage` (`EncryptedSharedPreferences` / Android Keystore) and never written to plaintext `SharedPreferences`.
  - **Web**: Private keys, symmetric session keys, and reconnection passcodes stay strictly in volatile memory (never written to `localStorage`).

---

## Setup & Environment Variables

### 1. Backend (`backend/`)

Copy `backend/.env.example` to `backend/.env` and configure:

| Variable | Description | Example |
|---|---|---|
| `PORT` | HTTP/WebSocket listen port | `3000` |
| `NODE_ENV` | Runtime mode (`production` fails closed on CORS if `ALLOWED_ORIGINS` is empty) | `production` |
| `ALLOWED_ORIGINS` | Comma-separated allowed browser origins for Express & Socket.IO | `https://encline.vercel.app` |

Install and run:
```bash
cd backend
npm install
npm test
npm run dev   # or: npm start
```

### 2. Frontend (`frontend/`)

Copy `frontend/env/app.env.example.json` to `frontend/env/app.env.json` (gitignored):

```json
{
  "SIGNALING_URL": "https://your-relay.example.com",
  "UPDATE_MANIFEST_URL": "https://github.com/your-org/Encline/releases/latest/download/version.json"
}
```

- **Vercel**: Set `SIGNALING_URL=/realtime` in Vercel Project Environment Variables and ensure `vercel.json` rewrites `/realtime/:path*` to your live backend `/socket.io/:path*`.
- **GitHub Actions**: Set repository secrets `SIGNALING_URL` and `UPDATE_MANIFEST_URL`.

---

## Android Release Signing & In-Place Updates

> **Migration note**: Previous APK builds were signed with an ephemeral debug keystore. Users upgrading from a debug-signed APK must **uninstall once** before installing a release-signed APK. All future updates signed with the same release keystore install cleanly in place without uninstalling.

### Creating & Backing Up the Release Keystore

Generate one release keystore locally (outside git):

```bash
keytool -genkeypair -v -keystore encline-release.jks -alias encline -keyalg RSA -keysize 2048 -validity 10000
```

**Back up `encline-release.jks` and its passwords in at least two offline/encrypted locations** (for example an encrypted password manager and an offline backup drive). Losing the keystore prevents shipping in-place Android updates under the same application ID. **Never commit `.jks` files or `key.properties` to git.**

Encode the keystore cleanly and add these GitHub Repository Secrets for [build-apk.yml](.github/workflows/build-apk.yml):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Base64 string of `encline-release.jks` (single line, no wrapping) |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Key alias (e.g. `encline`) |
| `ANDROID_KEY_PASSWORD` | Key password |

### Publishing a Signed Release (`v*` Tag)

Pushing a version tag (for example `git tag v1.0.3 && git push origin v1.0.3`) triggers `build-apk.yml` to:
1. Build with `--build-name` from the tag and `--build-number` from the GitHub Actions run number.
2. Sign with the release keystore (`signingConfigs.release`).
3. Compute the APK SHA-256 checksum and write `version.json` (`{versionName, versionCode, minSupportedVersionCode, apkUrl, sha256, notes}`).
4. Create a GitHub Release with the signed APK and `version.json` assets attached.

The Android app checks `UPDATE_MANIFEST_URL` on launch/resume (throttled every 6 hours) and under **Settings → About → Check for updates**, verifies SHA-256 before opening the system package installer, and falls back to opening `apkUrl` in the browser if direct installation cannot start.

---

## Build & Test Commands

```bash
# Backend checks
cd backend
npm test
npm audit

# Frontend checks & builds
cd frontend
flutter pub get
flutter analyze
flutter test
flutter build web --release --no-web-resources-cdn --dart-define-from-file=env/app.env.json
flutter build apk --release --dart-define-from-file=env/app.env.json
```
