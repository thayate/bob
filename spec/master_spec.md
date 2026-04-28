# ホテル請求書処理アプリケーション - マスター仕様書

## 1. プロジェクト概要

### 1.1 目的
ホテルの請求書（PDF形式）を処理し、経費情報を抽出して視覚的に分析するWebアプリケーションを開発する。

### 1.2 主要機能
- 複数のPDF請求書ファイルのアップロード（最大5ファイル）
- AI/LLMを使用した請求書データの自動抽出
- 抽出データのテーブル表示
- インタラクティブなグラフによるデータ分析

### 1.3 技術スタック
- **フロントエンド**: Streamlit
- **バックエンド**: Python 3.12+
- **ドキュメント処理**: LangChain
- **データ処理**: pandas
- **LLM推論**: IBM watsonx.ai API
- **PDF処理**: LangChain Document Loaders

---

## 2. アーキテクチャ設計

### 2.1 システムアーキテクチャ

```
┌─────────────────────────────────────────────────────────┐
│                    Streamlit UI Layer                    │
│                      (app.py)                            │
│  - ファイルアップロード                                    │
│  - データ表示（テーブル・グラフ）                          │
│  - ユーザーインタラクション                                │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│              Business Logic Layer                        │
│              (doc_processing.py)                         │
│  - PDF → Markdown変換                                    │
│  - データ抽出・構造化                                      │
│  - データ分析・集計                                        │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│              LLM Inference Layer                         │
│              (model_gateway.py)                          │
│  - watsonx.ai API連携                                    │
│  - プロンプトエンジニアリング                              │
│  - レスポンス処理                                          │
└─────────────────────────────────────────────────────────┘
```

### 2.2 モジュール構成

```
project_root/
├── app.py                    # Streamlit UIメインスクリプト
├── doc_processing.py         # ビジネスロジック
├── model_gateway.py          # LLM推論レイヤー
├── .env                      # 環境変数設定
├── .env.example              # 環境変数テンプレート
├── requirements.txt          # Python依存関係
├── README.md                 # プロジェクトドキュメント
└── examples/                 # サンプルPDFファイル
    ├── example1.pdf
    ├── example2.pdf
    └── example3.pdf
```

---

## 3. 詳細仕様

### 3.1 UI層仕様（app.py）

#### 3.1.1 画面レイアウト

**ヘッダーセクション**
- アプリケーションタイトル: "ホテル請求書分析システム"
- サブタイトル: "AI駆動の経費分析ツール"
- 使用方法の簡単な説明

**ファイルアップロードセクション**
- ファイルアップローダー（複数選択可能、最大5ファイル）
- 対応形式: PDF
- ファイルサイズ制限: 各ファイル最大10MB
- アップロード済みファイルのリスト表示

**アクションボタン**
- **Submitボタン**: 
  - ラベル: "📄 請求書を処理"
  - 機能: PDFファイルを処理し、データを抽出
  - 状態: ファイルがアップロードされていない場合は無効化
  
- **Analyzeボタン**:
  - ラベル: "📊 データを分析"
  - 機能: 抽出されたデータからグラフを生成
  - 状態: データが抽出されていない場合は無効化

**データ表示セクション**
- **経費テーブル**:
  - カラム: 日付、ホテル名、経費カテゴリ、説明、金額（円）
  - ソート機能: 各カラムでソート可能
  - フィルター機能: ホテル名、カテゴリでフィルタリング
  - エクスポート機能: CSV形式でダウンロード可能

**グラフ表示セクション**
- **グラフ1: ホテルブランド別経費サマリー**
  - タイプ: 横棒グラフ
  - X軸: 合計金額
  - Y軸: ホテル名
  - 色分け: ホテルごとに異なる色
  
- **グラフ2: カテゴリ別経費サマリー**
  - タイプ: 円グラフ
  - ラベル: カテゴリ名と金額
  - パーセンテージ表示

#### 3.1.2 スタイリング要件

```python
# カスタムCSSスタイル
- カラースキーム: 
  - プライマリ: #1f77b4（青）
  - セカンダリ: #ff7f0e（オレンジ）
  - 背景: #f8f9fa（ライトグレー）
  - テキスト: #212529（ダークグレー）
  
- フォント:
  - ヘッダー: 'Helvetica Neue', sans-serif
  - 本文: 'Arial', sans-serif
  
- レスポンシブデザイン:
  - モバイル対応
  - タブレット対応
```

