"""
ホテル請求書分析システム - 軽量 Web アプリ
"""

import cgi
import html
import json
import os
from http.server import BaseHTTPRequestHandler, HTTPServer

from doc_processing import export_to_csv, pdf_to_markdown
from model_gateway import ModelGateway

HOST = "0.0.0.0"
PORT = int(os.getenv("PORT", "8501"))


def render_page(message="", results=None, error="", csv_text=""):
    """HTMLページを生成"""
    results = results or []

    result_sections = ""
    if results:
        items = []
        for index, record in enumerate(results, start=1):
            pretty_json = html.escape(json.dumps(record, ensure_ascii=False, indent=2))
            items.append(
                f"""
                <details>
                  <summary>レコード {index}: {html.escape(str(record.get('hotel', 'ホテル名未設定')))}</summary>
                  <pre>{pretty_json}</pre>
                </details>
                """
            )
        result_sections = f"""
        <section>
          <h2>抽出結果</h2>
          {''.join(items)}
        </section>
        """

    csv_section = ""
    if csv_text:
        csv_section = f"""
        <section>
          <h2>CSV</h2>
          <textarea readonly>{html.escape(csv_text)}</textarea>
        </section>
        """

    status_html = ""
    if message:
        status_html = f'<div class="message success">{html.escape(message)}</div>'
    if error:
        status_html += f'<div class="message error">{html.escape(error)}</div>'

    return f"""<!doctype html>
<html lang="ja">
<head>
  <meta charset="utf-8">
  <title>ホテル請求書分析システム</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    body {{
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
      background: #f5f7fb;
      color: #1f2937;
      margin: 0;
      padding: 24px;
    }}
    .container {{
      max-width: 860px;
      margin: 0 auto;
      background: #fff;
      border-radius: 12px;
      padding: 24px;
      box-shadow: 0 8px 24px rgba(0,0,0,0.08);
    }}
    h1 {{
      margin-top: 0;
      color: #1d4ed8;
    }}
    .lead {{
      color: #4b5563;
      margin-bottom: 24px;
    }}
    .message {{
      padding: 12px 16px;
      border-radius: 8px;
      margin-bottom: 16px;
    }}
    .success {{
      background: #dcfce7;
      color: #166534;
    }}
    .error {{
      background: #fee2e2;
      color: #991b1b;
    }}
    form {{
      border: 1px solid #e5e7eb;
      border-radius: 10px;
      padding: 16px;
      margin-bottom: 24px;
      background: #f9fafb;
    }}
    input[type="file"] {{
      margin-bottom: 12px;
      display: block;
    }}
    button {{
      background: #2563eb;
      color: white;
      border: none;
      border-radius: 8px;
      padding: 10px 16px;
      cursor: pointer;
      font-size: 14px;
    }}
    button:hover {{
      background: #1d4ed8;
    }}
    details {{
      margin-bottom: 12px;
      border: 1px solid #e5e7eb;
      border-radius: 8px;
      padding: 10px 12px;
      background: #fff;
    }}
    pre {{
      white-space: pre-wrap;
      word-break: break-word;
      background: #111827;
      color: #f9fafb;
      padding: 12px;
      border-radius: 8px;
      overflow-x: auto;
    }}
    textarea {{
      width: 100%;
      min-height: 220px;
      border-radius: 8px;
      border: 1px solid #d1d5db;
      padding: 12px;
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: 13px;
    }}
    .help {{
      font-size: 13px;
      color: #6b7280;
      margin-top: 8px;
    }}
  </style>
</head>
<body>
  <div class="container">
    <h1>🏨 ホテル請求書分析システム</h1>
    <p class="lead">軽量版: PDF アップロード → watsonx.ai 抽出 → JSON / CSV 確認</p>
    {status_html}
    <form method="post" enctype="multipart/form-data">
      <label for="pdf_files"><strong>PDFファイルを選択</strong></label>
      <input id="pdf_files" type="file" name="pdf_files" accept=".pdf" multiple required>
      <button type="submit">請求書を処理</button>
      <div class="help">最大ファイル数やサイズ制限は環境変数設定に従います。</div>
    </form>
    {result_sections}
    {csv_section}
  </div>
</body>
</html>
"""


def normalize_records(raw_data, source_file):
    """JSONレスポンスを表示用レコードに正規化"""
    if isinstance(raw_data, dict):
        raw_data = [raw_data]

    if not isinstance(raw_data, list):
        return []

    normalized = []
    for item in raw_data:
        if not isinstance(item, dict):
            continue

        normalized.append({
            "date": item.get("date", ""),
            "hotel": item.get("hotel", ""),
            "category": item.get("category", ""),
            "description": item.get("description", ""),
            "amount": item.get("amount", ""),
            "source_file": source_file,
        })

    return normalized


class AppHandler(BaseHTTPRequestHandler):
    """シンプルなHTTPハンドラー"""

    def _send_html(self, content, status=200):
        body = content.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self._send_html(render_page())

    def do_POST(self):
        try:
            form = cgi.FieldStorage(
                fp=self.rfile,
                headers=self.headers,
                environ={
                    "REQUEST_METHOD": "POST",
                    "CONTENT_TYPE": self.headers.get("Content-Type", ""),
                },
            )

            file_items = form["pdf_files"] if "pdf_files" in form else None
            if not file_items:
                self._send_html(render_page(error="PDFファイルを選択してください"), status=400)
                return

            if not isinstance(file_items, list):
                file_items = [file_items]

            max_files = int(os.getenv("MAX_FILES", "5"))
            max_size_mb = int(os.getenv("MAX_FILE_SIZE_MB", "10"))
            max_size_bytes = max_size_mb * 1024 * 1024

            if len(file_items) > max_files:
                self._send_html(render_page(error=f"最大 {max_files} ファイルまでアップロード可能です"), status=400)
                return

            gateway = ModelGateway()
            all_records = []

            for item in file_items:
                file_bytes = item.file.read()
                if len(file_bytes) > max_size_bytes:
                    self._send_html(
                        render_page(error=f"{item.filename} のサイズが {max_size_mb}MB を超えています"),
                        status=400,
                    )
                    return

                uploaded_file = type(
                    "UploadedFile",
                    (),
                    {
                        "name": item.filename,
                        "getvalue": lambda data=file_bytes: data,
                    },
                )()

                markdown_content = pdf_to_markdown(uploaded_file)
                json_response = gateway.extract_invoice_data(markdown_content)
                parsed = json.loads(json_response)
                all_records.extend(normalize_records(parsed, item.filename))

            if not all_records:
                self._send_html(render_page(error="有効なデータを抽出できませんでした"), status=400)
                return

            csv_bytes = export_to_csv(all_records)
            csv_text = csv_bytes.decode("utf-8-sig")
            self._send_html(
                render_page(
                    message=f"{len(all_records)}件のデータを抽出しました",
                    results=all_records,
                    csv_text=csv_text,
                )
            )

        except Exception as e:
            self._send_html(render_page(error=f"処理中にエラーが発生しました: {e}"), status=500)

    def log_message(self, format, *args):
        return


def main():
    server = HTTPServer((HOST, PORT), AppHandler)
    print(f"Server running on http://{HOST}:{PORT}")
    server.serve_forever()


if __name__ == "__main__":
    main()

# Made with Bob
