#!/usr/bin/env python3
"""fake-trmnl.py: a stand-in for a TRMNL webhook, for test ships.

usage: fake-trmnl.py <port> <dir>

Listens on 127.0.0.1:<port>. Each POST's body is written to
<dir>/post-NNNN.json, and one line goes to stdout: the time, the path,
the size and the answer. The answer is 200, or 422 when the body is over
5,000 bytes, as TRMNL refuses a payload over its limit. Point a test
ship's settings.json webhook at http://localhost:<port>/<anything>.
"""
import datetime, http.server, os, sys

LIMIT = 5000


class Hook(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get('content-length') or 0))
        n = len([f for f in os.listdir(OUT) if f.startswith('post-')]) + 1
        with open(os.path.join(OUT, 'post-%04d.json' % n), 'wb') as f:
            f.write(body)
        status = 422 if len(body) > LIMIT else 200
        now = datetime.datetime.now().isoformat(timespec='milliseconds')
        print('%s POST %s %d bytes -> %d (post-%04d.json)' % (now, self.path, len(body), status, n), flush=True)
        reply = b'{"message":"ok"}' if status == 200 else b'{"error":"over 5 KB"}'
        self.send_response(status)
        self.send_header('content-type', 'application/json')
        self.send_header('content-length', str(len(reply)))
        self.end_headers()
        self.wfile.write(reply)

    def log_message(self, *args):
        pass


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    PORT, OUT = int(sys.argv[1]), sys.argv[2]
    os.makedirs(OUT, exist_ok=True)
    print('fake-trmnl: listening on 127.0.0.1:%d, writing to %s' % (PORT, OUT), flush=True)
    http.server.ThreadingHTTPServer(('127.0.0.1', PORT), Hook).serve_forever()