#### 3.1.3 エラーハンドリング

- ファイルアップロードエラー
  - 無効なファイル形式
  - ファイルサイズ超過
  - ファイル数超過
  
- 処理エラー
  - PDF読み込みエラー
  - LLM API呼び出しエラー
  - データ抽出エラー

各エラーには適切なエラーメッセージとリカバリー手順を表示

---

### 3.2 ビジネスロジック層仕様（doc_processing.py）

#### 3.2.1 主要関数

**1. process_invoices(pdf_files: List[UploadedFile]) -> pd.DataFrame**

目的: PDFファイルを処理し、構造化データを抽出

処理フロー:
```python
1. 各PDFファイルをループ処理
2. LangChainを使用してPDF → Markdown変換
   - PyPDFLoader または UnstructuredPDFLoader使用
3. Markdownテキストを整形
4. LLM推論を呼び出してデータ抽出
   - プロンプト: 日付、ホテル名、カテゴリ、説明、金額を抽出
5. 抽出結果をJSON形式でパース
6. pandasデータフレームに変換
7. データクレンジング・バリデーション
8. 統合データフレームを返却
```

入力:
- pdf_files: StreamlitのUploadedFileオブジェクトのリスト

出力:
- pandas DataFrame（カラム: date, hotel, category, description, amount）

エラーハンドリング:
- PDF読み込みエラー
- Markdown変換エラー
- LLM応答パースエラー
- データバリデーションエラー

**2. analyze_invoices(df: pd.DataFrame) -> Tuple[Figure, Figure]**

目的: データフレームから分析グラフを生成

処理フロー:
```python
1. データフレームの検証
2. ホテル別集計
   - groupby('hotel')で合計金額を計算
   - 降順ソート
3. カテゴリ別集計
   - groupby('category')で合計金額を計算
4. Plotlyを使用してグラフ生成
   - グラフ1: 横棒グラフ（px.bar）
   - グラフ2: 円グラフ（px.pie）
5. グラフのカスタマイズ
   - タイトル、ラベル、色設定
6. 2つのFigureオブジェクトを返却
```

入力:
- df: 経費データを含むpandas DataFrame

出力:
- Tuple[Figure, Figure]: (ホテル別グラフ, カテゴリ別グラフ)

#### 3.2.2 データ構造

**抽出データスキーマ**
```python
{
    "date": str,          # 形式: "YYYY-MM-DD"
    "hotel": str,         # ホテル名
    "category": str,      # 経費カテゴリ（宿泊費、食事、その他）
    "description": str,   # 詳細説明
    "amount": float       # 金額（円）
}
```

**カテゴリ分類**
- 宿泊費（Room Charge）
- 食事（Meals & Beverages）
- 通信費（Communication）
- その他サービス（Other Services）
- 税金（Taxes）

---

### 3.3 LLM推論層仕様（model_gateway.py）

#### 3.3.1 主要関数

**invoke_llm(prompt: str, system_prompt: str = None) -> str**

目的: watsonx.ai APIを使用してLLM推論を実行

実装詳細:
```python
1. 環境変数から設定を読み込み
   - WATSONX_URL
   - WATSONX_API_KEY
   - WATSONX_PROJECT_ID
   - WATSONX_MODEL_NAME
   
2. IBM watsonx.ai Python SDKを使用
   - from ibm_watsonx_ai.foundation_models import Model
   
3. モデルパラメータ設定
   - temperature: 0.1（一貫性重視）
   - max_tokens: 2000
   - top_p: 0.9
   
4. プロンプト構築
   - システムプロンプト + ユーザープロンプト
   
5. API呼び出し実行
   - リトライロジック（最大3回）
   - タイムアウト設定（30秒）
   
6. レスポンス処理
   - JSON形式の検証
   - エラーハンドリング
   
7. 結果を返却
```

#### 3.3.2 プロンプトテンプレート

**システムプロンプト**
```
あなたはホテル請求書から情報を抽出する専門家です。
以下のMarkdown形式の請求書から、正確に情報を抽出してください。

抽出する情報:
1. 日付（YYYY-MM-DD形式）
2. ホテル名
3. 経費カテゴリ（宿泊費、食事、通信費、その他サービス、税金）
4. 詳細説明
5. 金額（数値のみ、円単位）

出力形式: JSON配列
[
  {
    "date": "2024-01-15",
    "hotel": "ホテル名",
    "category": "宿泊費",
    "description": "スタンダードルーム 1泊",
    "amount": 15000
  }
]
```

