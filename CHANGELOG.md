# Changelog

## Security, Design System, and Adaptive UX Overhaul

### Removed
- **Hardcoded backend URL & runtime server editing**: Removed the hardcoded Render URL from `StorageService`, removed `setDefaultServerUrl` / `getDefaultServerUrl`, removed the server URL inputs in Create Room and Security Settings, removed the `/version` and `/download-apk` update checks, and removed all user-facing references to "Render", "signaling", or server hostnames.
- **Server URL leakage in invite links**: Removed `server=` and key query parameters from invite links and QR codes, and deleted the localhost-rewriting logic in `JoinRoomScreen`.
- **Plaintext transport in release builds**: Removed `http://` fallback in release builds and set `android:usesCleartextTraffic="false"` in the main Android manifest (`true` in debug only).
- **Plaintext private key persistence**: Removed serialization of `myX25519PrivateKeyHex`, `myEd25519PrivateKeyHex`, `symmetricKeyHex`, and `reconnectPasscode` from `SharedPreferences`.
- **Unfiltered debug logging**: Removed all `print()` calls (including backend passcode/room/device logs and frontend URL/key/room logs).
- **Backend static web hosting & wildcard CORS**: Stopped serving `frontend/build/web` from `backend/server.js` and replaced `origin: "*"` with `ALLOWED_ORIGINS`.
- **Legacy styling & fixed splash**: Removed mutable `AppColors` / `AppGlow` / 6 cyber palettes, removed `GradientButton` and `GlassmorphicContainer`, removed runtime Google Fonts usage, replaced the fixed 3-second splash delay with load-driven initialization, and replaced the thin key-mismatch banner with a blocking bottom sheet.

### Added & Improved
- Compile-time configuration via `String.fromEnvironment('SIGNALING_URL')` and `--dart-define-from-file=env/app.env.json`, with `vercel.json` same-origin `/realtime/*` rewrite and strict security headers (`CSP`, `X-Content-Type-Options`, `Referrer-Policy`, `frame-ancestors 'none'`).
- Backend hardening: `helmet`, `express-rate-limit`, per-IP and per-socket sliding-window rate limits, `crypto.randomInt` room ID generation, strict payload schema/size validation (`maxHttpBufferSize`), and passcode brute-force lockout.
- Secure storage (`flutter_secure_storage` on native, volatile memory on web) and debug-only redacted `AppLogger`.
- Calm security-first `ThemeData` + `EnclineTokens` (`ThemeExtension`) with Dark/Light modes, 3 accents, bundled `Roboto` & `RobotoMono` font assets, and reusable UI components.
- Adaptive 3-pane (>=1100px), 2-pane (720-1099px), and mobile bottom-navigation (<720px) shell backed by typed `AppNavigationState`, 3-step onboarding, room stepper, Safety Number & QR verification screen, Security Center, reduced-motion support, WCAG AA accessibility, and PWA/Android platform polish.
