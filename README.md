# Private Vault

Private Vault is a private, offline-first encrypted file vault for photos, videos, PDFs, and text notes. All data stays on the device: there is no backend, account server, analytics, or cloud sync.

## Features

- Local signup and login with bcrypt password hashing
- AES-256-GCM encryption for file bytes, metadata, and thumbnails
- User-scoped vault data with per-user SQLite storage
- Import photos, videos, PDFs, text notes, and arbitrary files
- Albums, folders, search, filters, sorting, rename, copy, move, and delete
- In-app image, video, PDF, and text preview
- Multi-select actions with native sharing via `share_plus`
- Auto-lock on inactivity and backgrounding
- Mobile-first responsive UI for Android, iOS, and Web
- Web drag-and-drop import

## Tech stack

- Flutter
- SQLite via `sqflite`
- bcrypt password hashing via `password_guard`
- AES-256-GCM encryption and PBKDF2 key derivation via `cryptography`
- `flutter_secure_storage` and `shared_preferences`
- `file_picker`, `image_picker`, `video_player`, and `pdfrx`
- `share_plus`

## How to run

Prerequisites: Flutter 3.5+ with Dart 3.5+.

### Chrome

```powershell
flutter pub get
flutter run -d chrome
```

### Android

Connect an Android device with USB debugging enabled, then run:

```powershell
flutter pub get
flutter run
```

If multiple devices are connected, list them first:

```powershell
flutter devices
flutter run -d <device-id>
```

## Screenshots

Add screenshots here before publishing, for example:

```markdown
![Vault home](docs/screenshots/vault-home.png)
![File preview](docs/screenshots/file-preview.png)
![Multi-select](docs/screenshots/multi-select.png)
```

## Security notes

- Passwords are hashed with bcrypt at cost 12. Plaintext passwords are never stored.
- Encryption keys are derived from the password with PBKDF2-HMAC-SHA256 and retained only in memory while the vault is unlocked.
- Encryption keys and signing secrets are never logged or hardcoded.
- Session signing secrets are generated randomly and stored in platform-secure storage; Web uses a local fallback.
- Vault records are scoped to the signed-in user.
- Password recovery is intentionally unavailable: losing the password makes encrypted data unrecoverable.
- This is a local MVP; production Web deployments should use HTTPS and a hardened browser-storage strategy.

## License

MIT. See [LICENSE](LICENSE).
