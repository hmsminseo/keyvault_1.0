# Autofill basics

Keyvault should fill a login in another Android app, or in Chrome, and offer to save a new one. The vault stays offline. A password never leaves the vault until the user has just unlocked.

v1.0.17 builds this slice. The matching rules stay in the Rust core. Kotlin only reads the Android structure and returns an authentication intent. A dataset holds a username or password only after unlock.

## Goal

The user turns Keyvault on in Android's autofill settings. On a login field, Android shows a Keyvault suggestion. Tapping it asks for a fingerprint or the master password, then fills the username and password. After a new sign-in, Android can ask whether to save it. A login is offered only for the same app signer, or the same website registrable domain. A look-alike site or a replaced signing certificate gets a warning and no fill.

Accessibility autofill stays a greyed "Coming soon" row. This slice does not read the screen.

## Screens

- Settings, Autofill. A row "Set as autofill service" opens the system picker. The row shows On or Off.
- A short sheet that explains the Android path: Settings, Passwords and accounts, Autofill service.
- Unlock to fill. Fingerprint first, master password as the other path. This screen is the authentication activity Android shows. It uses FLAG_SECURE.
- Choose a login, when more than one saved login matches.
- Save to Keyvault? Shown only after unlock. Save or cancel.
- A warning when the app's signing certificate is not the one that was stored. No login is listed.
- The inline chip above the keyboard is drawn by Android, not by Flutter. The preview is only a picture of that chip.

## Who does what

Kotlin stays small. An `AutofillService` reads the structure Android gives it: package name, signing certificate, and web domain. It does not decide which login matches, and it does not put a password in the first response. It asks Rust, through flutter_rust_bridge, for a match. If Rust says there is a match, Kotlin returns a dataset whose authentication is an intent. The intent opens the unlock screen. Only after that screen succeeds does Kotlin build a dataset that contains the username and password.

Dart draws the unlock screen, the picker, the save prompt, and the warning. It does not compare domains or certificates.

Rust owns the rules:

- App: package name and the SHA-256 of the signing certificate, both stored the first time the user saves or links that app. A later request matches only when both are the same. A different certificate is a signer change, not a match.
- Web: the registrable domain, eTLD+1, from Android's `webDomain`. Chrome's compatibility mode and Android 14+ are the sources of that domain. The public suffix list is bundled. `www.example.com` and `login.example.com` match a login saved for `example.com`. `paypal.com.evil.com`, `paypa1.com`, and a non-ASCII look-alike do not.
- IP addresses match only that exact address.

No new Rust crate. The suffix list is data, under MPL 2.0, noted in `rust/src/core/PUBLIC_SUFFIX_NOTICE.txt`.

## Security

- The unauthenticated autofill response never contains a secret. It contains only the fact that Keyvault can fill, plus the authentication intent.
- Unlock reuses the existing fingerprint path (the secure-storage prompt) or the master password. The same auto-prompt behaviour as opening the app.
- FLAG_SECURE on the unlock, picker, save, and warning screens.
- The only new manifest entry is the autofill service and `BIND_AUTOFILL_SERVICE`. No extra network permission. No accessibility service.
- Matching refuses a different signer and a different registrable domain. The warning screen explains a signer change. It does not offer "fill anyway" in this slice.

## Done

- The user can select Keyvault in Android's autofill settings from the in-app row, and the row shows whether it is the current service.
- A login field in another app, and a login field in Chrome, shows a Keyvault suggestion. Android 11 and later use the inline suggestion. Older Android gets the dataset dropdown.
- Tapping the suggestion shows the unlock screen before any secret is filled.
- Several matches show the picker. One match fills after unlock.
- A new sign-in can be saved after unlock, and the package plus certificate, or the registrable domain, is stored with it.
- A changed certificate shows the warning and fills nothing.
- Tests cover the matcher, including look-alikes, `co.uk`, `github.io`, the `www.ck` exception, and a certificate mismatch. A fuzz target runs the matcher on arbitrary bytes without panicking.
- `cargo test`, clippy, fmt, audit, deny, `flutter test`, and `dart analyze` pass.

## Risks and decisions

- Chrome only supplies a domain when the service declares compatibility mode. That declaration has to be in the manifest or Chrome will not send `webDomain`, and web matching will not run.
- The public suffix list is refreshed with each app update. Run `tool/refresh_public_suffix.sh` and set the date in `rust/src/core/PUBLIC_SUFFIX_NOTICE.txt`. This snapshot is 2026-12-12.
- A signer change blocks the fill. "Don't fill" is the primary button. "Trust new signature" asks for the master password, not a fingerprint, then stores the new certificate and appends a history line.
- Saving updates the password when a login already exists for the same app or domain and the same username. Otherwise it creates a login. Both happen only after unlock.
- One-time codes stay out. The "fill TOTP" row stays Coming soon.
- Inline suggestions are drawn by the IME. Keyvault can only supply the text Android shows in the chip. The preview is not the real chip.
- `FLAG_SECURE` hides these screens from recents and screenshots. That is intended. It also means a user cannot screenshot the unlock screen to ask for help.
