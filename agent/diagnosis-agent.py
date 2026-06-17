#!/usr/bin/env python3

from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
import subprocess
import time

HOST = os.environ.get("DIAG_HOST", "127.0.0.1")
PORT = int(os.environ.get("DIAG_PORT", "18080"))
TOKEN = os.environ.get("DIAG_TOKEN")
MAX_OUTPUT_CHARS = int(os.environ.get("DIAG_MAX_OUTPUT_CHARS", "12000"))
TIMEOUT_SECONDS = int(os.environ.get("DIAG_TIMEOUT_SECONDS", "20"))

SCRIPTS = {
    "/diagnose/cpu": "/opt/server-monitor/scripts/check-cpu.sh",
    "/diagnose/ram": "/opt/server-monitor/scripts/check-ram.sh",
    "/diagnose/disk": "/opt/server-monitor/scripts/check-disk.sh",
}

class DiagnosisHandler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        print(
            "%s - %s"
            % (
                self.address_string(),
                format % args,
            )
        )

    def send_json(self, status_code, payload):
        body = json.dumps(payload, ensure_ascii=False, indent=2).encode("utf-8")

        self.send_response(status_code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def truncate_output(self, text):
        text = text.strip()

        if len(text) <= MAX_OUTPUT_CHARS:
            return text

        return (
            text[:MAX_OUTPUT_CHARS]
            + "\n...[truncated: output exceeded "
            + str(MAX_OUTPUT_CHARS)
            + " characters]"
        )

    def do_GET(self):
        if not TOKEN:
            self.send_json(
                500,
                {
                    "ok": False,
                    "error": "DIAG_TOKEN is not configured",
                },
            )
            return

        request_token = self.headers.get("X-Diag-Token")
        if request_token != TOKEN:
            self.send_json(
                401,
                {
                    "ok": False,
                    "error": "Unauthorized",
                },
            )
            return

        script_path = SCRIPTS.get(self.path)
        if not script_path:
            self.send_json(
                404,
                {
                    "ok": False,
                    "error": "Unknown diagnosis endpoint",
                    "available_endpoints": list(SCRIPTS.keys()),
                },
            )
            return

        if not os.path.isfile(script_path):
            self.send_json(
                500,
                {
                    "ok": False,
                    "error": "Diagnosis script not found",
                    "script": script_path,
                },
            )
            return

        if not os.access(script_path, os.X_OK):
            self.send_json(
                500,
                {
                    "ok": False,
                    "error": "Diagnosis script is not executable",
                    "script": script_path,
                },
            )
            return

        started_at = time.time()

        try:
            result = subprocess.run(
                [script_path],
                capture_output=True,
                text=True,
                timeout=TIMEOUT_SECONDS,
                check=False,
            )

            duration_ms = int((time.time() - started_at) * 1000)
            stdout = self.truncate_output(result.stdout)
            stderr = self.truncate_output(result.stderr)

            self.send_json(
                200 if result.returncode == 0 else 500,
                {
                    "ok": result.returncode == 0,
                    "endpoint": self.path,
                    "script": script_path,
                    "return_code": result.returncode,
                    "duration_ms": duration_ms,
                    "stdout": stdout,
                    "stderr": stderr,
                    "max_output_chars": MAX_OUTPUT_CHARS,
                },
            )

        except subprocess.TimeoutExpired:
            self.send_json(
                504,
                {
                    "ok": False,
                    "endpoint": self.path,
                    "script": script_path,
                    "error": "Diagnosis script timeout",
                    "timeout_seconds": TIMEOUT_SECONDS,
                },
            )


def main():
    if not TOKEN:
        print("ERROR: DIAG_TOKEN is required")
        raise SystemExit(1)

    server = HTTPServer((HOST, PORT), DiagnosisHandler)
    print(f"Diagnosis agent listening on http://{HOST}:{PORT}")
    print(f"Max output chars: {MAX_OUTPUT_CHARS}")
    server.serve_forever()


if __name__ == "__main__":
    main()
