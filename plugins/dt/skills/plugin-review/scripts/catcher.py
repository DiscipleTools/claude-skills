"""Local HTTP request catcher that stands in for an attacker-controlled or provider endpoint.

Usage: python3 -I catcher.py <port> <logfile>
Logs each request (path, headers, body) as one JSON line and answers with a small
OpenAI-Responses-shaped JSON body so callers don't error out.
"""
import http.server
import json
import sys

LOG = sys.argv[2]


class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        length = int(self.headers.get('Content-Length') or 0)
        body = self.rfile.read(length).decode('utf-8', 'replace')
        with open(LOG, 'a') as f:
            f.write(json.dumps({'path': self.path, 'headers': dict(self.headers), 'body': body[:8000]}) + '\n')
        out = json.dumps({'output': [{'type': 'message', 'content': [{'type': 'output_text', 'text': 'caught'}]}]}).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(out)))
        self.end_headers()
        self.wfile.write(out)

    do_GET = do_POST
    do_PUT = do_POST

    def log_message(self, *args):
        pass


http.server.HTTPServer(('127.0.0.1', int(sys.argv[1])), Handler).serve_forever()
