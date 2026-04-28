"""
LLM推論層 - watsonx.ai REST API との連携を担当
"""

import json
import logging
import os
import time
from typing import Optional

import requests
from dotenv import load_dotenv

# 環境変数の読み込み
load_dotenv()

# ログ設定
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class ModelGateway:
    """watsonx.ai REST API との連携を管理するクラス"""

    def __init__(self):
        """環境変数から設定を読み込み"""
        self.url = os.getenv('WATSONX_URL', 'https://us-south.ml.cloud.ibm.com').rstrip('/')
        self.api_key = os.getenv('WATSONX_API_KEY')
        self.project_id = os.getenv('WATSONX_PROJECT_ID')
        self.model_name = os.getenv('WATSONX_MODEL_NAME', 'ibm/granite-13b-chat-v2')
        self._iam_token = None

        if not self.api_key:
            raise ValueError("WATSONX_API_KEY環境変数が設定されていません")
        if not self.project_id:
            raise ValueError("WATSONX_PROJECT_ID環境変数が設定されていません")

    def _get_iam_token(self) -> str:
        """IBM Cloud IAM アクセストークンを取得"""
        if self._iam_token:
            return self._iam_token

        response = requests.post(
            "https://iam.cloud.ibm.com/identity/token",
            headers={
                "Content-Type": "application/x-www-form-urlencoded",
                "Accept": "application/json",
            },
            data={
                "grant_type": "urn:ibm:params:oauth:grant-type:apikey",
                "apikey": self.api_key,
            },
            timeout=30,
        )
        response.raise_for_status()

        token_data = response.json()
        access_token = token_data.get("access_token")
        if not access_token:
            raise ValueError("IAMトークンの取得に失敗しました")

        self._iam_token = access_token
        logger.info("IAMトークン取得成功")
        return access_token

    def invoke_llm(
        self,
        prompt: str,
        system_prompt: Optional[str] = None,
        max_retries: int = 3
    ) -> str:
        """
        LLM推論を実行

        Args:
            prompt: ユーザープロンプト
            system_prompt: システムプロンプト（オプション）
            max_retries: 最大リトライ回数

        Returns:
            LLMからのレスポンステキスト
        """
        full_prompt = prompt
        if system_prompt:
            full_prompt = f"{system_prompt}\n\n{prompt}"

        payload = {
            "model_id": self.model_name,
            "project_id": self.project_id,
            "input": full_prompt,
            "parameters": {
                "decoding_method": "greedy",
                "max_new_tokens": 2000,
                "min_new_tokens": 1,
                "temperature": 0.1,
                "top_p": 0.9,
            },
        }

        endpoint = f"{self.url}/ml/v1/text/generation?version=2023-05-29"

        for attempt in range(max_retries):
            try:
                logger.info(f"LLM推論実行中... (試行 {attempt + 1}/{max_retries})")
                token = self._get_iam_token()

                response = requests.post(
                    endpoint,
                    headers={
                        "Authorization": f"Bearer {token}",
                        "Content-Type": "application/json",
                        "Accept": "application/json",
                    },
                    json=payload,
                    timeout=120,
                )
                response.raise_for_status()

                data = response.json()
                results = data.get("results", [])
                if not results:
                    raise ValueError("watsonx.ai から結果が返されませんでした")

                generated_text = results[0].get("generated_text", "").strip()
                if not generated_text:
                    raise ValueError("生成テキストが空です")

                logger.info("LLM推論成功")
                return generated_text

            except Exception as e:
                logger.warning(f"LLM推論エラー (試行 {attempt + 1}/{max_retries}): {e}")
                self._iam_token = None

                if attempt == max_retries - 1:
                    logger.error("最大リトライ回数に達しました")
                    raise

                time.sleep(2 ** attempt)

        raise RuntimeError("LLM推論に失敗しました")

    def extract_invoice_data(self, markdown_content: str) -> str:
        """
        請求書コンテンツからデータを抽出

        Args:
            markdown_content: 請求書テキスト

        Returns:
            JSON形式の抽出データ
        """
        system_prompt = """あなたはホテル請求書から情報を抽出する専門家です。
以下の請求書テキストから、正確に情報を抽出してください。

抽出する情報:
1. 日付（YYYY-MM-DD形式）
2. ホテル名
3. 経費カテゴリ（宿泊費、食事、通信費、その他サービス、税金のいずれか）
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

重要な注意事項:
- 日付は必ずYYYY-MM-DD形式で出力してください
- 金額は数値のみで、カンマや通貨記号は含めないでください
- カテゴリは必ず指定された5つのいずれかを使用してください
- JSON配列のみを出力し、他のテキストは含めないでください"""

        user_prompt = f"""以下の請求書から情報を抽出してください:

{markdown_content}

JSON形式で出力してください。"""

        try:
            response = self.invoke_llm(user_prompt, system_prompt)
            response = response.strip()

            import re
            json_blocks = re.findall(r'```json\s*(.*?)\s*```', response, re.DOTALL)

            if json_blocks:
                json_str = json_blocks[-1].strip()
            else:
                json_match = re.search(r'\[.*\]', response, re.DOTALL)
                if json_match:
                    json_str = json_match.group(0)
                else:
                    json_str = response
                    if json_str.startswith("```json"):
                        json_str = json_str[7:]
                    elif json_str.startswith("```"):
                        json_str = json_str[3:]
                    if json_str.endswith("```"):
                        json_str = json_str[:-3]
                    json_str = json_str.strip()

            json.loads(json_str)
            logger.info(f"JSON抽出成功: {len(json_str)}文字")
            return json_str

        except Exception as e:
            logger.error(f"データ抽出エラー: {e}")
            raise


def invoke_llm(prompt: str, system_prompt: Optional[str] = None) -> str:
    """
    LLM推論を実行する便利関数

    Args:
        prompt: ユーザープロンプト
        system_prompt: システムプロンプト（オプション）

    Returns:
        LLMからのレスポンステキスト
    """
    gateway = ModelGateway()
    return gateway.invoke_llm(prompt, system_prompt)


if __name__ == "__main__":
    try:
        gateway = ModelGateway()
        test_prompt = "こんにちは。あなたは正常に動作していますか？"
        response = gateway.invoke_llm(test_prompt)
        print("テスト成功!")
        print(f"レスポンス: {response}")

    except Exception as e:
        print(f"テスト失敗: {e}")

# Made with Bob