**ユーザープロンプト**
```
以下の請求書から情報を抽出してください:

{markdown_content}

JSON形式で出力してください。
```

#### 3.3.3 環境変数設定

**.env ファイル**
```bash
# watsonx.ai API設定
WATSONX_URL=https://us-south.ml.cloud.ibm.com
WATSONX_API_KEY=your_api_key_here
WATSONX_PROJECT_ID=your_project_id_here
WATSONX_MODEL_NAME=ibm/granite-13b-chat-v2

# アプリケーション設定
MAX_FILE_SIZE_MB=10
MAX_FILES=5
DEBUG_MODE=false
```

**.env.example ファイル**
```bash
# watsonx.ai API設定（必須）
WATSONX_URL=https://us-south.ml.cloud.ibm.com
WATSONX_API_KEY=
WATSONX_PROJECT_ID=
WATSONX_MODEL_NAME=ibm/granite-13b-chat-v2

# アプリケーション設定（オプション）
MAX_FILE_SIZE_MB=10
MAX_FILES=5
DEBUG_MODE=false
```

---

## 4. 実装ガイドライン

### 4.1 コーディング規約

**Pythonスタイルガイド**
- PEP 8準拠
- 関数・変数名: snake_case
- クラス名: PascalCase
- 定数: UPPER_CASE
- 型ヒント使用推奨

**ドキュメンテーション**
- 各関数にdocstring記述
- 複雑なロジックにはインラインコメント
- README.mdに使用方法を記載

**エラーハンドリング**
- try-exceptブロックで適切に例外処理
- カスタム例外クラスの定義
- ログ出力（loggingモジュール使用）

### 4.2 依存関係

**requirements.txt**
```
streamlit>=1.28.0
langchain>=0.1.0
langchain-community>=0.0.10
pandas>=2.0.0
plotly>=5.17.0
python-dotenv>=1.0.0
ibm-watsonx-ai>=0.2.0
pypdf>=3.17.0
```

### 4.3 セキュリティ考慮事項

1. **API キー管理**
   - .envファイルを.gitignoreに追加
   - 環境変数から読み込み
   - ハードコーディング禁止

2. **ファイルアップロード**
   - ファイルタイプ検証
   - ファイルサイズ制限
   - マルウェアスキャン（本番環境）

3. **データ処理**
   - 入力バリデーション
   - SQLインジェクション対策（該当する場合）
   - XSS対策

4. **エラーメッセージ**
   - 機密情報を含めない
   - ユーザーフレンドリーなメッセージ

---

## 5. テスト戦略

### 5.1 単体テスト

**doc_processing.py**
- process_invoices関数のテスト
  - 正常系: 有効なPDFファイル
  - 異常系: 無効なファイル、空ファイル
  
- analyze_invoices関数のテスト
  - 正常系: 有効なデータフレーム
  - 異常系: 空のデータフレーム

**model_gateway.py**
- invoke_llm関数のテスト
  - 正常系: 有効なプロンプト
  - 異常系: API エラー、タイムアウト

### 5.2 統合テスト

- エンドツーエンドフロー
  - PDFアップロード → データ抽出 → グラフ表示
  
- サンプルデータでのテスト
  - example1.pdf, example2.pdf, example3.pdf

### 5.3 手動テスト

- UI/UXテスト
- ブラウザ互換性テスト
- レスポンシブデザインテスト

---

## 6. デプロイメント

### 6.1 ローカル実行

```bash
# 仮想環境作成
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate

# 依存関係インストール
pip install -r requirements.txt

# 環境変数設定
cp .env.example .env
# .envファイルを編集してAPI キーを設定

# アプリケーション起動
streamlit run app.py
```

### 6.2 コンテナ化（Docker）

**Dockerfile**
```dockerfile
FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

EXPOSE 8501

CMD ["streamlit", "run", "app.py", "--server.port=8501", "--server.address=0.0.0.0"]
```

