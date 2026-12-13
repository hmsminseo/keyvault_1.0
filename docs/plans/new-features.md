# Six features after folder sync

This is a plan. Nothing here is built yet. Logic stays in Rust. Dart only draws. No GPL. No new crate unless a later note says a widely used one is required, and none is required for the first cut of these six.

The vault file is format version 2. New optional fields on an item do not need a new file version: old apps ignore unknown field keys only if they round-trip them. Today's `normalize_fields` drops keys it does not know, so each feature that stores a new key must add that key to the template before any save, or the next edit wipes it. That is the migration. Existing files open unchanged. A tombstone still clears secret fields, including history and attachment names.

## 1. Import from other apps

The user picks an export file. Keyvault reads it on the device, shows what it understood, and saves logins into the open vault. It does not upload the file.

Screens: pick a file, a mapping preview (which columns became title, username, password, website), a dedupe choice, a summary (added, updated, skipped, rejected), and a warning to delete the export. If the picker gave us a Storage Access Framework URI, a button deletes that file. If it did not, the warning still tells the user to delete it themselves.

Rust parses the file. Dart shows the rows. Parsers, with no new crate:

- Chrome and Google Password Manager CSV: name, url, username, password.
- Bitwarden unencrypted JSON and CSV: login name, username, password, uris.
- Enpass JSON: items and their fields.
- 1Password CSV: title, username, password, URL, notes. Cheap because it is another CSV with known headers.
- A small CSV reader in Rust covers quoted commas. `serde_json` is already in the crate.

Samsung Pass does not offer a documented password CSV or JSON we can trust. If a file from Samsung is one of the formats above, it imports. A proprietary Samsung blob is refused, not reverse engineered.

Bitwarden encrypted JSON is a later slice, not this one. It uses AES-CBC and HMAC, and PBKDF2 or Argon2. We already have Argon2. We do not have AES-CBC. Doing it properly means RustCrypto crates (`aes`, `cbc`, `hmac`, `pbkdf2`, `sha2`): old, widely downloaded, multi-maintainer, MIT or Apache-2.0, no GPL. That is feasible, and it is not free. Leave it until the unencrypted paths work.

Dedupe uses the autofill rule: same registrable domain and same username is the same login. The preview lets the user update the password or skip. A different username is a new login. Rows that are not logins are skipped and counted.

Caps: 8 MB for the file, 10 000 rows, and a field length cap so one cell cannot blow memory. Each parser has unit tests and its own fuzz target. Garbage must not panic.

Security: the export is plaintext. We warn, and we delete it when we hold the URI. Imported passwords are sealed with the vault key. Logs count rows. They do not record passwords or usernames.

No new permission. The file picker is the one the app already uses.

## 2. Password history

Each login can keep the previous passwords, with the time they were replaced. The user can view them, copy one, or put one back as the current password.

Suggest keeping 5. A new password pushes the old one. The oldest drops off. A restore counts as a change and pushes the current password into the history, so nothing is lost.

Screens: a History section on the login, behind the same reveal control as the password. Copy and Restore on each row.

Rust stores a list on the login (`password_history`), each entry a time and a secret. The template must include that key. Sync merge unions the two lists by time, keeps the newest 5, and does not let a losing revision erase the other's history. A tombstone clears the list. Sharing does not include history. The default is no: a share sends the current password only. History stays on the device and in the user's own sync folder, because that folder is the whole vault.

Tests: cap at 5, restore, merge union, share strips history, tombstone clears it. No new crate. No new permission.

## 3. Encrypted attachments

A login, card, or note can hold files and photos. The bytes are sealed with the vault key and stored beside the vault file, not inside the JSON, so the vault file stays small. The item stores only the attachment id, the file name, and the size.

Suggest 10 MB per file and 100 MB for the whole vault. Over the cap, the add is refused and nothing is half-written.

Screens: an Attachments section, a system picker for files and photos, an in-app view for images, and a size error.

