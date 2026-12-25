"""Optional FastAPI companion bridge adapting YoMiTsu's Comic Translator SDK
to local Koharu (`koharu-rs/koharu`) or MangaTranslator (`meangrinch/MangaTranslator`)
pipelines. Run with: `uvicorn bridge_server.server:app --host 127.0.0.1 --port 8765`
"""

from __future__ import annotations

import json
import urllib.parse
import urllib.request
from fastapi import FastAPI
from pydantic import BaseModel

app = FastAPI(title="YoMiTsu ComicTranslator Bridge", version="1.0.0")


class TranslateRequest(BaseModel):
    image_url: str
    image_base64: str | None = None
    source_language: str = "auto"
    target_language: str = "en"
    include_osb_sfx: bool = True
    cleaning_only: bool = False
    font_pack: str = "AnimeAce"


@app.get("/api/v1/health")
def health() -> dict[str, str]:
    return {"status": "ok", "engine": "yomitsu-comic-translator-bridge"}


@app.post("/api/v1/translate")
def translate(req: TranslateRequest) -> dict[str, object]:
    # Returns Koharu-compatible schema. Plug in local ONNX/Koharu/MangaTranslator
    # detector + OCR + inpainting models here when running on GPU hosts.
    return {
        "image_url": req.image_url,
        "target_language": req.target_language,
        "blocks": [],
        "cleaned_image_base64": None,
        "note": "Bridge online. Connect Koharu or MangaTranslator inference weights for bubble OCR & inpainting.",
    }
