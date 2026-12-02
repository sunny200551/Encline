# Encline

Ephemeral, end-to-end encrypted peer-to-peer messaging with verifiable safety numbers.

- **Frontend (`frontend/`)**: Flutter (Web + Android)
- **Relay (`backend/`)**: Node.js + Express + Socket.IO signaling & encrypted fallback relay
- **Cryptography**: X25519 key agreement, Ed25519 identity signatures, ChaCha20-Poly1305 AEAD, SHA-256 KDF & safety numbers

> Encline does not use a blockchain or distributed ledger. Visual hash blocks and chain-link motifs represent cryptographic key pairing only.

---

## Security & Configuration Model

- **No hardcoded relay URLs or user-editable server fields**: The relay endpoint is compiled in at build time via `SIGNALING_URL` (`--dart-define-from-file=env/app.env.json`).
- **HTTPS / WSS enforced in release builds**: Plaintext `http://` fallback is permitted in debug builds only.
- **Same-origin Web Proxy**: On Vercel, the web client connects to `/realtime`, which `vercel.json` rewrites to the backend relay while enforcing strict CSP (`frame-ancestors 'none'`), `X-Content-Type-Options: nosniff`, and `Referrer-Policy: no-referrer`.
- **Minimal Invite Links**: Invite links and QR codes contain only the room ID (`?room=<ID>`). Because initial public keys traverse the relay, Encline includes a **Safety Number & QR Compare** screen so peers can verify keys out-of-band.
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
| `ALLOWED_ORIGINS` | Comma-separated allowed browser origins for Express & Socket.IO | `https://your-app.vercel.app` |

Install and run:
```bash
cd backend
npm install
npm test
npm start
```

### 2. Frontend (`frontend/`)

Copy `frontend/env/app.env.example.json` to `frontend/env/app.env.json` (gitignored):

```json
{
  "SIGNALING_URL": "https://your-relay.example.com"
}
```

For Vercel deployments, set `SIGNALING_URL=/realtime` in Vercel Project Environment Variables and update the rewrite destination in `vercel.json` to point to your backend relay URL. For GitHub Actions (`build-apk.yml` and `deploy.yml`), set the repository secret `SIGNALING_URL`.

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
