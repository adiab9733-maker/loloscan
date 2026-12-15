FROM python:3.13-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
      tesseract-ocr tesseract-ocr-ara tesseract-ocr-eng libreoffice-writer libreoffice-calc libreoffice-impress \
      fonts-noto-core fonts-noto-ui-core && rm -rf /var/lib/apt/lists/*
RUN useradd --create-home app
WORKDIR /srv
COPY pyproject.toml .
COPY app ./app
RUN pip install --no-cache-dir .
USER app
EXPOSE 8080
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080", "--workers", "1"]
