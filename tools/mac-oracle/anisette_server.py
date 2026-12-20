import datetime
import hashlib
import http.server
import json
import os
import subprocess
import threading
import urllib.parse
import uuid

import anisette_v3

DIR = os.path.dirname(os.path.abspath(__file__))
BIN = os.path.join(DIR, "anisette")
LU = hashlib.sha256(b"wsm-default-user").hexdigest().upper()
DEV_ID = str(uuid.uuid5(uuid.NAMESPACE_DNS, "wsm-default")).upper()
SP_LOCK = threading.Lock()
SP_PROC = None

def sp_call(payload):
    global SP_PROC
    with SP_LOCK:
        if SP_PROC is None or SP_PROC.poll() is not None:
            SP_PROC = subprocess.Popen(
                [BIN, "--sp-daemon"],
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                text=True,
                bufsize=1,
            )
        SP_PROC.stdin.write(json.dumps(payload) + "\n")
        SP_PROC.stdin.flush()
        line = SP_PROC.stdout.readline()
        return json.loads(line) if line else {"ok": False, "err": "sp_daemon eof"}

class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", "0"))
        req = json.loads(self.rfile.read(n)) if n > 0 else {}
        if self.path.endswith("/absinthe"):
            # Pont AAAbsintheSigner : le device poste {"data": <base64>} et attend {"signature": <base64>}.
            # macOS 27 bloque l'XPC akd aux CLI non signés Apple -> backend = binaire 'absinthe' externe
            # (ex. tournant dans une VM macOS où akd répond). Sans binaire : 501 explicite.
            binabs = os.path.join(DIR, "absinthe")
            if os.path.exists(binabs):
                try:
                    out = subprocess.check_output([binabs], input=self.rfile.read(n) if n else b"{}")
                    res = json.loads(out)
                except Exception as e:
                    res = {"ok": False, "err": str(e)}
            else:
                res = {"ok": False, "err": "no absinthe backend (place an 'absinthe' binary next to anisette_server.py, e.g. from a macOS VM where akd answers)"}
            body = json.dumps(res).encode()
            self.send_response(200 if res.get("ok") else 501)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        if self.path.endswith("/sp_start"):
            req["cmd"] = "sp_start"
            res = sp_call(req)
        elif self.path.endswith("/sp_finish"):
            req["cmd"] = "sp_finish"
            res = sp_call(req)
        else:
            res = {"ok": False, "err": "unknown path"}
        body = json.dumps(res).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        qs = urllib.parse.parse_qs(parsed.query)
        d = _v3_headers()
        if "type" in qs and "dsid" in qs:
            try:
                t = int(qs["type"][0])
                dsid = int(qs["dsid"][0])
                if t == 2 and dsid > 0:
                    hr = sp_call({"cmd": "headers", "type": t, "dsid": dsid})
                    if hr.get("ok") and hr.get("headers"):
                        d.update(hr["headers"])
            except Exception as e:
                print("headers err:", e)
        md = d.get("X-Apple-I-MD") or d.get("X-Apple-MD")
        mdm = d.get("X-Apple-I-MD-M") or d.get("X-Apple-MD-M")
        if md:
            d["X-Apple-I-MD"] = md
            d["X-Apple-MD"] = md
        if mdm:
            d["X-Apple-I-MD-M"] = mdm
            d["X-Apple-MD-M"] = mdm
        d.setdefault("X-Apple-I-MD-RINFO", "17106176")
        d.setdefault("X-Apple-I-MD-LU", LU)
        d.setdefault("X-Mme-Device-Id", DEV_ID)
        d["X-MMe-Client-Info"] = os.environ.get(
            "HUSKY_CLIENT_INFO",
            "<iPhone17,3> <iPhone OS;27.2;25C123> <com.apple.AppStore/1.0 (com.apple.appstored/1.0)>",
        )
        d["X-Apple-I-Client-Time"] = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        body = json.dumps(d).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

_V3_STATE = {"state": None, "lock": threading.Lock()}

def _v3_headers():
    with _V3_STATE["lock"]:
        if _V3_STATE["state"] is None:
            _V3_STATE["state"] = anisette_v3.provision()
        try:
            return anisette_v3.get_headers(_V3_STATE["state"])
        except Exception:
            _V3_STATE["state"] = anisette_v3.provision()
            return anisette_v3.get_headers(_V3_STATE["state"])

if __name__ == "__main__":
    print("Serving macOS Anisette on http://127.0.0.1:6969/")
    http.server.ThreadingHTTPServer(("127.0.0.1", 6969), H).serve_forever()
