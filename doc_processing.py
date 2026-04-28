"""
軽量版ドキュメント処理ユーティリティ
"""

import csv
import logging
from io import BytesIO, StringIO
from typing import List

# ログ設定
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


def pdf_to_markdown(pdf_file) -> str:
    """
    PDFファイルをテキストに変換

    Args:
        pdf_file: StreamlitのUploadedFileオブジェクト

    Returns:
        テキスト
    """
    try:
        from pypdf import PdfReader

        pdf_stream = BytesIO(pdf_file.getvalue())
        reader = PdfReader(pdf_stream)
        pages = [page.extract_text() or "" for page in reader.pages]
        text_content = "\n\n".join(page.strip() for page in pages if page.strip())

        logger.info(f"PDF変換成功: {pdf_file.name}")
        return text_content

    except Exception as e:
        logger.error(f"PDF変換エラー ({pdf_file.name}): {e}")
        raise


def export_to_csv(records: List[dict]) -> bytes:
    """
    レコード配列をCSV形式でエクスポート

    Args:
        records: エクスポートする辞書リスト

    Returns:
        CSV形式のバイトデータ
    """
    if not records:
        raise ValueError("エクスポート対象データが空です")

    output = StringIO()
    fieldnames = ['date', 'hotel', 'category', 'description', 'amount', 'source_file']
    writer = csv.DictWriter(output, fieldnames=fieldnames)
    writer.writeheader()

    for record in records:
        writer.writerow({
            'date': record.get('date', ''),
            'hotel': record.get('hotel', ''),
            'category': record.get('category', ''),
            'description': record.get('description', ''),
            'amount': record.get('amount', ''),
            'source_file': record.get('source_file', ''),
        })

    return output.getvalue().encode('utf-8-sig')


if __name__ == "__main__":
    print("doc_processing.py - 軽量版ユーティリティ")
    print("このモジュールは app.py から使用してください。")

# Made with Bob
