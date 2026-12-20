# anisette_v3.py — client anisette-v3 (provisionnement logiciel) pour l'oracle husky.
# S'appuie sur un serveur anisette-v3 (ex. ani.sidestore.io, ou self-host dadoum/anisette-v3-server).
# Fournit les headers X-Apple-I-MD / X-Apple-I-MD-M (+ X-Apple-AMD via adi_pb).
import base64
import datetime
import json
import plistlib
import random
import uuid

import requests
import websocket

ANISETTE_SERVER_WS = "wss://ani.sidestore.io/v3/provisioning_session"
ANISETTE_SERVER_HEADERS = "https://ani.sidestore.io/v3/get_headers"
GSA_LOOKUP = "https://gsa.apple.com/grandslam/GsService2/lookup"

ANISETTE_USER_AGENT = "akd/1.0 CFNetwork/978.0.7 Darwin/18.7.0"
ANISETTE_CLIENT_INFO = "<MacBookPro18,3> <Mac OS X;13.4.1;22F8> <com.apple.AOSKit/282 (com.apple.dt.Xcode/3594.4.19)>"

HEADERS = {
    "User-Agent": ANISETTE_USER_AGENT,
    "X-Apple-Baa-E": "-10000",
    "X-Apple-I-MD-LU": "0",
    "X-Mme-Device-Id": str(uuid.uuid4()).upper(),
    "X-Apple-Baa-Avail": "2",
    "X-Mme-Client-Info": ANISETTE_CLIENT_INFO,
    "X-Apple-I-Client-Time": datetime.datetime.utcnow().replace(microsecond=0).isoformat() + "Z",
    "Accept-Language": "en-US,en;q=0.9",
    "X-Apple-Client-App-Name": "akd",
    "Accept": "*/*",
    "Content-Type": "application/x-www-form-urlencoded",
    "X-Apple-Baa-UE": "AKAuthenticationError:-7066|com.apple.devicecheck.error.baa:-10000",
    "X-Apple-Host-Baa-E": "-7066",
}


def _gsa_url_bag():
    r = requests.get(
        GSA_LOOKUP,
        verify=False,
        headers={
            "X-Mme-Client-Info": "<MacBookPro18,3> <Mac OS X;13.4.1;22F8> <com.apple.AOSKit/282 (com.apple.dt.Xcode/3594.4.19)>",
            "User-Agent": "Xcode",
        },
    )
    requests.packages.urllib3.disable_warnings()
    return plistlib.loads(r.content)


def _start_provisioning():
    body = plistlib.dumps({"Header": {}, "Request": {}})
    r = requests.post(_gsa_url_bag()["urls"]["midStartProvisioning"], verify=False, data=body, headers=HEADERS)
    return plistlib.loads(r.content)["Response"]["spim"]


def _end_provisioning(cpim):
    body = plistlib.dumps({"Header": {}, "Request": {"cpim": cpim}})
    r = requests.post(_gsa_url_bag()["urls"]["midFinishProvisioning"], verify=False, data=body, headers=HEADERS)
    b = plistlib.loads(r.content)
    return b["Response"]["ptm"], b["Response"]["tk"], b["Response"]["X-Apple-I-MD-RINFO"]


def provision():
    """Provisionnement anisette-v3 -> dict avec adi_pb, identifier, rinfo."""
    identifier = base64.b64encode(random.randbytes(16)).decode()
    state = {"identifier": identifier}
    ws = websocket.create_connection(ANISETTE_SERVER_WS, suppress_origin=True)
    try:
        spim = _start_provisioning()
        while True:
            message = json.loads(ws.recv())
            result = message.get("result")
            if result == "GiveIdentifier":
                ws.send(json.dumps({"identifier": identifier}))
            elif result == "GiveStartProvisioningData":
                ws.send(json.dumps({"spim": spim}))
            elif result == "GiveEndProvisioningData":
                ptm, tk, rinfo = _end_provisioning(message["cpim"])
                state["rinfo"] = rinfo
                ws.send(json.dumps({"ptm": ptm, "tk": tk}))
            elif result == "ProvisioningSuccess":
                state["adi_pb"] = message["adi_pb"]
                break
            elif result == "Timeout":
                raise RuntimeError("anisette-v3 provisioning timeout")
    finally:
        ws.close()
    return state


def get_headers(state):
    """Headers X-Apple-I-MD / X-Apple-I-MD-M pour une identité provisionnée."""
    r = requests.post(
        ANISETTE_SERVER_HEADERS,
        verify=False,
        json={"adi_pb": state["adi_pb"], "identifier": state["identifier"]},
    )
    j = r.json()
    return {
        "X-Apple-I-MD": j["X-Apple-I-MD"],
        "X-Apple-I-MD-M": j["X-Apple-I-MD-M"],
        "X-Apple-I-MD-RINFO": state.get("rinfo", "17106176"),
        "X-Apple-AMD": state["adi_pb"],
    }


if __name__ == "__main__":
    print("provisionnement anisette-v3 (peut prendre ~30 s)...")
    st = provision()
    print("adi_pb reçu:", st["adi_pb"][:40], "...")
    h = get_headers(st)
    for k, v in h.items():
        print(k, "=", (v[:60] + "...") if isinstance(v, str) and len(v) > 60 else v)