Viewing decrypts into memory. Images draw in the app. We do not write plaintext into shared storage. If some other file type needs a system viewer, the decrypted bytes go to the app's private cache and that file is deleted when the viewer closes. The camera uses the system photo picker, which does not need the CAMERA permission.

Folder sync and backups must copy the attachment blobs with the vault, or the item points at nothing. Deletes become tombstones for the blob: the sealed file is removed after the tombstone has synced. A backup that omits the blobs is incomplete, and the backup screen should say so.

Tests: size caps, round trip, missing blob, sync copies the blob, tombstone deletes it. No new crate. No CAMERA permission.

## 4. Expiry reminders

Cards, identity items, and passwords can have an expiry date. Logins can optionally remind when the password is older than a chosen age. The existing audit already knows password age. This feature only adds a local notification.

Screens: a date field, a Reminders switch in Settings, and the permission explanation. The switch is off until the user turns it on.

Android 13 and later need `POST_NOTIFICATIONS`. We ask only when the user turns reminders on. Older Android has no runtime prompt. The notification text is "An item expires soon". It does not name the item unless the user opts into titles. The default is no titles.

Scheduling while locked: keep a small file of dates and opaque item ids, with no names. The clock can read that file without the vault key and post the generic notification. An encrypted schedule could not be read while locked, so the reminder would only fire when the app is open, which misses the point. Titles in that file would be secrets at rest, so they stay out unless the user opts in, and the plan recommends they do not.

No always-on service. A few alarms, set when the app is open, are enough. No new crate. One new permission, asked at opt-in.

## 5. Travel mode

The user marks tags (or whole items) as safe for travel. Turning travel mode on takes every other item off this device. Turning it off asks for the master password, then brings them back from the sync folder or the backup.

Hiding items in the list does not protect against a forced unlock. The items are still in the vault file, and the same password opens them. Leaving a sealed copy on this phone, encrypted with the same vault key, also does not protect: once someone has forced the password or the fingerprint, that key opens the copy too.

What does protect: the withheld items are removed from the vault file on this device, and the only remaining copy is not on this device (a folder or backup that stayed at home). If the sync folder is on this phone, travel mode does not protect those items from a forced unlock. The screen should say that in plain words before the user turns it on.

Tests: unmarked items disappear from the file, marked items remain, the wrong password does not restore, a folder that is on the device is called out as not enough. No new crate. No new permission. This depends on folder sync or a backup existing.

## 6. Emergency kit

A page the user can print or share: the app name, a blank line to write the master password by hand (the app never prints it), the steps to install Keyvault and open a backup, and where the backup or sync folder is. An optional QR holds only non-secret setup, such as the app name and a note that a backup exists. It does not hold the password, the vault key, or item data.

The page is drawn on the device and saved as an image. We already have the `qrcode` crate for the optional code. Sharing uses the system share sheet through a small Android intent, not a new package.

Tests: the image contains the app name and the blank line, and a test checks the password string is not in the bytes. No new crate. No new permission.

## How to split the builds

Smallest useful piece first. Sizes are how much of the app changes, not a calendar.

- v19 Password history. One field, the item screen, merge and sharing rules. Small.
- v20 Import. The useful one for moving passwords in. Four parsers, the preview, dedupe, fuzz targets. Medium. Encrypted Bitwarden stays out.
- v21 Expiry reminders. A date, a settings switch, alarms, one permission asked at opt-in. Small.
- v22 Emergency kit. One page, an image, the share sheet, an optional QR. Small.
- v23 Travel mode. Remove items from the device file, restore with the master password, and the honest warning. Medium, and it wants folder sync from v18.
- v24 Attachments. Sealed files beside the vault, pickers, an in-app image view, sync and backup. The largest of the six.

## Decisions

- When an import matches a login we already have: update the password, or skip. The plan's preview offers both.
- History length. The plan uses 5, and history is not included in a share.
- Attachment caps. The plan uses 10 MB per file and 100 MB total.
- Notification titles. The plan leaves them off. The notification says an item expires soon.
- Travel mode only helps if the other copy is not on this phone. Confirm that is the behaviour you want before v23.
