# API documentation (LoloScan processing API)

FastAPI service in `backend/api`, version 1.2.0. Base URL is passed to the
app as `LOLOSCAN_API_URL`. Authenticated endpoints need
`Authorization: Bearer <Supabase access token>` (verified via JWKS). All
endpoints are rate limited per client; uploads are limited to
`LOLOSCAN_MAX_UPLOAD_MB`. Interactive docs: `GET /docs`.

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/healthz` | no | Liveness |
| POST | `/v1/ocr` | yes | Server OCR (Tesseract ara+eng) for one image/PDF |
| POST | `/v1/convert?target=docx\|xlsx\|pptx\|pdf` | yes | Office ↔ PDF via LibreOffice |
| POST | `/v1/pdf/merge`, `/protect`, `/unlock`, `/optimize`, `/metadata` | yes | Lossless PDF operations (pikepdf) |
| POST | `/v1/ai/ask` | yes | Document Q&A with Claude (app asks for consent each time) |
| POST | `/v1/oauth/box/token` | no | Box code/refresh exchange; adds the client secret server-side |
| POST | `/v1/oauth/box/revoke` | no | Revoke a Box token on disconnect |
| DELETE | `/v1/account` | yes | Delete the caller's own LoloScan Cloud account and storage |

## `POST /v1/oauth/box/token`
Body (JSON): `{"grant_type": "authorization_code", "code": "...", "code_verifier": "...", "redirect_uri": "com.loloscan.app:/oauth2redirect"}`
or `{"grant_type": "refresh_token", "refresh_token": "...", "redirect_uri": "com.loloscan.app:/oauth2redirect"}`.
Any other `redirect_uri` is rejected (400). Response: Box's token JSON
(`access_token`, `refresh_token`, `expires_in`). Box errors are reported as
400/502 without echoing provider details. 501 when Box is not configured.

## `POST /v1/oauth/box/revoke`
Body: `{"token": "<refresh or access token>"}` → 204.

## `DELETE /v1/account`
Deletes every object under `<uid>/` in the `documents` bucket (walking
sub-folders, 1000 per page), then the auth user (rows cascade). Acts only on
the token's subject. 204 on success; 501 if
`LOLOSCAN_SUPABASE_SERVICE_ROLE_KEY` is not set; 502 if Supabase refuses.

## Environment
See `backend/api/.env.example`. The service-role key and Box secret are
server-only and must never be passed to the app.
