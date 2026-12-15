# Deployment — LoloScan

## Supabase
1. Create a project; `supabase link` then `supabase db push` (applies `backend/supabase/migrations`).
2. Auth → URL configuration: add `com.loloscan.app://login-callback` to redirect URLs.
3. Auth → Email templates → Magic link: paste `backend/supabase/templates/magic_link.html`;
   subject "Your LoloScan sign-in link · رابط الدخول إلى لولو سكان".
4. Google / Apple providers: configure with bundle id `com.loloscan.app` (phase 2 in the app).

## Processing API
```bash
cd backend/api
cp .env.example .env     # LOLOSCAN_SUPABASE_URL, ANTHROPIC_API_KEY, limits
docker build -t loloscan-api .
docker run --env-file .env -p 8080:8080 loloscan-api
```
Run behind HTTPS. One worker per container (in-process rate limiter); scale out
with Redis-backed limits first. Health check: `GET /healthz`.

## App stores
- Google Play: package `com.loloscan.app`, upload the AAB, listing text and icons from
  `docs/store/listing.md` and `branding/png/`.
- App Store: bundle id `com.loloscan.app`, same listing; icons are already in the asset catalog.

## Identifiers and migration notes
- Previous internal id `app.waraqa.waraqa` was never published or registered with any
  service, so no store, auth, billing or deep-link migration is needed.
- Env var prefix changed from `WARAQA_` to `LOLOSCAN_`: update any existing `.env`.

## 1.2.0 additions
- Supabase Auth redirect URLs: add `loloscan://login-callback`.
- API env: `LOLOSCAN_BOX_CLIENT_ID`, `LOLOSCAN_BOX_CLIENT_SECRET` (Box),
  `LOLOSCAN_SUPABASE_SERVICE_ROLE_KEY` (account deletion only).
- Cloud provider registration: docs/CLOUD_SETUP.md.
- Play Console: upload the AAB signed with the LoloScan release key (or enrol
  in Play App Signing and register Play's SHA-1 with Google/Microsoft/Dropbox).