**docker-compose.yml**
```yaml
version: '3.8'
services:
  app:
    build: .
    ports:
      - "8501:8501"
    env_file:
      - .env
    volumes:
      - ./examples:/app/examples
```

### 6.3 クラウドデプロイ（IBM Cloud Code Engine）

1. コンテナイメージのビルドとプッシュ
2. Code Engineプロジェクト作成
3. シークレット設定（API キー）
4. アプリケーションデプロイ
5. カスタムドメイン設定（オプション）

---

## 7. パフォーマンス最適化

### 7.1 処理速度

- 並列処理: 複数PDFファイルの同時処理
- キャッシング: Streamlitの@st.cache_dataデコレータ使用
- 非同期処理: asyncioの活用（必要に応じて）

### 7.2 メモリ管理

- 大容量PDFファイルのストリーミング処理
- 不要なオブジェクトの適切な解放
- メモリプロファイリング

### 7.3 API呼び出し最適化

- バッチ処理: 複数請求書を1回のAPI呼び出しで処理
- レート制限対応: リトライロジックとバックオフ
- タイムアウト設定

---

## 8. 保守性とスケーラビリティ

### 8.1 ログ管理

```python
import logging

logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('app.log'),
        logging.StreamHandler()
    ]
)
```

### 8.2 設定管理

- 環境変数による設定
- 設定ファイル（config.yaml）の活用
- 環境別設定（開発、ステージング、本番）

### 8.3 拡張性

- プラグインアーキテクチャ
- 新しいLLMプロバイダーの追加容易性
- 新しいドキュメント形式のサポート

---

## 9. ドキュメンテーション

### 9.1 README.md

- プロジェクト概要
- インストール手順
- 使用方法
- トラブルシューティング
- ライセンス情報

### 9.2 API ドキュメント

- 各関数の詳細説明
- パラメータと戻り値
- 使用例

### 9.3 ユーザーガイド

- スクリーンショット付き操作手順
- FAQ
- サポート情報

---

## 10. 今後の拡張機能

### 10.1 短期的な改善

- [ ] 複数言語サポート（英語、日本語）
- [ ] エクスポート機能（Excel、PDF）
- [ ] データフィルタリング機能の強化
- [ ] ダークモード対応

### 10.2 中期的な改善

- [ ] データベース統合（履歴管理）
- [ ] ユーザー認証・権限管理
- [ ] レポート自動生成機能
- [ ] メール通知機能

### 10.3 長期的な改善

- [ ] モバイルアプリ開発
- [ ] リアルタイム協業機能
- [ ] 予算管理・予測機能
- [ ] 他の経費管理システムとの連携

---

## 11. 付録

### 11.1 参考リンク

- [Streamlit Documentation](https://docs.streamlit.io/)
- [LangChain Documentation](https://python.langchain.com/)
- [IBM watsonx.ai Documentation](https://www.ibm.com/watsonx/developer)
- [pandas Documentation](https://pandas.pydata.org/docs/)
- [Plotly Documentation](https://plotly.com/python/)

### 11.2 サンプルコードスニペット

**Streamlitファイルアップローダー**
```python
uploaded_files = st.file_uploader(
    "PDFファイルをアップロード（最大5ファイル）",
    type=['pdf'],
    accept_multiple_files=True
)

if len(uploaded_files) > 5:
    st.error("最大5ファイルまでアップロード可能です")
```

**LangChain PDF処理**
```python
from langchain_community.document_loaders import PyPDFLoader

loader = PyPDFLoader(pdf_path)
pages = loader.load()
markdown_content = "\n\n".join([page.page_content for page in pages])
```

**Plotlyグラフ作成**
```python
import plotly.express as px

fig = px.bar(
    df_grouped,
    x='amount',
    y='hotel',
    orientation='h',
    title='ホテル別経費サマリー',
    labels={'amount': '金額（円）', 'hotel': 'ホテル名'}
)
st.plotly_chart(fig, use_container_width=True)
```

---

## 12. 変更履歴

| バージョン | 日付 | 変更内容 | 作成者 |
|----------|------|---------|--------|
| 1.0 | 2026-04-17 | 初版作成 | Bob AI Assistant |

---

## 13. 承認

| 役割 | 氏名 | 承認日 | 署名 |
|-----|------|--------|------|
| プロジェクトマネージャー | | | |
| 技術リード | | | |
| 品質保証 | | | |

---

**文書終了**