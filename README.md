# Keyvault

Keyvault is a local-first password manager. The vault file lives on the device. There is no company server, no account, and no network call in this phase. The first target is an Android app sideloaded onto a Samsung Galaxy S25 Ultra. The owner is Harris, in Korea.

The name is one Dart constant, `kAppName` in `lib/app_name.dart`. The Android launcher string mirrors it and a widget test checks they match.

## Pinned versions

| Tool | Version |
| --- | --- |
| Rust | 1.93.1 (`rust-toolchain.toml`) |
| Flutter | 3.50.3 |
| Dart | 3.14.3 (the Dart that ships with Flutter 3.50.3) |
| flutter_rust_bridge | 2.13.0 |

## Layout

Dart draws the screens. Rust does the work: the KDF, the AEAD, the vault model, storage, the password generator, TOTP, and import/export. `flutter_rust_bridge` 2.13 connects them with Dart native assets (`hook/build.dart`). No new C or C++ is part of this project. The Flutter Linux and Android runners are the stock generated projects.

## Run

```bash
# Rust 1.93.1 from rust-toolchain.toml, Flutter 3.50.3 on PATH
flutter pub get
flutter run -d linux          # development
flutter run -d <android-id>   # a device or emulator
```

The vault file is `vault.keyvault` in the app support directory.

## Test and check

```bash
cargo fmt --manifest-path rust/Cargo.toml --check
cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings
cargo test --manifest-path rust/Cargo.toml
cargo audit --file rust/Cargo.lock
cargo deny --manifest-path rust/Cargo.toml check
flutter analyze
flutter test
```

`flutter test` loads `rust/target/release/librust_lib_keyvault.so`. Build it once with:

```bash
cargo build --release --manifest-path rust/Cargo.toml
```

CI is `.github/workflows/ci.yml`. It runs the same checks. `cargo deny` allows only permissive licenses (MIT, Apache-2.0, BSD, ISC, Unicode, Zlib, MPL-2.0, CC0, Unlicense). GPL, AGPL, and LGPL are not on that list, so they fail the check. The unpublished crate itself is ignored.

## Build the Android APK

```bash
export ANDROID_HOME=/path/to/android-sdk
export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/<ndk-version>"
flutter build apk --release --target-platform android-arm64
```

Release builds sign with a PKCS12 keystore when one is configured. The keystore file and the passwords stay outside git. If the configuration is missing, Gradle signs with the debug keystore and prints a warning that names no path and no password.

Create `android/key.properties` (this file is gitignored):

```
storeFile=/absolute/path/to/the-release-keystore.p12
storePassword=<store password>
keyAlias=keyvault
keyPassword=<key password>
```

`storeFile` may be absolute, or relative to `android/app`. A `.p12` or `.pfx` file is read as PKCS12.

The same four values can be passed in the environment for one build. A set variable overrides the matching line in `key.properties`:

```bash
export KEYVAULT_KEYSTORE_PATH=/absolute/path/to/the-release-keystore.p12
export KEYVAULT_KEYSTORE_PASSWORD='<store password>'
export KEYVAULT_KEY_ALIAS=keyvault
export KEYVAULT_KEY_PASSWORD='<key password>'
```

All four have to be present, and the keystore file has to exist, or the build falls back to the debug keystore. This APK is for sideloading, not for a Play Store listing.

`minSdk` is 28. `targetSdk` follows the Flutter SDK.

## Security design

The master password never leaves the device and is never written down.

