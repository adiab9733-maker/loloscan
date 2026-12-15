# Cloud setup

LoloScan works fully offline. Cloud features use **the user's own accounts**;
each provider needs a one-time app registration by whoever builds LoloScan.
Until a provider's client id is passed at build time, its tile says
"Not configured in this build" and cannot be tapped. Nothing is simulated.

All values below are public identifiers passed with `--dart-define`. Secrets
(Box client secret, Supabase service-role key) live only on the backend.

## Values you need from this build

| Item | Value |
|---|---|
| Android package | `com.loloscan.app` |
| Release signing SHA-1 | `05:40:08:D7:77:07:87:B6:23:D4:8A:F8:C5:38:CE:EE:A4:9E:AE:46` |
| Release signing SHA-256 | `AE:32:A5:C4:16:81:2F:92:AF:1D:18:96:2F:6E:7E:FD:26:87:BB:B4:0E:D7:E0:22:63:A8:C4:12:17:7A:84:AC` |
| OAuth redirect (OneDrive, Dropbox, Box) | `com.loloscan.app:/oauth2redirect` |
| LoloScan Cloud sign-in redirect | `loloscan://login-callback` |

If you publish through Google Play with Play App Signing, also register the
SHA-1 that Play Console shows under *App integrity*.

## Google Drive (recommended)
1. Google Cloud Console → create a project → enable **Google Drive API**.
2. OAuth consent screen: External, scope `https://www.googleapis.com/auth/drive.file`
   (LoloScan only sees files it created or the user opened with it; no
   restricted-scope verification needed).
3. Credentials → **Android** client: package `com.loloscan.app` + the SHA-1 above.
4. Credentials → **Web application** client. Its id is the server client id.
5. Build with `--dart-define=LOLOSCAN_GOOGLE_SERVER_CLIENT_ID=<web client id>`.

## Microsoft OneDrive
1. Entra admin center → App registrations → New. Supported accounts: personal
   and work/school.
2. Platform **Mobile and desktop**, redirect `com.loloscan.app:/oauth2redirect`.
3. API permissions (delegated): `Files.ReadWrite.AppFolder`, `User.Read`, `offline_access`.
4. `--dart-define=LOLOSCAN_ONEDRIVE_CLIENT_ID=<application id>`

## Dropbox
1. Dropbox App Console → Create app → Scoped access → **App folder**.
2. Permissions: `files.content.read`, `files.content.write`, `files.metadata.read`,
   `account_info.read`, `sharing.write` (for share links).
3. Redirect URI `com.loloscan.app:/oauth2redirect`; PKCE (no secret in app).
4. `--dart-define=LOLOSCAN_DROPBOX_APP_KEY=<app key>`

## Box
Box requires a client secret for token exchange, so the app sends the PKCE
code to the LoloScan API, which adds the secret.
1. Box Developer Console → Custom App → User Authentication (OAuth 2.0).
2. Redirect URI `com.loloscan.app:/oauth2redirect`; scope "Read and write all files".
3. App: `--dart-define=LOLOSCAN_BOX_CLIENT_ID=<id> --dart-define=LOLOSCAN_API_URL=<api>`
4. Backend env: `LOLOSCAN_BOX_CLIENT_ID`, `LOLOSCAN_BOX_CLIENT_SECRET`.

## WebDAV, Nextcloud, S3-compatible
No registration. Users enter their server details in Cloud Storage:
- Nextcloud: server URL, username, **app password** (Settings → Security).
- WebDAV: full URL. HTTPS is required (plain HTTP only for localhost testing).
- S3 / MinIO / Wasabi / R2 / B2: endpoint, region, bucket, access key, secret.
  Recommend a key limited to that one bucket.
Passwords and keys are stored in the Android Keystore only.

## LoloScan Cloud (Supabase)
1. Create a Supabase project; run `backend/supabase/migrations/*.sql`.
2. Auth → URL configuration → add `loloscan://login-callback` to redirect URLs.
3. Auth → Providers: enable Email (magic link); Google and Apple if wanted.
4. App: `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=<publishable key>`
5. Account deletion: backend env `LOLOSCAN_SUPABASE_SERVICE_ROLE_KEY` (server only).
Storage objects live under `<user_id>/…` in the private `documents` bucket;
RLS lets each user reach only their own prefix. No admin policy reads documents.

## iCloud
Not available on Android (Apple offers no Android API). Users can export from
iPhone Files and share to LoloScan.
