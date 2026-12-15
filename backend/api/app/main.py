from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .routers import account, ai, convert, ocr, pdf

app = FastAPI(title="LoloScan API", version="1.2.0", docs_url="/docs", redoc_url=None)
# Mobile clients don't need CORS; the admin dashboard origin is added here when deployed.
app.add_middleware(
    CORSMiddleware, allow_origins=[], allow_methods=["POST", "GET"], allow_headers=["Authorization", "Content-Type"]
)

for r in (pdf.router, ocr.router, convert.router, ai.router, account.router):
    app.include_router(r)


@app.get("/healthz")
def healthz() -> dict:
    return {"ok": True}
