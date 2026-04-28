# 🚀 ローカルコンテナデプロイガイド（Rancher Desktop）

このガイドでは、Rancher Desktopを使用してホテル請求書分析システムをローカルコンテナ環境にデプロイする手順を説明します。

## 📋 目次

- [前提条件](#前提条件)
- [推奨事項](#推奨事項)
- [デプロイ手順](#デプロイ手順)
- [トラブルシューティング](#トラブルシューティング)
- [運用管理](#運用管理)

---

## 前提条件

### 必須ソフトウェア

✅ **Rancher Desktop**
- バージョン: 1.10.0以上
- コンテナランタイム: containerd または dockerd（推奨: dockerd）
- Kubernetes: 無効でも可（Docker Composeのみ使用する場合）

✅ **環境設定**
- `.env`ファイルが作成され、watsonx.ai APIキーが設定済み
- 十分なディスク容量（最低5GB推奨）
- メモリ: 最低4GB推奨（Rancher Desktop設定）

### Rancher Desktop設定の確認

1. **Rancher Desktopを起動**
2. **設定を確認**:
   - `Preferences` → `Container Engine`
   - **推奨**: `dockerd (moby)` を選択
   - `Kubernetes`は無効でも可

3. **リソース設定**:
   - `Preferences` → `Virtual Machine`
   - **メモリ**: 最低4GB（推奨: 6GB以上）
   - **CPU**: 最低2コア（推奨: 4コア以上）
   - **ディスク**: 最低20GB

---

## 推奨事項

### 1. セキュリティのベストプラクティス

#### 環境変数の管理

**❌ 避けるべき方法**:
```bash
# .envファイルをGitにコミット
git add .env  # 絶対にしないこと！
```

**✅ 推奨方法**:
```bash
# .env.exampleをテンプレートとして使用
cp .env.example .env

# .envファイルを編集してAPIキーを設定
# .gitignoreで.envが除外されていることを確認
```

#### APIキーの保護

```bash
# .envファイルのパーミッションを制限（macOS/Linux）
chmod 600 .env

# 内容を確認（APIキーが正しく設定されているか）
cat .env
```

### 2. イメージビルドの最適化

#### マルチステージビルド（オプション）

より小さなイメージサイズが必要な場合は、マルチステージビルドを検討してください。

#### ビルドキャッシュの活用

```bash
# 初回ビルド時にキャッシュを作成
docker compose build

# 依存関係が変更されていない場合、キャッシュを使用して高速ビルド
docker compose build --no-cache  # キャッシュを使わない場合
```

### 3. 開発環境とプロダクション環境の分離

#### 開発用docker-compose.yml

開発時はコードの変更を即座に反映させるため、ボリュームマウントを使用：

```yaml
# docker-compose.dev.yml
services:
  hotel-invoice-analyzer:
    volumes:
      - ./app.py:/app/app.py
      - ./doc_processing.py:/app/doc_processing.py
      - ./model_gateway.py:/app/model_gateway.py
      - ./examples:/app/examples:ro
```

---

## デプロイ手順

### ステップ1: 環境準備

```bash
# プロジェクトディレクトリに移動
cd JP-Bobathon

# .envファイルが存在することを確認
ls -la .env

# .envファイルの内容を確認（APIキーが設定されているか）
cat .env
```

### ステップ2: Dockerイメージのビルド

#### 方法A: Docker Composeを使用（推奨）

```bash
# イメージをビルド
docker compose build

# ビルドの進行状況を確認
# 初回は5-10分程度かかる場合があります
```

#### 方法B: Dockerコマンドを直接使用

```bash
# イメージをビルド
docker build -t hotel-invoice-analyzer:latest .

# ビルドされたイメージを確認
docker images | grep hotel-invoice-analyzer
```

### ステップ3: コンテナの起動

#### 方法A: Docker Composeを使用（推奨）

```bash
# バックグラウンドで起動
docker compose up -d

# ログを確認
docker compose logs -f

# 起動を確認
docker compose ps
```

#### 方法B: Dockerコマンドを直接使用

```bash
# コンテナを起動
docker run -d \
  --name hotel-invoice-analyzer \
  -p 8501:8501 \
  --env-file .env \
  -v $(pwd)/examples:/app/examples:ro \
  hotel-invoice-analyzer:latest

# ログを確認
docker logs -f hotel-invoice-analyzer
```

### ステップ4: アプリケーションへのアクセス

1. **ブラウザを開く**
   ```
   http://localhost:8501
   ```

2. **動作確認**
   - UIが正しく表示されることを確認
   - サンプルPDFファイルをアップロード
   - データが正しく抽出されることを確認

### ステップ5: ヘルスチェック

```bash
# ヘルスチェックエンドポイントを確認
curl http://localhost:8501/_stcore/health

# コンテナのヘルスステータスを確認
docker compose ps
# または
docker ps
```

---

## トラブルシューティング

### 問題1: コンテナが起動しない

**症状**:
```bash
docker compose ps
# STATUS: Exited (1)
```

**解決策**:

1. **ログを確認**:
```bash
docker compose logs
```

2. **よくある原因**:
   - `.env`ファイルが存在しない
   - APIキーが設定されていない
   - ポート8501が既に使用されている

3. **ポートの確認**:
```bash
# macOS/Linux
lsof -i :8501

# ポートを変更する場合
# docker-compose.ymlを編集
ports:
  - "8502:8501"  # ホスト側のポートを変更
```

### 問題2: APIキーエラー

**症状**:
```
ValueError: WATSONX_API_KEY環境変数が設定されていません
```

**解決策**:

1. **.envファイルを確認**:
```bash
cat .env | grep WATSONX_API_KEY
```

2. **環境変数が正しく渡されているか確認**:
```bash
docker compose exec hotel-invoice-analyzer env | grep WATSONX
```

3. **コンテナを再起動**:
```bash
docker compose down
docker compose up -d
```

### 問題3: PDFアップロードエラー

**症状**:
```
PDF変換エラー
```

**解決策**:

1. **ファイルサイズを確認**:
   - 最大10MB以下であることを確認

2. **PDFファイルの形式を確認**:
   - 暗号化されていないこと
   - 破損していないこと

3. **ログを確認**:
```bash
docker compose logs -f | grep "PDF"
```

### 問題4: メモリ不足

**症状**:
```
Killed
MemoryError
```

**解決策**:

1. **Rancher Desktopのメモリを増やす**:
   - `Preferences` → `Virtual Machine`
   - メモリを6GB以上に設定

2. **コンテナのメモリ制限を設定**:
```yaml
# docker-compose.yml
services:
  hotel-invoice-analyzer:
    deploy:
      resources:
        limits:
          memory: 2G
        reservations:
          memory: 1G
```

### 問題5: ネットワークエラー

**症状**:
```
HTTP Request: POST https://us-south.ml.cloud.ibm.com/ml/v1/text/generation failed
```

**解決策**:

1. **インターネット接続を確認**:
```bash
curl -I https://us-south.ml.cloud.ibm.com
```

2. **プロキシ設定が必要な場合**:
```yaml
# docker-compose.yml
services:
  hotel-invoice-analyzer:
    environment:
      - HTTP_PROXY=http://proxy.example.com:8080
      - HTTPS_PROXY=http://proxy.example.com:8080
```

---

## 運用管理

### コンテナの管理

#### 起動・停止

```bash
# 起動
docker compose up -d

# 停止
docker compose stop

# 停止して削除
docker compose down

# 停止、削除、ボリュームも削除
docker compose down -v
```

#### ログの確認

```bash
# リアルタイムでログを表示
docker compose logs -f

# 最新100行を表示
docker compose logs --tail=100

# 特定のサービスのログのみ
docker compose logs -f hotel-invoice-analyzer
```

#### リソース使用状況の確認

```bash
# コンテナのリソース使用状況
docker stats

# ディスク使用状況
docker system df

# 詳細情報
docker system df -v
```

### イメージの管理

#### イメージの更新

```bash
# コードを変更した後、イメージを再ビルド
docker compose build --no-cache

# 古いイメージを削除
docker image prune -a
```

#### イメージのバックアップ

```bash
# イメージをtarファイルとして保存
docker save hotel-invoice-analyzer:latest -o hotel-invoice-analyzer.tar

# tarファイルからイメージを復元
docker load -i hotel-invoice-analyzer.tar
```

### データのバックアップ

```bash
# .envファイルのバックアップ
cp .env .env.backup

# ログのバックアップ
docker compose logs > logs_$(date +%Y%m%d_%H%M%S).txt
```

### クリーンアップ

```bash
# 停止中のコンテナを削除
docker container prune

# 未使用のイメージを削除
docker image prune -a

# 未使用のボリュームを削除
docker volume prune

# すべてをクリーンアップ（注意！）
docker system prune -a --volumes
```

---

## パフォーマンス最適化

### 1. イメージサイズの削減

現在のイメージサイズを確認:
```bash
docker images hotel-invoice-analyzer
```

最適化のヒント:
- 不要なファイルを`.dockerignore`に追加
- マルチステージビルドの使用
- Alpine Linuxベースイメージの検討（互換性に注意）

### 2. ビルド時間の短縮

```bash
# BuildKitを有効化（Docker 18.09+）
export DOCKER_BUILDKIT=1
docker compose build
```

### 3. キャッシュの活用

```bash
# 依存関係のみを先にインストール
# Dockerfileの順序を最適化済み
```

---

## セキュリティチェックリスト

- [ ] `.env`ファイルが`.gitignore`に含まれている
- [ ] APIキーが環境変数として管理されている
- [ ] コンテナが非rootユーザーで実行されている（オプション）
- [ ] 不要なポートが公開されていない
- [ ] ログに機密情報が含まれていない
- [ ] 定期的にベースイメージを更新している

---

## 次のステップ

### IBM Cloud Code Engineへのデプロイ

ローカルでの動作確認が完了したら、IBM Cloud Code Engineへのデプロイを検討してください。

詳細は別途提供される`CLOUD_DEPLOYMENT_GUIDE.md`を参照してください。

### CI/CDパイプラインの構築

GitHub Actionsを使用した自動ビルド・デプロイの設定を検討してください。

---

## サポート

問題が解決しない場合は、以下を確認してください:

1. このガイドのトラブルシューティングセクション
2. `PROJECT_README.md`のトラブルシューティング
3. Rancher Desktopの公式ドキュメント
4. Docker Composeの公式ドキュメント

---

**作成日**: 2026-04-17  
**作成者**: IBM Bob AI Assistant  
**バージョン**: 1.0