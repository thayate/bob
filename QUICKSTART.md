# 🚀 クイックスタートガイド

IBM Cloud Code Engineへのデプロイを最速で行うためのガイドです。

## ⚡ 5分でデプロイ

### ステップ1: IBM Cloud CLIのセットアップ

```bash
# macOSの場合
brew install ibm-cloud-cli

# 新しいターミナルを開くか、シェルを再読み込み
source ~/.zshrc  # zshの場合
# または
source ~/.bashrc  # bashの場合

# プラグインをインストール
ibmcloud plugin install code-engine
ibmcloud plugin install container-registry
```

### ステップ2: プロジェクトの準備

```bash
# プロジェクトディレクトリに移動
cd JP-Bobathon

# .envファイルを作成（まだの場合）
cp .env.example .env

# .envファイルを編集してAPIキーを設定
nano .env  # またはお好みのエディタ
```

### ステップ3: デプロイ実行

```bash
# 自動デプロイスクリプトを実行
./deploy-cloud.sh --auto
```

これだけです！スクリプトが自動的に以下を実行します：
- IBM Cloudへのログイン
- Container Registryの設定
- Dockerイメージのビルドとプッシュ
- Code Engineプロジェクトの作成
- シークレットの作成（APIキー）
- アプリケーションのデプロイ

### ステップ4: アクセス

デプロイ完了後、表示されるURLにアクセスしてください。

```
Application URL: https://hotel-invoice-analyzer.xxxxxxxxx.us-south.codeengine.appdomain.cloud
```

## 🔧 トラブルシューティング

### Dockerデーモンエラー

**問題**: `Cannot connect to the Docker daemon`

**解決策**:
```bash
# Rancher Desktopを起動
# アプリケーション → Rancher Desktop を起動

# 起動を確認（数分かかる場合があります）
docker ps

# 起動したら再度デプロイ
./deploy-cloud.sh --auto
```

### コマンドが見つからない

**問題**: `zsh: command not found: ibmcloud`

**解決策**:
```bash
# 新しいターミナルを開く
# または
source ~/.zshrc  # zshの場合
source ~/.bashrc  # bashの場合

# インストールを確認
which ibmcloud
```

### ログインエラー

**問題**: ログインできない

**解決策**:
```bash
# SSOを使用してログイン
ibmcloud login --sso

# リージョンを指定
ibmcloud login -r us-south
```

### APIキーエラー

**問題**: `WATSONX_API_KEY環境変数が設定されていません`

**解決策**:
```bash
# .envファイルを確認
cat .env | grep WATSONX_API_KEY

# 空の場合は設定
nano .env
```

## 📚 詳細ドキュメント

より詳しい情報は以下を参照：
- [`CLOUD_DEPLOYMENT_GUIDE.md`](CLOUD_DEPLOYMENT_GUIDE.md) - 完全なデプロイガイド
- [`DEPLOYMENT_GUIDE.md`](DEPLOYMENT_GUIDE.md) - ローカルデプロイガイド

## 💡 便利なコマンド

```bash
# ログを表示
ibmcloud ce application logs --name hotel-invoice-analyzer --follow

# ステータス確認
ibmcloud ce application get --name hotel-invoice-analyzer

# アプリケーション更新
ibmcloud ce application update --name hotel-invoice-analyzer \
  --image us.icr.io/hotel-invoice-analyzer/app:latest

# アプリケーション削除
ibmcloud ce application delete --name hotel-invoice-analyzer
```

---

**作成日**: 2026-04-27  
**作成者**: IBM Bob AI Assistant