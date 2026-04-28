# ☁️ IBM Cloud Code Engine デプロイガイド

このガイドでは、ホテル請求書分析システムを IBM Cloud Code Engine にデプロイする手順を説明します。  
watsonx.ai の API キーは、ソースコードやコンテナイメージに埋め込まず、Code Engine の Secret として安全に設定します。

---

## 📋 目次

- [前提条件](#前提条件)
- [構成の概要](#構成の概要)
- [必要な環境変数](#必要な環境変数)
- [デプロイ手順](#デプロイ手順)
- [API キーを安全に扱うポイント](#api-キーを安全に扱うポイント)
- [更新手順](#更新手順)
- [動作確認](#動作確認)
- [トラブルシューティング](#トラブルシューティング)

---

## 前提条件

以下が準備済みであることを確認してください。

- IBM Cloud アカウント
- IBM Cloud CLI のインストール
- Code Engine プラグインのインストール
- コンテナイメージを配置するレジストリー
  - IBM Cloud Container Registry もしくは Docker Hub など
- 本アプリのコンテナがローカルでビルド可能であること

CLI の準備例:

```bash
ibmcloud login --sso
ibmcloud plugin install code-engine
ibmcloud ce project select --name <PROJECT_NAME>
```

Code Engine プロジェクトがまだない場合は作成します。

```bash
ibmcloud ce project create --name <PROJECT_NAME>
ibmcloud ce project select --name <PROJECT_NAME>
```

---

## 構成の概要

このアプリは [`JP-Bobathon/Dockerfile`](JP-Bobathon/Dockerfile) により Streamlit アプリとして起動し、`8501` 番ポートを待ち受けます。

コンテナ起動コマンドの実体:

```bash
streamlit run app.py --server.port=8501 --server.address=0.0.0.0
```

そのため、Code Engine のアプリ作成時には以下を前提に設定します。

- 公開ポート: `8501`
- 実行時に必要な環境変数を注入
- 機密値は Secret として保持

---

## 必要な環境変数

[`JP-Bobathon/.env.example`](JP-Bobathon/.env.example) に基づく必須・任意の環境変数は以下です。

### 必須

- `WATSONX_URL`
- `WATSONX_API_KEY`
- `WATSONX_PROJECT_ID`

### 推奨

- `WATSONX_MODEL_NAME`

### 任意

- `MAX_FILE_SIZE_MB`
- `MAX_FILES`
- `DEBUG_MODE`

設定例:

```env
WATSONX_URL=https://us-south.ml.cloud.ibm.com
WATSONX_API_KEY=***secret***
WATSONX_PROJECT_ID=your-project-id
WATSONX_MODEL_NAME=ibm/granite-13b-chat-v2
MAX_FILE_SIZE_MB=10
MAX_FILES=5
DEBUG_MODE=false
```

---

## デプロイ手順

## ステップ1: Container Registry にログイン

IBM Cloud Container Registry を使う例です。

```bash
ibmcloud login --sso
ibmcloud target -r us-south
ibmcloud cr login
```

名前空間が未作成なら作成します。

```bash
ibmcloud cr namespace-add <REGISTRY_NAMESPACE>
```

---

## ステップ2: コンテナイメージをビルド

[`JP-Bobathon`](JP-Bobathon) ディレクトリでイメージをビルドします。

```bash
cd JP-Bobathon
docker build -t us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest .
```

ビルド確認:

```bash
docker images | grep hotel-invoice-analyzer
```

---

## ステップ3: イメージをプッシュ

```bash
docker push us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest
```

プッシュ後に確認:

```bash
ibmcloud cr images | grep hotel-invoice-analyzer
```

---

## ステップ4: Secret を作成して API キーを安全に登録

最重要ポイントです。  
`WATSONX_API_KEY` は `--env` に直接書かず、Secret に保存します。

まず Secret を作成します。

```bash
ibmcloud ce secret create --name watsonx-secret --from-literal WATSONX_API_KEY=<YOUR_API_KEY>
```

必要に応じて、機密性のある値をまとめて Secret 化できます。

```bash
ibmcloud ce secret create --name watsonx-secret \
  --from-literal WATSONX_API_KEY=<YOUR_API_KEY>
```

確認:

```bash
ibmcloud ce secret get --name watsonx-secret
```

---

## ステップ5: Code Engine アプリを作成

アプリを新規作成します。  
非機密値は通常の環境変数、API キーは Secret 参照で設定します。

```bash
ibmcloud ce application create \
  --name hotel-invoice-analyzer \
  --image us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest \
  --port 8501 \
  --cpu 1 \
  --memory 2G \
  --min-scale 0 \
  --max-scale 2 \
  --env WATSONX_URL=https://us-south.ml.cloud.ibm.com \
  --env WATSONX_PROJECT_ID=<YOUR_WATSONX_PROJECT_ID> \
  --env WATSONX_MODEL_NAME=ibm/granite-13b-chat-v2 \
  --env MAX_FILE_SIZE_MB=10 \
  --env MAX_FILES=5 \
  --env DEBUG_MODE=false \
  --secret-env WATSONX_API_KEY=watsonx-secret:WATSONX_API_KEY
```

作成後、URL を確認します。

```bash
ibmcloud ce application get --name hotel-invoice-analyzer
```

---

## ステップ6: ブラウザでアクセス

公開 URL を取得します。

```bash
ibmcloud ce application get --name hotel-invoice-analyzer
```

出力に含まれる URL をブラウザで開きます。

例:

```text
https://hotel-invoice-analyzer.<random>.<region>.codeengine.appdomain.cloud
```

---

## API キーを安全に扱うポイント

### 1. `.env` を Git にコミットしない

ローカル確認用の `.env` はそのままコミットしないでください。  
テンプレートとして [`JP-Bobathon/.env.example`](JP-Bobathon/.env.example) のみ共有します。

### 2. Dockerfile に API キーを書かない

[`JP-Bobathon/Dockerfile`](JP-Bobathon/Dockerfile) に `ENV WATSONX_API_KEY=...` のような記述を追加しないでください。  
イメージに埋め込まれると漏えいリスクが高まります。

### 3. `--secret-env` を使用する

Code Engine では、以下のように Secret を環境変数へマッピングします。

```bash
--secret-env WATSONX_API_KEY=watsonx-secret:WATSONX_API_KEY
```

これにより、アプリ実行時のみ `WATSONX_API_KEY` が注入されます。

### 4. シェル履歴に API キーを残したくない場合

より安全に行うには、対話式入力やローカルファイル経由を検討してください。  
たとえば一時的にローカル環境変数へ設定してから Secret を作る方法です。

```bash
export WATSONX_API_KEY='<YOUR_API_KEY>'
ibmcloud ce secret create --name watsonx-secret --from-literal WATSONX_API_KEY=$WATSONX_API_KEY
unset WATSONX_API_KEY
```

---

## 更新手順

アプリを更新する場合は、新しいイメージをビルドしてプッシュし、アプリを更新します。

### イメージ更新

```bash
docker build -t us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest .
docker push us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest
```

### アプリ更新

```bash
ibmcloud ce application update \
  --name hotel-invoice-analyzer \
  --image us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest
```

---

## Secret 更新手順

API キーをローテーションする場合は、Secret を再作成または更新します。

既存 Secret を削除して再作成する例:

```bash
ibmcloud ce secret delete --name watsonx-secret
ibmcloud ce secret create --name watsonx-secret --from-literal WATSONX_API_KEY=<NEW_API_KEY>
```

その後、必要に応じてアプリを再デプロイまたは再起動します。

```bash
ibmcloud ce application update --name hotel-invoice-analyzer
```

---

## 動作確認

### アプリ状態の確認

```bash
ibmcloud ce application list
ibmcloud ce application get --name hotel-invoice-analyzer
```

### ログ確認

```bash
ibmcloud ce application logs --name hotel-invoice-analyzer --follow
```

### ヘルスチェック確認

Streamlit のヘルスチェックパスは以下です。

```text
/_stcore/health
```

必要であれば公開 URL に続けて確認します。

```bash
curl https://<APP_URL>/_stcore/health
```

---

## トラブルシューティング

### 1. 起動に失敗する

確認項目:

- `--port 8501` を指定しているか
- コンテナが `0.0.0.0:8501` で待ち受けるか
- イメージの push が成功しているか

確認コマンド:

```bash
ibmcloud ce application get --name hotel-invoice-analyzer
ibmcloud ce application logs --name hotel-invoice-analyzer --follow
```

### 2. API キー未設定エラーが出る

症状例:

```text
WATSONX_API_KEY環境変数が設定されていません
```

確認項目:

- Secret が存在するか
- `--secret-env WATSONX_API_KEY=watsonx-secret:WATSONX_API_KEY` を指定したか
- Secret 名とキー名のスペルが一致しているか

確認コマンド:

```bash
ibmcloud ce secret list
ibmcloud ce secret get --name watsonx-secret
```

### 3. watsonx 接続エラーが出る

確認項目:

- `WATSONX_URL` が正しいか
- `WATSONX_PROJECT_ID` が正しいか
- API キーに誤りがないか

### 4. アプリ URL にアクセスできない

確認項目:

- Application の Ready 状態を確認
- デプロイ直後は起動完了まで少し待つ
- `min-scale=0` の場合、初回アクセス時にコールドスタートが発生することがある

---

## 推奨コマンドまとめ

最小構成の実行例です。

```bash
ibmcloud login --sso
ibmcloud plugin install code-engine
ibmcloud ce project select --name <PROJECT_NAME>
ibmcloud target -r us-south
ibmcloud cr login

docker build -t us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest ./JP-Bobathon
docker push us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest

ibmcloud ce secret create --name watsonx-secret --from-literal WATSONX_API_KEY=<YOUR_API_KEY>

ibmcloud ce application create \
  --name hotel-invoice-analyzer \
  --image us.icr.io/<REGISTRY_NAMESPACE>/hotel-invoice-analyzer:latest \
  --port 8501 \
  --env WATSONX_URL=https://us-south.ml.cloud.ibm.com \
  --env WATSONX_PROJECT_ID=<YOUR_WATSONX_PROJECT_ID> \
  --env WATSONX_MODEL_NAME=ibm/granite-13b-chat-v2 \
  --secret-env WATSONX_API_KEY=watsonx-secret:WATSONX_API_KEY
```

---

**作成日**: 2026-04-28  
**対象**: IBM Cloud Code Engine  
**備考**: API キーは Secret で管理し、イメージや Git リポジトリーに含めないこと