#!/usr/bin/env python3
"""NOMADZ-0 house-LAN backend. Own code, Python stdlib only, SQLite.
No accounts, no cloud, no bill. Default bind 127.0.0.1; for house LAN set
NOMADZ_BIND=0.0.0.0 on the host PC only. Never port-forward this.
Endpoints: GET /health | POST /join {name} | GET /lobby
           PUT /save {name,slot,data} | GET /save?name=&slot=
"""
import json, os, re, sqlite3, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

DB = os.environ.get("NOMADZ_DB", os.path.join(os.path.dirname(__file__), "nomadz.db"))
BIND = os.environ.get("NOMADZ_BIND", "127.0.0.1")
PORT = int(os.environ.get("NOMADZ_PORT", "8765"))
NAME = re.compile(r"^[A-Za-z0-9_-]{1,24}$")

def db():
    c = sqlite3.connect(DB); c.row_factory = sqlite3.Row
    c.execute("CREATE TABLE IF NOT EXISTS players(name TEXT PRIMARY KEY, seen REAL)")
    c.execute("CREATE TABLE IF NOT EXISTS saves(name TEXT, slot TEXT, data TEXT, ts REAL, PRIMARY KEY(name,slot))")
    return c

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def out(self, code, obj):
        b = json.dumps(obj).encode()
        self.send_response(code); self.send_header("Content-Type","application/json")
        self.send_header("Content-Length",str(len(b))); self.end_headers(); self.wfile.write(b)
    def body(self):
        n = min(int(self.headers.get("Content-Length",0)), 262144)
        return json.loads(self.rfile.read(n) or b"{}")
    def do_GET(self):
        u = urlparse(self.path); q = parse_qs(u.query); c = db()
        if u.path == "/health": return self.out(200, {"ok":True,"service":"nomadz-backend","ts":time.time()})
        if u.path == "/lobby":
            rows = c.execute("SELECT name,seen FROM players WHERE seen>? ORDER BY name",(time.time()-120,)).fetchall()
            return self.out(200, {"players":[dict(r) for r in rows]})
        if u.path == "/save":
            name, slot = q.get("name",[""])[0], q.get("slot",["main"])[0]
            r = c.execute("SELECT data,ts FROM saves WHERE name=? AND slot=?",(name,slot)).fetchone()
            return self.out(200, {"found":bool(r), "data":json.loads(r["data"]) if r else None, "ts":r["ts"] if r else None})
        self.out(404, {"ok":False,"error":"not found"})
    def do_POST(self): self._write()
    def do_PUT(self): self._write()
    def _write(self):
        try: d = self.body()
        except Exception: return self.out(400, {"ok":False,"error":"bad json"})
        if self.path == "/llm":
            from nomadz_llm import ask
            return self.out(200, ask(str(d.get("prompt",""))[:8000],
                min(int(d.get("max_tokens",256)), 1024), d.get("system"), bool(d.get("fast"))))
        name = str(d.get("name",""))
        if not NAME.match(name): return self.out(400, {"ok":False,"error":"bad name"})
        c = db()
        if self.path == "/join":
            c.execute("INSERT INTO players VALUES(?,?) ON CONFLICT(name) DO UPDATE SET seen=excluded.seen",(name,time.time()))
            c.commit(); return self.out(200, {"ok":True,"name":name})
        if self.path == "/save":
            slot = str(d.get("slot","main"))[:24]
            c.execute("INSERT INTO saves VALUES(?,?,?,?) ON CONFLICT(name,slot) DO UPDATE SET data=excluded.data,ts=excluded.ts",
                      (name, slot, json.dumps(d.get("data",{})), time.time()))
            c.commit(); return self.out(200, {"ok":True,"name":name,"slot":slot})
        self.out(404, {"ok":False,"error":"not found"})

if __name__ == "__main__":
    db().close(); print(f"nomadz-backend on {BIND}:{PORT} db={DB}", flush=True)
    ThreadingHTTPServer((BIND, PORT), H).serve_forever()
