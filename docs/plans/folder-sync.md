# Folder sync and auto sync

Keyvault should keep an encrypted copy of the vault in a folder the user picks, and later use the same sync engine for Google Drive, iCloud, and Wi-Fi. This note is the plan. v18 builds the folder target only. The other three stay named rows that say Coming soon. This run does not ship the folder picker.

There is no server, no cloud account inside Keyvault, and no new network code. The folder can sit on the phone, an SD card, a USB drive, or inside a folder that another app already syncs, such as Syncthing, Samsung Cloud, or OneDrive. Keyvault does not talk to those services. It only reads and writes files in the folder the user chose.

## One engine

Every target implements the same small interface in Rust: list the objects, read one, write one with an expected revision, and verify that a blob is a sealed vault of an allowed size. The revision is an etag. If the write finds a newer revision, it does not overwrite. The engine reads again and merges.

Local folder is the only target in v18. Drive, iCloud, and Wi-Fi plug into the same interface later. iCloud is only worth building if an iPhone version is approved. Wi-Fi is a later target, not this build. No pairing, no mDNS, and no Noise.

Auto sync is one global switch. It defaults to on once a target is set up, and off before that. Each target can follow that switch, force itself on, or force itself off. The default is follow. The same rules apply to every target:

- After unlock, merge.
- When the app returns to the foreground, merge.
- After an edit, wait 4 seconds, then merge. Further edits reset the wait.
- When the app locks or goes to the background, write out the already sealed file. Do not decrypt it and do not merge.
- While the vault is locked, a merge is only remembered. The next unlock does it. Merging needs the vault key.
- There is no always-on background service.

A failure retries after 1, 2, 4, 8 seconds, and then at most once a minute. The vault stays usable the whole time. A failed sync never blocks opening an item.

WorkManager is not worth it for v18. A job that runs after the process is gone cannot merge, because the key is gone, and a late write of an old sealed file can put a stale copy in the folder. The lock path already writes the current sealed file while the process is still alive. If the process is killed first, the next time the app is open it syncs.

The All Items screen shows the status: last synced time, a spinning sync, or an error badge. The badge does not hide the list.

## The folder

The user picks the folder with Android's Storage Access Framework (`ACTION_OPEN_DOCUMENT_TREE`). Keyvault keeps the persistable URI permission. That needs no new Android permission. `INTERNET` stays what it is today: only the optional Have I Been Pwned check, and only when the user turns that on. Folder sync does not add `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE`, or `NEARBY_WIFI_DEVICES`. The app still makes no internet call besides that opt-in check.

Keyvault writes two kinds of file, both encrypted:

- `vault.keyvault`, the same sealed vault file the app already uses.
- `sync.manifest`, a small sealed note: the vault id, a generation counter, a clock per device, and a hash of the vault file. The plain layout is checked in Rust before it is sealed. A bad or huge note is rejected. It holds no item and no password.

Nothing in the folder is plaintext. Logs record the folder's display name, the generation, counts of added, updated, and tombstoned items, and an error token. They do not record the master password, the vault key, or item fields.

Suggested default: keep the last 5 sealed copies next to the live file (`vault.keyvault.bak.1` and so on). A conflict or a crash can fall back to one of those. Harris can change the number.

Writes prefer a new file and then a rename over the live name. Some providers cannot rename. Those get a write into a sibling file, then a copy onto the live document, then a delete of the sibling. The previous backup is kept first, so a failed write does not leave the folder empty.

Sync runs only while the app is open: on unlock, on resume, after an edit (the 4 second wait), on lock as a write-out, and when the user taps Sync now.

## How two copies combine

Both copies must be the same vault. The vault id is inside the sealed file. A file from a different vault does not decrypt with this vault's key, or it decrypts and then the ids do not match. Either way Keyvault stops, shows a warning, and does not replace the phone's vault.

The master password does not have to be the same text on both devices. Changing the password wraps the same vault key again. Merge opens both files with that key, not with the password string. A second vault created from scratch is a different vault, even if the password text matches, and it is refused.

Items merge with the rules already in the vault:

1. Items match on their id.
2. The higher revision wins.
3. If the revision is equal, the later timestamp wins.
4. If that is also equal, the greater canonical JSON wins, so two devices agree.
5. A winning delete stays as a tombstone. The secret fields are already cleared. The other device learns the item is gone. The list hides the tombstone.

A conflict never drops an item. The engine merges, and it keeps the previous sealed file as a backup. If both devices edited the same item, one revision wins and the other remains in that backup.

If the folder copy is strictly older than the last clock this phone wrote, that is a rollback (an old file put back, or a sync app restoring yesterday). Keyvault does not replace the phone with it. It warns, and it keeps the phone's copy. If the clocks overlap because both devices edited while the folder was apart, that is a normal merge, not a rollback.

## When the folder is not there

If the card is unplugged, the provider is gone, or the user revokes the permission, sync stops. The vault on the phone is left as it is. The screen says the folder is unavailable and offers to pick it again. Stop syncing releases the stored permission and leaves the files in the folder. It does not delete them.

A full disk fails the write. The phone's vault is unchanged, and the previous folder file is unchanged if the new write did not finish.

## Restore on a new phone

Picking `vault.keyvault` out of that folder and entering the master password is the restore that already exists for a backup file. It comes with the folder: the welcome screen can offer "Restore from folder" as that same pick-a-file step. Google Drive restore stays Coming soon. There is no separate Wi-Fi restore.

## What done means

- The user can pick a folder, and the permission is still there after a restart.
- Auto sync follows the rules above for that folder. Sync now does one merge while unlocked.
- A different vault is refused. A rollback warns and does not replace the phone. A normal conflict merges and keeps a backup.
- Tombstones propagate. The result screen shows added, updated, and conflicts.
- Drive, iCloud, and Wi-Fi are visible, disabled, and labelled Coming soon. They do not open a socket.
- No new permission and no new crate.
- The manifest parser has unit tests and a fuzz target. `cargo test`, clippy, fmt, audit, deny, `flutter test`, and `dart analyze` pass.

## Left for Harris

- How many sealed backups to keep. This plan uses 5.
- A folder file that is older than the last one this phone wrote: warn and keep the phone's copy (this plan), or merge it anyway.
- Files left by Syncthing or OneDrive as conflict copies: ignore them (this plan), or offer a button to merge one.
- Stop syncing: leave the files in the folder (this plan), or delete them too.
- Per target, follow the global Auto sync switch, or only one global switch with no per-target override. This plan uses follow, on, or off, and follow is the default.
