# google_mlkit_text_recognition references the optional Chinese, Devanagari,
# Japanese and Korean recognisers. LoloScan ships only the Latin model (Arabic
# goes through Tesseract), so those classes are intentionally absent.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
