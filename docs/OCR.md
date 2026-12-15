# OCR languages — LoloScan

Bundled: `ara`, `eng` (tessdata_fast, Apache-2.0) in `app/assets/tessdata/`.

To add a language:
1. Download `<code>.traineddata` from https://github.com/tesseract-ocr/tessdata_fast
   (or `tessdata_best` for accuracy at ~3x size).
2. Put it in `app/assets/tessdata/` and add it to `app/assets/tessdata_config.json`.
3. Map the app language code to the Tesseract code in `TesseractEngine._codes`.

Latin-script languages already work through ML Kit without extra files.
