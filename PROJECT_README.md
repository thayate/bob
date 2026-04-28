# 🏨 ホテル請求書分析システム

AI駆動の経費分析ツール - ホテル請求書PDFから自動的にデータを抽出し、視覚的に分析します。

![Python](https://img.shields.io/badge/Python-3.12+-blue.svg)
![Streamlit](https://img.shields.io/badge/Streamlit-1.28+-red.svg)
![License](https://img.shields.io/badge/License-MIT-green.svg)

## 📋 目次

- [概要](#概要)
- [主な機能](#主な機能)
- [技術スタック](#技術スタック)
- [前提条件](#前提条件)
- [インストール](#インストール)
- [設定](#設定)
- [使用方法](#使用方法)
- [プロジェクト構造](#プロジェクト構造)
- [トラブルシューティング](#トラブルシューティング)

## 概要

このアプリケーションは、ホテルの請求書PDFファイルを処理し、IBM watsonx.aiのLLMを使用して経費情報を自動抽出します。抽出されたデータは、インタラクティブなテーブルとグラフで視覚化され、経費管理を効率化します。

### 主な特徴

- 🤖 **AI駆動**: IBM watsonx.aiを使用した高精度なデータ抽出
- 📊 **視覚化**: Plotlyによるインタラクティブなグラフ
- 🔄 **バッチ処理**: 最大5つのPDFファイルを同時処理
- 💾 **エクスポート**: CSV形式でのデータダウンロード
- 🎨 **モダンUI**: Streamlitによる直感的なユーザーインターフェース

## 主な機能

### 1. PDFファイルのアップロード
- 複数ファイル対応（最大5ファイル）
- ファイルサイズ検証（各ファイル最大10MB）
- ドラッグ&ドロップ対応

### 2. データ抽出
- 日付、ホテル名、カテゴリ、説明、金額を自動抽出
- LangChainによるPDF処理
- watsonx.ai LLMによる高精度な情報抽出

### 3. データ表示
- ソート可能なテーブル表示
- ホテル名・カテゴリでのフィルタリング
- CSV形式でのエクスポート

### 4. データ分析
- ホテル別経費サマリー（横棒グラフ）
- カテゴリ別経費サマリー（円グラフ）
- 要約統計の表示

## 技術スタック

- **フロントエンド**: Streamlit 1.28+
- **バックエンド**: Python 3.12+
- **ドキュメント処理**: LangChain, PyPDF
- **データ処理**: pandas 2.0+
- **可視化**: Plotly 5.17+
- **LLM推論**: IBM watsonx.ai
- **環境管理**: python-dotenv

## 前提条件

### 必須
- Python 3.12 または 3.13
- IBM watsonx.ai アカウント
- watsonx.ai API キー
- watsonx.ai プロジェクトID

### 推奨
- 仮想環境（venv または conda）
- Git

## インストール

### 1. リポジトリのクローン

```bash
git clone <repository-url>
cd JP-Bobathon
```

### 2. 仮想環境の作成

```bash
# venvを使用する場合
python -m venv .venv

# Windowsの場合
.venv\Scripts\activate

# macOS/Linuxの場合
source .venv/bin/activate
```

### 3. 依存関係のインストール

```bash
pip install -r requirements.txt
```

## 設定

### 1. 環境変数ファイルの作成

```bash
cp .env.example .env
```

### 2. .envファイルの編集

`.env`ファイルを開き、以下の値を設定してください：

```bash
# watsonx.ai API設定（必須）
WATSONX_URL=https://us-south.ml.cloud.ibm.com
WATSONX_API_KEY=your_api_key_here
WATSONX_PROJECT_ID=your_project_id_here
WATSONX_MODEL_NAME=ibm/granite-13b-chat-v2

# アプリケーション設定（オプション）
MAX_FILE_SIZE_MB=10
MAX_FILES=5
DEBUG_MODE=false
```

### 3. watsonx.ai API キーの取得方法

1. [IBM watsonx.ai](https://www.ibm.com/watsonx)にログイン
2. Welcomeページの「Developer Access」セクションに移動
3. 「Create API key」をクリック
4. 生成されたAPIキーをコピーして`.env`ファイルに貼り付け
5. プロジェクトIDも同様に取得して設定

## 使用方法

### アプリケーションの起動

```bash
streamlit run app.py
```

ブラウザが自動的に開き、アプリケーションが表示されます（通常は http://localhost:8501）。

### 基本的な使い方

1. **ファイルのアップロード**
   - 「PDFファイルを選択してください」ボタンをクリック
   - 最大5つのホテル請求書PDFファイルを選択

2. **データの抽出**
   - 「📄 請求書を処理」ボタンをクリック
   - AIが自動的にデータを抽出（数秒〜数分かかる場合があります）

3. **データの確認**
   - 抽出されたデータがテーブルに表示されます
   - ホテル名やカテゴリでフィルタリング可能
   - 「📥 CSVでダウンロード」ボタンでエクスポート

4. **データの分析**
   - 「📊 データを分析」ボタンをクリック
   - ホテル別・カテゴリ別のグラフが表示されます

## プロジェクト構造

```
JP-Bobathon/
├── app.py                      # Streamlit UIメインスクリプト
├── doc_processing.py           # ビジネスロジック層
├── model_gateway.py            # LLM推論層
├── requirements.txt            # Python依存関係
├── .env.example                # 環境変数テンプレート
├── .env                        # 環境変数（要作成）
├── PROJECT_README.md           # このファイル
├── spec/
│   ├── draft_spec.txt          # ドラフト仕様
│   └── master_spec.md          # マスター仕様書
└── examples/
    ├── example1.pdf            # サンプル請求書1
    ├── example2.pdf            # サンプル請求書2
    └── example3.pdf            # サンプル請求書3
```

### モジュール説明

#### app.py
- Streamlitベースのユーザーインターフェース
- ファイルアップロード、データ表示、グラフ表示を担当

#### doc_processing.py
- PDFからMarkdownへの変換
- データ抽出とDataFrame変換
- グラフ生成とデータ分析

#### model_gateway.py
- watsonx.ai APIとの連携
- LLM推論の実行
- プロンプトエンジニアリング

## トラブルシューティング

### よくある問題と解決策

#### 1. インポートエラー

**エラー**: `ModuleNotFoundError: No module named 'streamlit'`

**解決策**:
```bash
pip install -r requirements.txt
```

#### 2. API認証エラー

**エラー**: `ValueError: WATSONX_API_KEY環境変数が設定されていません`

**解決策**:
- `.env`ファイルが存在することを確認
- APIキーとプロジェクトIDが正しく設定されていることを確認
- `.env`ファイルがプロジェクトルートにあることを確認

#### 3. PDF処理エラー

**エラー**: `PDF変換エラー`

**解決策**:
- PDFファイルが破損していないか確認
- ファイルサイズが10MB以下であることを確認
- PDFが暗号化されていないことを確認

#### 4. LLM推論エラー

**エラー**: `LLM推論に失敗しました`

**解決策**:
- インターネット接続を確認
- watsonx.ai APIの利用制限を確認
- APIキーの有効期限を確認

#### 5. メモリエラー

**エラー**: `MemoryError`

**解決策**:
- 一度に処理するファイル数を減らす
- ファイルサイズの小さいPDFを使用
- Pythonプロセスを再起動

### デバッグモード

デバッグ情報を表示するには、`.env`ファイルで以下を設定：

```bash
DEBUG_MODE=true
```

### ログの確認

アプリケーションのログは標準出力に表示されます：

```bash
streamlit run app.py 2>&1 | tee app.log
```

## 開発

### テストの実行

```bash
# model_gateway.pyのテスト
python model_gateway.py

# doc_processing.pyのテスト
python doc_processing.py
```

### コーディング規約

- PEP 8準拠
- 型ヒントの使用
- Docstringの記述
- ログ出力の適切な使用

### 新機能の追加

1. 新しいブランチを作成
2. 機能を実装
3. テストを追加
4. プルリクエストを作成

## デプロイ

### ローカルコンテナ（Docker）

```bash
# イメージのビルド
docker build -t hotel-invoice-analyzer .

# コンテナの実行
docker run -p 8501:8501 --env-file .env hotel-invoice-analyzer
```

### IBM Cloud Code Engine

詳細なデプロイ手順は、プロジェクトの`Readme.md`を参照してください。

## セキュリティ

- APIキーは`.env`ファイルに保存し、Gitにコミットしない
- `.gitignore`に`.env`が含まれていることを確認
- 本番環境では環境変数またはシークレット管理サービスを使用

## パフォーマンス

- 平均処理時間: 1ファイルあたり10〜30秒
- 推奨ファイルサイズ: 5MB以下
- 同時処理可能ファイル数: 最大5ファイル

## ライセンス

MIT License

## サポート

問題が発生した場合は、以下を確認してください：

1. このREADMEのトラブルシューティングセクション
2. プロジェクトの`spec/master_spec.md`
3. IBM watsonx.aiのドキュメント

## 貢献

プルリクエストを歓迎します。大きな変更の場合は、まずissueを開いて変更内容を議論してください。

## 作成者

- IBM Bob AI Assistant
- 作成日: 2026-04-17

## 謝辞

- IBM watsonx.ai チーム
- Streamlit コミュニティ
- LangChain コミュニティ

---

**Happy Analyzing! 🎉**