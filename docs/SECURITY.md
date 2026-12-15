# Security

## Principles
- Local-first: scanning, OCR, PDF tools, library, migration and portable
  backups work without an account or network.
- No secrets in the app. Only public identifiers are passed with
  `--dart-define` (Supabase publishable key, OAuth client ids). The Box
  client secret and the Supabase service-role key exist only on the backend.
- Nothing leaves the device without explicit consent: cloud upload consent
  for backup/sync, and per-use consent for AI and server OCR.

## Credentials
| What | Where |
|---|---|
| Cloud OAuth refresh/access tokens, WebDAV/S3 passwords and keys | Android Keystore via `flutter_secure_storage` (`SecretStore`), never in the database, prefs, logs or backups |
| Non-secret account config (provider, label, URL, bucket) | `cloud_accounts.config_json` |
| Backup password (only when encryption is on) | Keystore, so scheduled backups can run |
| App-lock PIN | PBKDF2 hash in Keystore |
| Release keystore | Outside the repo; `key.properties` is gitignored |

OAuth uses Authorization Code + PKCE (AppAuth / Google Identity). Tokens are
refreshed once on 401; if refresh fails the account shows "Sign-in expired,
reconnect" (`CloudAuthExpired`). Disconnect deletes local tokens and revokes
them where the provider supports it (Dropbox, Box via backend).

Scopes are minimal: Google `drive.file`, OneDrive `Files.ReadWrite.AppFolder`,
Dropbox App folder. LoloScan cannot see the rest of the user's drive.

## Encryption
`.loloscanbackup` and encrypted cloud backups: AES-256-GCM, 1 MiB chunks,
STREAM nonces (8-byte random prefix + counter), AAD binds header, chunk index
and final flag; PBKDF2-HMAC-SHA256 600,000 iterations, 16-byte salt.
Detects wrong password, tampering, reordering and truncation. Archive writes
are atomic (`.part` then rename).

## Data safety rules enforced in code
- Migration never writes to source locations; it copies into private staging.
- ZIP extraction rejects absolute paths and `..` (zip-slip).
- Restore never overwrites files; *Replace* needs a second confirmation and
  moves the current copy to the recycle bin.
- Sync: deletions do not propagate unless enabled; when enabled they become
  recycle-bin moves. A run that would delete more than 20% of synced
  documents stops before changing anything and asks the user.
- Cloud-only conversion verifies every file exists in the cloud with the same
  size, and refuses documents with unsynced changes.
- WebDAV requires HTTPS (except localhost for tests).

## Backend
JWT verification via Supabase JWKS, rate limiting, upload limits. Supabase
RLS on every table; storage restricted to `<uid>/` prefixes; no admin policy
reads document content. `DELETE /v1/account` acts only on the JWT subject.

## Reporting
Open a private security advisory on the GitHub repository.
