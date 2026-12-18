"""Android push bildirişi (Firebase Cloud Messaging, HTTP v1).

Telegram-a gedən hər elan bildirişinin surətini "elanlar" mövzusuna göndərir.
Tətbiq (Android) bu mövzuya yazılıb; bildirişə basanda elan tətbiqdə açılır.

Açar: Firebase service account JSON faylı, standart yer /etc/telefon-bot-fcm.json
(sahibi root, qrupu bot istifadəçisi, icazə 640). Fayl yoxdursa heç nə etmir.
Əlavə paket lazım deyil: JWT imzası sistemdəki `openssl` ilə qoyulur.

Yoxlamaq:  python3 fcm_push.py test
"""
from __future__ import annotations

import base64
import html
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.parse
import urllib.request

KEY_PATH = os.environ.get("FCM_KEY", "/etc/telefon-bot-fcm.json")
TOPIC = os.environ.get("FCM_TOPIC", "elanlar")
_cache: dict = {"token": None, "exp": 0.0}


def _b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def _access_token(sa: dict) -> str:
    if _cache["token"] and time.time() < _cache["exp"] - 120:
        return _cache["token"]
    now = int(time.time())
    head = _b64(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    claim = _b64(json.dumps({
        "iss": sa["client_email"],
        "scope": "https://www.googleapis.com/auth/firebase.messaging",
        "aud": sa.get("token_uri", "https://oauth2.googleapis.com/token"),
        "iat": now, "exp": now + 3600,
    }).encode())
    unsigned = f"{head}.{claim}".encode()
    with tempfile.NamedTemporaryFile("w", suffix=".pem") as kf:  # 0600
        kf.write(sa["private_key"])
        kf.flush()
        sig = subprocess.run(["openssl", "dgst", "-sha256", "-sign", kf.name],
                             input=unsigned, capture_output=True, check=True).stdout
    body = urllib.parse.urlencode({
        "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
        "assertion": f"{head}.{claim}.{_b64(sig)}",
    }).encode()
    with urllib.request.urlopen(sa.get("token_uri", "https://oauth2.googleapis.com/token"),
                                body, timeout=20) as r:
        tok = json.load(r)
    _cache.update(token=tok["access_token"], exp=now + int(tok.get("expires_in", 3600)))
    return _cache["token"]


def send(title: str, body: str, link: str | None = None) -> bool:
    """Bildiriş göndərir. Heç vaxt istisna atmır; uğurda True qaytarır."""
    if not os.path.exists(KEY_PATH):
        return False
    try:
        with open(KEY_PATH) as f:
            sa = json.load(f)
        msg = {"message": {
            "topic": TOPIC,
            "notification": {"title": title[:110] or "Telefon Flip", "body": body[:300]},
            "data": {"link": link or ""},
            "android": {"priority": "HIGH", "notification": {"sound": "default"}},
        }}
        req = urllib.request.Request(
            f"https://fcm.googleapis.com/v1/projects/{sa['project_id']}/messages:send",
            data=json.dumps(msg).encode(),
            headers={"Authorization": "Bearer " + _access_token(sa),
                     "Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=20) as r:
            r.read()
        return True
    except Exception as e:  # push Telegram-ı heç vaxt pozmamalıdır
        detail = ""
        if hasattr(e, "read"):
            try:
                detail = e.read().decode()[:300]
            except Exception:
                pass
        print(f"FCM xətası: {e} {detail}", file=sys.stderr)
        return False


_LINKS = [
    (re.compile(r"telefonflip://elan/(tapaz|lalafo)/(\d{1,12})"), None),
    (re.compile(r"/o\?s=(tapaz|lalafo)&(?:amp;)?id=(\d{1,12})"), None),
    (re.compile(r"tap\.az/elanlar/(?:[^\s\"'<>]*/)?(\d{1,12})"), "tapaz"),
    (re.compile(r"lalafo\.az/[^\s\"'<>]*?id-(\d{1,12})"), "lalafo"),
]


def find_link(blob: str) -> str | None:
    for rx, site in _LINKS:
        m = rx.search(blob)
        if m:
            s, i = (site, m.group(1)) if site else (m.group(1), m.group(2))
            return f"telefonflip://elan/{s}/{i}"
    return None


def _plain(text: str) -> list[str]:
    t = re.sub(r"<br\s*/?>", "\n", text or "")
    t = html.unescape(re.sub(r"<[^>]+>", "", t))
    return [ln.strip() for ln in t.splitlines() if ln.strip()]


def from_telegram(*args, **kwargs) -> bool:
    """tg_send(...) ilə eyni arqumentləri qəbul edir və surətini göndərir."""
    texts = [a for a in args if isinstance(a, str)]
    text = kwargs.get("text") or kwargs.get("caption") or (texts[0] if texts else "")
    lines = _plain(text)
    if not lines:
        return False
    blob = json.dumps([args, kwargs], default=str, ensure_ascii=False)
    title = lines[0]
    body = " · ".join(lines[1:4])
    return send(title, body, find_link(blob))


if __name__ == "__main__":
    if sys.argv[1:] == ["test"]:
        ok = send("Telefon Flip test", "Bu bildiriş serverdən gəldi ✅",
                  None)
        print("Göndərildi" if ok else f"Alınmadı (açar: {KEY_PATH})")
        sys.exit(0 if ok else 1)
    print(__doc__)