1. A random 16-byte salt and Argon2id parameters live in the vault header. The mobile default is the second recommendation in RFC 9106 for memory-constrained devices: **m = 64 MiB (65536 KiB), t = 3, p = 1**, 32-byte output, Argon2 version 0x13. A file cannot ask for more than 256 MiB or 10 passes. That cap is only a local denial-of-service guard.
2. Argon2id produces a key-encryption key. That key wraps a random 32-byte vault key with XChaCha20-Poly1305. The wrap's associated data is the vault id, so the wrapped key cannot be moved to another vault.
3. The vault body is one XChaCha20-Poly1305 ciphertext under the vault key. The nonce is random (24 bytes). The file prefix, including the header, is the associated data. A changed ciphertext or a changed header fails authentication.
4. Changing the master password generates a new salt, wraps the **same** vault key, and seals the body again because the header is associated data. Items are not re-keyed one by one.
5. The file format is versioned (`KVLT`, version 1). An unknown version is rejected.
6. Secrets in Rust sit in `Zeroizing` or `secrecy` values and are wiped when those values drop. The unlocked session wipes item secrets when it is locked. Nothing in the core logs a password, a key, or a vault item.
7. Biometric unlock is optional and off by default. Turning it on stores the vault key with `flutter_secure_storage`'s Android Keystore AES-GCM mode, which uses StrongBox when the phone has it and otherwise the TEE, and requires a strong biometric. `local_auth` checks that biometrics exist and confirms the user before the key is stored. The master password always works.
8. The app locks after an idle timeout (default 5 minutes) and whenever it goes to the background. A copied username or password is cleared from the clipboard after 30 seconds if it is still there. Android sets `FLAG_SECURE`, so screenshots and the recents preview are blocked. After 5 wrong master passwords the next attempts wait 5, 10, 20, 40, then 60 seconds. The counter is a local sidecar, not a secret. Someone who can edit app files can delete it. Argon2id is the real limit.
9. Android backup and device transfer of app data are disabled.

Tests include the RFC 9106 Argon2id vector, the draft-irtf-cfrg-xchacha-03 A.3.1 XChaCha20-Poly1305 vector, the RFC 6238 SHA-1 TOTP vectors, a full seal/open round trip, a wrong-password failure, and tamper checks on the ciphertext and the header.

## Vault model and the Phase 2 sync boundary

The next sync step is a folder the user picks (a phone folder, a card, or a folder another app already syncs). Google Drive, iCloud, and Wi-Fi are later targets on the same engine. This build does not add those transports and does not add network permissions. The internet permission stays limited to the optional breach check.

The model is merge-friendly now:

- Every login has a stable UUID.
- Every change increments a per-item revision and sets `modified_ms`.
- A delete becomes a tombstone. Secret fields are cleared. The tombstone stays so another device can learn about the delete.

Merge rules, in order: higher revision wins; if the revision ties, the later timestamp wins; if that ties, the lexicographically greater canonical JSON wins, so two devices compute the same result. A winning tombstone stays in the file and is hidden from the list. Two bodies with different vault ids are not merged.

`VaultStore` is how sealed bytes are read and written. Phase 1 ships `FileVaultStore`. `SyncTarget` is the shared boundary for a folder, and later for Drive, iCloud, and Wi-Fi: list, read, write, and verify a sealed blob, plus a revision. `sync_once` merges two sealed blobs with the local vault key and writes the result back. Tests cover that with in-memory fakes. No Drive client and no network sync exist yet. The plan is `docs/plans/folder-sync.md`.

## Phase 1 features

- Create a vault with a master password and a strength meter. Unlock and lock. When biometric unlock is on, the system prompt appears once per lock, after the first frame, and only while the app is in the foreground. Cancel or failure leaves the master-password field focused, with a fingerprint button to retry. A biometric lockout or an invalidated key turns biometric unlock off until it is enabled again.
- Items in five categories: Login, Credit Card, Identity, Note, and a standalone Password. Favorites and tags. The vault file is format version 2; version 1 files migrate on open.
- All Items, Browse, Audit, and Settings. On a phone the sections sit in a floating pill bar with a raised add button. Landscape uses a rounded navigation rail, and a wide window shows the list and the open item side by side.
- Add and edit keep an inline password generator. One tap fills the password from the last settings; the panel can change length, character sets, or passphrase mode without leaving the form.
- Password generator (length and character sets) and passphrase mode. Randomness comes from the OS CSPRNG (`getrandom`) and `rand`.
- TOTP codes with a countdown. SHA-1, 6 digits, 30 seconds, unless an `otpauth://` URI says otherwise.
- Offline audit for weak, reused, and old passwords (the age is configurable). Items that already have a TOTP secret are listed as 2FA supported. Compromised and breached checks need a network service and are shown as coming later. This build does not open a socket.
- Export and import of the same encrypted file, through the system file picker.
- Settings: vault, general (language and light or dark theme; dark is the default), security (auto-lock and biometrics), Android autofill, advanced, help, and about.
- English and Korean from the start (`lib/l10n`), no hard-coded UI strings, directional layout, Pretendard Regular and Bold (Latin and the full Hangul syllable block), large text, and screen-reader labels.

