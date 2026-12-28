"""Uma IA de mentira, para a prova no simulador: a primeira empresa se cala, a segunda responde."""
import json, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

class IA(BaseHTTPRequestHandler):
    def do_POST(self):
        asked = json.loads(self.rfile.read(int(self.headers['content-length'])))
        said = json.dumps(asked['messages'][-1], ensure_ascii=False)
        print(self.path, asked['model'], flush=True)
        if 'silêncio' in said or asked['model'].startswith('gemini'):
            time.sleep(120)
            return
        words = json.dumps({'choices': [{'index': 0, 'delta': {'content': 'Por causa da luz do sol.'}, 'finish_reason': 'stop'}]})
        data = f'data: {words}\n\ndata: [DONE]\n\n'.encode()
        self.send_response(200)
        self.send_header('content-type', 'text/event-stream')
        self.send_header('content-length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

ThreadingHTTPServer(('localhost', 8123), IA).serve_forever()
