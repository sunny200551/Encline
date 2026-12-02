# Changelog

## True-Black Design System, QR Scanner Hardening, and Signed Auto-Updates

> **Android Upgrade Note**: Builds prior to this release were signed with per-run debug keys. Uninstall any existing debug-signed Encline APK **once** before installing a release-signed build. Subsequent versions signed with your release keystore install cleanly in place without uninstalling.

### Changed & Improved
- **True-Black & Minimal Design System**:
  - Replaced navy-grey dark surfaces with true black (`#000000`), layered flat surfaces (`#0A0A0A`, `#121212`, `#1A1A1A`), hairline `1px` borders (`#1F1F1F`, `#2E2E2E`), pure `#FFFFFF` light mode, 8pt spacing grid, `12/16/20` radii, and three flat user-selectable accents (`Cobalt #2F6BFF` / `#1D4ED8`, `Pine Teal #14B8A6`, `Graphite #E5E5E5`) with flat `12%` alpha status badges (`#34D399`, `#FBBF24`, `#F87171`).
  - Replaced bundled `Roboto` / `RobotoMono` with **Geist** and **Geist Mono** (including `assets/fonts/OFL.txt`) and defined an explicit `display / title / body / caption / mono` type scale with `ENCLINE` wordmark styling.
  - Redrew key identicons monochrome on `surface-2` with one deterministic accent block.
  - Replaced spinner loaders in session/contact lists with flat opacity-pulse placeholders (`EnclinePulseBox`), with zero gradients, glow shadows, or glassmorphism anywhere.
- **Adaptive Layouts & Chat Experience**:
  - Compacted the sidebar header (logo mark, `ENCLINE` wordmark, New icon button, search filter, underline `Chats` / `Contacts` tabs, and clean single-action empty states).
  - Made **Session Inspector** a full-height, collapsible right rail with a left hairline border visible at `1280px` and wider, and consolidated Cipher Suite / Cryptographic Architecture exclusively in **Security Center**.
  - Updated Security Center to a single `720px` centered column with hairline section dividers, copyable Geist Mono fingerprint, About/Update controls, and an outlined red Danger Zone action with confirmation sheet.
  - Added message date separators, solid-accent sent bubbles vs bordered `surface-2` received bubbles, hover (web) / tap (mobile) timestamp reveal, disappearing-message ring countdown, fade-and-rise message entry (`190ms`, respecting reduced motion), mobile send haptics, circular composer send button, and web keyboard shortcuts (`Enter` send, `Shift+Enter` newline, `Esc` dismiss panel, `Ctrl+K` new room).
  - Updated Splash Screen to pure black with a load-driven logo fade.
- **Android QR Scanner Fixes (`JoinRoomScreen`)**:
  - Built a full-screen scanner with flat corner brackets, torch toggle, `"Pick from gallery"` (`ImagePicker` + `analyzeImage`), `"Enter code manually"` fallback, readable `errorBuilder`, lifecycle pause/resume camera stop/start, `addPostFrameCallback` camera start, `800ms` duplicate-detection debounce, success haptics, and an `"Open settings"` sheet on permanently denied camera permission.
- **Release Signing & In-App Updates**:
  - Configured `signingConfigs.release` in `build.gradle.kts` via gitignored `key.properties`, updated `build-apk.yml` to decode keystore secrets, pass `--build-name`/`--build-number`, compute SHA-256, publish GitHub Releases on `v*` tags with `version.json`, added `UPDATE_MANIFEST_URL` host isolation validation in `AppConfig`, implemented Android `UpdateService` + `FileProvider` + `MainActivity` package installer channel with 6-hour throttling and mandatory minimum version enforcement, and added a Web service worker `"Update available / Reload"` snackbar.
  - Configured Vercel builds with `--no-web-resources-cdn` (local CanvasKit under strict CSP) and HTTP long-polling behind `/realtime`.

---

## Security, Design System, and Adaptive UX Overhaul

### Removed
- **Hardcoded backend URL & runtime server editing**: Removed the hardcoded Render URL from `StorageService`, removed `setDefaultServerUrl` / `getDefaultServerUrl`, removed the server URL inputs in Create Room and Security Settings, removed the `/version` and `/download-apk` update checks, and removed all user-facing references to "Render", "signaling", or server hostnames.
- **Server URL leakage in invite links**: Removed `server=` and key query parameters from invite links and QR codes, and deleted the localhost-rewriting logic in `JoinRoomScreen`.
- **Plaintext transport in release builds**: Removed `http://` fallback in release builds and set `android:usesCleartextTraffic="false"` in the main Android manifest (`true` in debug only).
- **Plaintext private key persistence**: Removed serialization of `myX25519PrivateKeyHex`, `myEd25519PrivateKeyHex`, `symmetricKeyHex`, and `reconnectPasscode` from `SharedPreferences`.
- **Unfiltered debug logging**: Removed all `print()` calls (including backend passcode/room/device logs and frontend URL/key/room logs).
- **Backend static web hosting & wildcard CORS**: Stopped serving `frontend/build/web` from `backend/server.js` and replaced `origin: "*"` with `ALLOWED_ORIGINS`.
- **Legacy styling & fixed splash**: Removed mutable `AppColors` / `AppGlow` / 6 cyber palettes, removed `GradientButton` and `GlassmorphicContainer`, removed runtime Google Fonts usage, replaced the fixed 3-second splash delay with load-driven initialization, and replaced the thin key-mismatch banner with a blocking bottom sheet.