Passphrases use the [EFF large wordlist](https://www.eff.org/deeplinks/2016/07/new-wordlists-random-passphrases) (CC BY 3.0). Pretendard is under the SIL Open Font License; see `assets/fonts/OFL.txt` and `assets/fonts/NOTICE.txt`.

## Status

Phase 1 is implemented: the Rust core, the Flutter UI, tests, license checks, and a release arm64 APK.

Checked on this build:

- `cargo test`: 27 passed
- `cargo clippy --all-targets -- -D warnings`: clean
- `cargo fmt --check`: clean
- `cargo audit`: no vulnerabilities in `rust/Cargo.lock`
- `cargo deny check`: advisories, bans, licenses, and sources ok
- `flutter analyze`: no issues
- `flutter test`: 8 passed (UI in English and Korean, large text, right-to-left, the biometric prompt firing once, and a real vault round trip through the bridge)

Unlock and vault encryption run on a Rust worker (`async` bridge calls) so the UI can show progress. Search uses an in-memory index in the open vault and is case-insensitive; Hangul is matched as syllables. List rows are summaries and do not contain passwords. A password is read only when it is revealed or copied. Dart still cannot wipe a `String` the way Rust can zeroize memory: after a secret is dropped it waits for garbage collection. Text controllers are cleared when their screen is disposed, including when the vault locks.

The release APK is arm64-v8a only. It is signed with the release keystore when that is configured, and with the debug keystore otherwise. Symbols are written outside the repo with `--split-debug-info`. Screenshots of All Items, Browse, Audit, Settings, a login, and Add item with the generator, in English and Korean, at 412×915, 915×412, and 1280×800, are in `docs/screenshots/`. They were taken from the Linux build because this environment has no Android emulator. They use fake demo items only.

Android autofill is in v1.0.17. Not started: Google Drive sync, LAN sync, a desktop product, and a browser extension. There is no web build.

## Autofill

Keyvault registers an Android autofill service. On a Samsung Galaxy S25 Ultra: open Keyvault, Settings, Autofill, and tap "Set as autofill service". Android opens its picker. Choose Keyvault. The row then reads On. Filling a login asks for a fingerprint or the master password before any password leaves the vault. A changed app signature is blocked until the master password is entered. One-time codes are not filled.

The public suffix list is bundled and refreshed with each app update. Run `tool/refresh_public_suffix.sh`, then set the snapshot date in `rust/src/core/PUBLIC_SUFFIX_NOTICE.txt`. The list is MPL-2.0 data, not a crate.

## Caveats

- The cryptographic primitives are from audited crates. This composition has not had an independent audit.
- The Dart heap can retain password strings until garbage collection. Rust wipes its own copies.
- Biometric unlock stores the vault key in the Android Keystore. A coerced biometric, or a compromise of the Keystore, unwraps it. The master password is not stored and remains the fallback.
- The lockout counter is local and can be reset by editing app files.
- The Linux build used for development and screenshots does not set a screenshot block. It is not a hardened desktop release.
- Clipboard clearing is best-effort and only clears the clipboard if it still holds the value this app copied.
- A master-password change re-seals the single payload under the same vault key. It does not re-encrypt each item under a new key.
- The strength meter is a short heuristic, not an estimate of crack time.
- A release APK is signed with the configured release keystore. If that configuration is missing, the APK is signed with the debug key and should only be installed from a build you trust.

## License

Licensed under the Apache License 2.0. Copyright 2026 MH_2.
