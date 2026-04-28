# ホテル請求書分析システム - Dockerfile
FROM python:3.12-slim

# Python 実行時設定
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# 作業ディレクトリの設定
WORKDIR /app

# 実行に必要な最小パッケージのみインストール
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    curl \
    && rm -rf /var/lib/apt/lists/*

# 非rootユーザーの作成
RUN useradd -m -u 1000 appuser

# Pythonの依存関係をコピーしてインストール
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt && \
    find /usr/local -depth \
      \( -type d \( -name test -o -name tests -o -name __pycache__ \) \
      -o -type f \( -name "*.pyc" -o -name "*.pyo" \) \) -exec rm -rf {} +

# アプリケーションファイルをコピー
COPY --chown=appuser:appuser app.py .
COPY --chown=appuser:appuser doc_processing.py .
COPY --chown=appuser:appuser model_gateway.py .

# サンプルファイル用のディレクトリを作成
RUN mkdir -p /app/examples /home/appuser/.streamlit && \
    chown -R appuser:appuser /app /home/appuser

# サンプルファイルをコピー（存在する場合）
COPY --chown=appuser:appuser examples/ examples/

# Streamlit設定ファイルを作成
RUN printf '%s\n' \
    '[general]' \
    'email = ""' \
    '' \
    '[server]' \
    'headless = true' \
    'enableCORS = false' \
    'port = 8501' \
    'address = "0.0.0.0"' \
    > /home/appuser/.streamlit/config.toml

# 非rootユーザーに切り替え
USER appuser

# ポートの公開
EXPOSE 8501

# ヘルスチェック
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8501/_stcore/health || exit 1

# アプリケーションの起動
CMD ["python", "app.py"]