#!/usr/bin/env python3
"""
Telefon Flip — bazar kəşfiyyatı botu.

tap.az və lalafo-dakı iPhone elanlarını izləyir, SQLite bazasında yadda saxlayır və
heç bir alıcının görmədiyi siqnalları hesablayır:

  • Real satış qiyməti — elanlar yox olanda son qiyməti (satılıb və ya silinib)
  • Satılma sürəti     — elan neçə günə yox olur; ucuz elanlar neçə saata gedir
  • Elanın tarixçəsi   — neçə gündür satılmır, qiyməti neçə dəfə endirilib
  • Şəkil izi          — eyni şəkillər başqa/köhnə elanda istifadə olunubmu
  • Satıcı             — eyni satıcının neçə aktiv iPhone elanı var (alverçi?)

Nəticə market.json kimi GitHub-a (ayrıca "data" budağına) yazılır, tətbiq oradan oxuyur.
İstəsən, ucuz yeni elanları siqnallarla Telegram-a da göndərir.

Quraşdırma (bots/README.md-də ətraflı):
  pip install requests pillow
  set GH_TOKEN=github_pat_...        # repo "Contents: Read and write"
  set TG_TOKEN=... & set TG_CHAT=...  # istəyə görə
  python market_bot.py --loop 120
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import os
import re
import sqlite3
import statistics
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import requests

try:
    from PIL import Image  # şəkil izi üçün (istəyə görə)
except ImportError:  # pragma: no cover
    Image = None

HERE = Path(__file__).resolve().parent
DB_PATH = HERE / "market.db"

UA = ("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 "
      "(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1")

QUICK_PAGES = 3          # hər dövrdə ən təzə səhifələr
FULL_EVERY_H = 6         # tam skan (yox olanları tapmaq üçün)
FULL_MAX_PAGES = 150     # tam skanda maksimum səhifə (tap.az)
LALAFO_FULL_MAX = 400    # lalafo-da elan daha çoxdur
PUBLISH_EVERY_MIN = 15   # market.json neçə dəqiqədən bir yazılsın
SOLD_WINDOW_DAYS = 45    # satış statistikası üçün pəncərə
PHASH_DIST = 6           # şəkil oxşarlığı (64 bitdən fərqli bit sayı)
MIN_PRICE = 150

session = requests.Session()
session.headers.update({"user-agent": UA})


def now() -> int:
    return int(time.time())


def log(*a) -> None:
    print(datetime.now().strftime("%H:%M:%S"), *a, flush=True)


# ───────────────────────── Model tanıma (tətbiqdəki parseModel ilə eyni) ─────────────────────────

_MODEL_RE = re.compile(r"i\s?phone\s*(\d{2}|air)\s*(pro\s*max|pro|plus|mini|max|air|e)?", re.I)
_STORAGE_RE = re.compile(r"(\d{2,4})\s*(gb|tb)", re.I)


def parse_model(title: str) -> str | None:
    t = title.replace(",", " ")
    m = _MODEL_RE.search(t)
    if not m:
        return None
    gen = m.group(1)
    variant = re.sub(r"\s+", " ", (m.group(2) or "").lower())
    if gen.lower() == "air":
        gen, variant = "Air", "Air"
    else:
        variant = {"pro max": "Pro Max", "promax": "Pro Max", "pro": "Pro", "plus": "Plus", "max": "Plus",
                   "mini": "mini", "air": "Air", "e": "e"}.get(variant, "")
        if variant == "Air":
            gen = "Air"
    s = _STORAGE_RE.search(t)
    storage = f"{s.group(1)}{s.group(2).upper()}" if s else ""
    if gen == "Air":
        return f"iPhone Air {storage}".strip()
    v = f" {variant}" if variant else ""
    return f"iPhone {gen}{v} {storage}".strip()


# ───────────────────────── Mənbələr ─────────────────────────

TAPAZ_Q = """
query GetAdSearch($keywords: String, $first: Int, $after: String, $source: SourceEnum!, $filters: AdFilterInput) {
  adSearch(keywords: $keywords, source: $source, filters: $filters) {
    ads(first: $first, after: $after) {
      nodes { id title price updatedAt region path kinds legacyResourceId shop { id } photo { url } }
      pageInfo { endCursor hasNextPage }
    }
  }
}"""


def tapaz_scan(max_pages: int) -> tuple[list[dict], bool]:
    """(elanlar, sona çatdımı). Yalnız şəxsi satıcılar, Telefonlar → Apple iPhone."""
    out, after, complete = [], None, False
    for _ in range(max_pages):
        body = {
            "operationName": "GetAdSearch",
            "query": TAPAZ_Q,
            "variables": {
                "first": 50,
                **({"after": after} if after else {}),
                "source": "DESKTOP",
                "filters": {
                    "categoryId": "Z2lkOi8vdGFwL0NhdGVnb3J5LzYxOQ",
                    "price": {"from": None, "to": None},
                    "regionId": None,
                    "isShop": False,
                    "propertyOptions": {"collection": [{"legacyId": 749, "value": "3855"}],
                                        "boolean": [], "range": [], "string": []},
                },
            },
        }
        r = session.post("https://tap.az/graphql", json=body, timeout=30, headers={
            "accept": "*/*", "origin": "https://tap.az",
            "referer": "https://tap.az/elanlar/elektronika/telefonlar"})
        r.raise_for_status()
        ads = ((r.json().get("data") or {}).get("adSearch") or {}).get("ads")
        if ads is None:
            raise RuntimeError("tap.az: boş cavab")
        for a in ads.get("nodes") or []:
            out.append({
                "uid": f"tapaz:{a.get('legacyResourceId')}",
                "title": a.get("title") or "",
                "price": round(a.get("price") or 0),
                "url": f"https://tap.az{a.get('path') or ''}",
                "city": a.get("region") or "",
                "thumb": (a.get("photo") or {}).get("url"),
                "seller": f"shop:{a['shop']['id']}" if a.get("shop") else None,
                "is_shop": a.get("shop") is not None,
            })
        pi = ads.get("pageInfo") or {}
        if not pi.get("hasNextPage"):
            complete = True
            break
        after = pi.get("endCursor")
        if max_pages > QUICK_PAGES and len(out) % 2500 < 50:
            log(f"tapaz: ... {len(out)} elan oxundu")
        time.sleep(1.5)
    return out, complete


def lalafo_scan(max_pages: int) -> tuple[list[dict], bool]:
    out, complete = [], False
    if max_pages > QUICK_PAGES:
        max_pages = max(max_pages, LALAFO_FULL_MAX)
    seen: set[str] = set()
    total = None
    headers = {"device": "pc", "country-id": "13", "language": "az_AZ", "accept": "application/json"}
    for p in range(1, max_pages + 1):
        r = session.get("https://lalafo.az/api/search/v3/feed/search", timeout=30, headers=headers, params={
            "expand": "url", "page": p, "per-page": 50, "category_id": 1361, "sort_by": "newest"})
        r.raise_for_status()
        js = r.json()
        items = js.get("items") or []
        meta = js.get("_meta") or {}
        if meta.get("totalCount"):
            total = int(meta["totalCount"])
        if not items:
            # boş səhifə: real son yalnız toplananlar ümumi saya yaxındırsa
            complete = total is None or len(seen) >= total * 0.95
            break
        fresh = 0
        for i in items:
            uid = f"lalafo:{i.get('id')}"
            if uid in seen:
                continue
            seen.add(uid)
            fresh += 1
            imgs = []
            for im in i.get("images") or []:
                u = (im.get("thumbnail_url") or im.get("url") or im.get("original_url")) if isinstance(im, dict) else im
                if isinstance(u, str) and u:
                    imgs.append(u)
            user = i.get("user") or {}
            path = str(i.get("url") or f"/ads/id-{i.get('id')}")
            out.append({
                "uid": uid,
                "title": str(i.get("title") or ""),
                "price": round(i.get("price") or 0),
                "url": path if path.startswith("http") else f"https://lalafo.az{path}",
                "city": str(i.get("city") or ""),
                "thumb": imgs[0] if imgs else None,
                "seller": f"lalafo:{user['id']}" if user.get("id") else None,
                "is_shop": user.get("pro") is True,
            })
        if max_pages > QUICK_PAGES and p % 50 == 0:
            log(f"lalafo: ... səhifə {p}, {len(out)} elan" + (f" / {total}" if total else ""))
        if not fresh:  # səhifələmə təkrarlanır — burda dayan
            complete = total is not None and len(seen) >= total * 0.95
            break
        pc = meta.get("pageCount")
        if pc and p >= int(pc):
            complete = total is None or len(seen) >= total * 0.95
            break
        time.sleep(1.5)
    return out, complete


# ───────────────────────── Baza ─────────────────────────

SCHEMA = """
CREATE TABLE IF NOT EXISTS listings(
  uid TEXT PRIMARY KEY, source TEXT, title TEXT, model TEXT, price INTEGER, first_price INTEGER,
  url TEXT, city TEXT, thumb TEXT, seller TEXT, is_shop INTEGER,
  first_seen INTEGER, last_seen INTEGER, gone_at INTEGER,
  start_known INTEGER DEFAULT 0,   -- elan bot işləyəndən sonra çıxıb (yaş dəqiqdir)
  disc_at_start REAL,              -- çıxanda bazardan nə qədər ucuz idi
  phash TEXT
);
CREATE TABLE IF NOT EXISTS prices(uid TEXT, ts INTEGER, price INTEGER);
CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);
CREATE INDEX IF NOT EXISTS ix_model ON listings(model);
CREATE INDEX IF NOT EXISTS ix_gone ON listings(gone_at);
CREATE INDEX IF NOT EXISTS ix_prices ON prices(uid);
"""


class Store:
    def __init__(self, path: Path = DB_PATH):
        self.db = sqlite3.connect(path)
        self.db.row_factory = sqlite3.Row
        self.db.executescript(SCHEMA)

    def meta(self, k: str, default: str | None = None) -> str | None:
        r = self.db.execute("SELECT v FROM meta WHERE k=?", (k,)).fetchone()
        return r["v"] if r else default

    def set_meta(self, k: str, v) -> None:
        self.db.execute("INSERT OR REPLACE INTO meta VALUES(?,?)", (k, str(v)))
        self.db.commit()

    @property
    def bootstrapped(self) -> bool:
        return self.meta("bootstrapped") == "1"

    def model_medians(self) -> dict[str, float]:
        rows = self.db.execute(
            "SELECT model, price FROM listings WHERE gone_at IS NULL AND is_shop=0 AND model IS NOT NULL AND price>=?",
            (MIN_PRICE,)).fetchall()
        by: dict[str, list[int]] = {}
        for r in rows:
            by.setdefault(r["model"], []).append(r["price"])
        return {k: statistics.median(v) for k, v in by.items() if len(v) >= 4}

    def upsert(self, items: list[dict], ts: int, fresh: bool = True) -> list[dict]:
        """Yeni elanları qaytarır."""
        medians = self.model_medians()
        new = []
        for it in items:
            if it["price"] < MIN_PRICE:
                continue
            row = self.db.execute("SELECT price, gone_at FROM listings WHERE uid=?", (it["uid"],)).fetchone()
            model = parse_model(it["title"])
            if row is None:
                med = medians.get(model) if model else None
                disc = (1 - it["price"] / med) if med else None
                self.db.execute(
                    "INSERT INTO listings(uid,source,title,model,price,first_price,url,city,thumb,seller,is_shop,"
                    "first_seen,last_seen,start_known,disc_at_start) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                    (it["uid"], it["uid"].split(":")[0], it["title"], model, it["price"], it["price"], it["url"],
                     it["city"], it["thumb"], it["seller"], int(it["is_shop"]), ts, ts,
                     int(self.bootstrapped and fresh), disc))
                self.db.execute("INSERT INTO prices VALUES(?,?,?)", (it["uid"], ts, it["price"]))
                new.append({**it, "model": model, "disc": disc})
            else:
                if row["price"] != it["price"]:
                    self.db.execute("INSERT INTO prices VALUES(?,?,?)", (it["uid"], ts, it["price"]))
                # yenidən göründüsə (səhv "yox oldu" sayılmışdı) — geri qaytar
                self.db.execute("UPDATE listings SET price=?, title=?, model=?, last_seen=?, gone_at=NULL, "
                                "thumb=COALESCE(?, thumb) WHERE uid=?",
                                (it["price"], it["title"], model, ts, it["thumb"], it["uid"]))
        self.db.commit()
        return new

    def mark_gone(self, source: str, seen: set[str], ts: int) -> int:
        rows = self.db.execute("SELECT uid FROM listings WHERE source=? AND gone_at IS NULL", (source,)).fetchall()
        gone = [r["uid"] for r in rows if r["uid"] not in seen]
        self.db.executemany("UPDATE listings SET gone_at=? WHERE uid=?", [(ts, u) for u in gone])
        self.db.commit()
        return len(gone)


# ───────────────────────── Şəkil izi (dHash) ─────────────────────────

def dhash(url: str | None) -> str | None:
    if not url or Image is None:
        return None
    try:
        r = session.get(url, timeout=20)
        r.raise_for_status()
        img = Image.open(io.BytesIO(r.content)).convert("L").resize((9, 8), Image.LANCZOS)
        px = list(img.tobytes())
        bits = 0
        for y in range(8):
            for x in range(8):
                bits = (bits << 1) | (1 if px[y * 9 + x] > px[y * 9 + x + 1] else 0)
        return f"{bits:016x}"
    except Exception:
        return None


def hamming(a: str, b: str) -> int:
    return bin(int(a, 16) ^ int(b, 16)).count("1")


def hash_new(store: Store, new: list[dict], limit: int = 60) -> None:
    for it in new[:limit]:
        h = dhash(it.get("thumb"))
        if h:
            store.db.execute("UPDATE listings SET phash=? WHERE uid=?", (h, it["uid"]))
        time.sleep(0.3)
    store.db.commit()


# ───────────────────────── Analitika ─────────────────────────

def _med(v):
    return statistics.median(v) if v else None


def compute(store: Store, ts: int) -> dict:
    db = store.db
    rows = db.execute("SELECT * FROM listings").fetchall()
    by_uid = {r["uid"]: r for r in rows}
    hist: dict[str, list[tuple[int, int]]] = {}
    for p in db.execute("SELECT uid, ts, price FROM prices ORDER BY ts"):
        hist.setdefault(p["uid"], []).append((p["ts"], p["price"]))

    active = [r for r in rows if r["gone_at"] is None]
    since = ts - SOLD_WINDOW_DAYS * 86400
    gone = [r for r in rows if r["gone_at"] and r["gone_at"] >= since and not r["is_shop"]]

    # ── Modellər ──
    models: dict[str, dict] = {}
    for m in {r["model"] for r in rows if r["model"]}:
        ask = [r["price"] for r in active if r["model"] == m and not r["is_shop"]]
        g = [r for r in gone if r["model"] == m]
        dom = [(r["gone_at"] - r["first_seen"]) / 86400 for r in g if r["start_known"]]
        fast = [(r["gone_at"] - r["first_seen"]) / 3600 for r in g
                if r["start_known"] and (r["disc_at_start"] or 0) >= 0.12]
        e: dict = {"n": len(ask)}
        if len(ask) >= 4:
            e["ask"] = round(_med(ask))
        if len(g) >= 3:
            e["sold"] = round(_med([r["price"] for r in g]))
            e["sold_n"] = len(g)
        if len(dom) >= 3:
            e["days"] = round(_med(dom), 1)
        if len(fast) >= 3:
            e["fast_h"] = round(_med(fast), 1)
            e["fast_n"] = len(fast)
        if len(e) > 1:
            models[m] = e

    # ── Satıcılar ──
    seller_n: dict[str, int] = {}
    for r in active:
        if r["seller"]:
            seller_n[r["seller"]] = seller_n.get(r["seller"], 0) + 1

    # ── Şəkil izi: oxşar hash-lər ──
    hashed = [r for r in rows if r["phash"]]
    matches: dict[str, list[str]] = {}
    for r in active:
        if not r["phash"]:
            continue
        for o in hashed:
            if o["uid"] != r["uid"] and hamming(r["phash"], o["phash"]) <= PHASH_DIST:
                matches.setdefault(r["uid"], []).append(o["uid"])

    # ── Elanlar (yalnız siqnalı olanlar) ──
    listings: dict[str, dict] = {}
    for r in active:
        e: dict = {}
        if r["start_known"]:
            e["days"] = round((ts - r["first_seen"]) / 86400, 1)
        h = hist.get(r["uid"], [])
        prices = [p for _, p in h]
        if len(prices) >= 2 and prices[-1] < max(prices):
            e["drops"] = prices[-6:]
        n = seller_n.get(r["seller"] or "", 0)
        if n >= 3:
            e["seller_n"] = n
        ms = matches.get(r["uid"]) or []
        if ms:
            others = [by_uid[u] for u in ms if u in by_uid]
            same = [o for o in others if o["model"] == r["model"] and o["first_seen"] < r["first_seen"]]
            if same:
                e["relist"] = len(same)
                e["relist_prices"] = [o["first_price"] for o in sorted(same, key=lambda o: o["first_seen"])][-5:]
            diff = [o for o in others if o not in same]
            if diff:
                e["dup"] = len(diff)
        if e:
            listings[r["uid"]] = e

    return {
        "v": 1,
        "updated": datetime.fromtimestamp(ts, timezone.utc).isoformat(),
        "since": datetime.fromtimestamp(int(store.meta("started", ts)), timezone.utc).isoformat(),
        "bootstrapped": store.bootstrapped,
        "active": len(active),
        "models": models,
        "listings": listings,
    }


# ───────────────────────── Dərc (GitHub) ─────────────────────────

def publish(data: dict) -> None:
    token = os.environ.get("GH_TOKEN")
    if not token:
        (HERE / "market.json").write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
        log("GH_TOKEN yoxdur — yalnız market.json faylına yazıldı")
        return
    repo = os.environ.get("GH_REPO", "Taghi19/telefon-flip")
    branch = os.environ.get("GH_BRANCH", "data")
    api = f"https://api.github.com/repos/{repo}"
    h = {"authorization": f"Bearer {token}", "accept": "application/vnd.github+json"}
    # budaq yoxdursa — main-dən yarat
    if requests.get(f"{api}/branches/{branch}", headers=h, timeout=30).status_code == 404:
        main = requests.get(f"{api}/git/ref/heads/main", headers=h, timeout=30).json()["object"]["sha"]
        requests.post(f"{api}/git/refs", headers=h, timeout=30,
                      json={"ref": f"refs/heads/{branch}", "sha": main}).raise_for_status()
    cur = requests.get(f"{api}/contents/market.json", headers=h, params={"ref": branch}, timeout=30)
    sha = cur.json().get("sha") if cur.status_code == 200 else None
    body = {"message": f"market {data['updated'][:16]}", "branch": branch,
            "content": base64.b64encode(json.dumps(data, ensure_ascii=False).encode()).decode()}
    if sha:
        body["sha"] = sha
    r = requests.put(f"{api}/contents/market.json", headers=h, json=body, timeout=60)
    r.raise_for_status()
    log(f"dərc olundu: {len(data['models'])} model, {len(data['listings'])} siqnallı elan")


# ───────────────────────── Telegram ─────────────────────────

def tg_send(text: str, photo: str | None = None) -> None:
    token, chat = os.environ.get("TG_TOKEN"), os.environ.get("TG_CHAT")
    if not token or not chat:
        return
    api = f"https://api.telegram.org/bot{token}"
    try:
        if photo:
            r = session.post(f"{api}/sendPhoto", timeout=30,
                             data={"chat_id": chat, "photo": photo, "caption": text, "parse_mode": "HTML"})
            if r.ok:
                return
        session.post(f"{api}/sendMessage", timeout=30,
                     data={"chat_id": chat, "text": text, "parse_mode": "HTML"})
    except requests.RequestException as e:
        log("Telegram xətası:", e)


def alert_text(it: dict, m: dict | None, sig: dict | None) -> str:
    lines = [f"📱 <b>{it['title']}</b>", f"💰 <b>{it['price']} ₼</b>"
             + (f" · bazar ~{m['ask']} ₼ ({round(it['disc'] * 100)}% ucuz)" if m and m.get('ask') and it.get('disc') else "")]
    if m:
        extra = []
        if m.get("sold"):
            extra.append(f"real satış ~{m['sold']} ₼")
        if m.get("fast_h"):
            extra.append(f"ucuzlar ~{m['fast_h']:g} saata gedir")
        elif m.get("days"):
            extra.append(f"orta {m['days']:g} günə satılır")
        if extra:
            lines.append("📊 " + " · ".join(extra))
    if sig:
        if sig.get("relist"):
            lines.append(f"🔁 Yenidən yerləşdirilib ({sig['relist']} dəfə): " + " → ".join(map(str, sig['relist_prices'])))
        if sig.get("dup"):
            lines.append(f"⚠️ Şəkillər başqa {sig['dup']} elanda da var")
        if sig.get("seller_n"):
            lines.append(f"🏪 Satıcının {sig['seller_n']} aktiv iPhone elanı var")
    lines.append(it["url"])
    return "\n".join(lines)


# ───────────────────────── Dövr ─────────────────────────

def cycle(store: Store, full: bool, alert_min: float) -> None:
    ts = now()
    if store.meta("started") is None:
        store.set_meta("started", ts)
    pages = FULL_MAX_PAGES if full else QUICK_PAGES
    all_new = []
    for name, scan in (("tapaz", tapaz_scan), ("lalafo", lalafo_scan)):
        try:
            items, complete = scan(pages)
        except Exception as e:
            log(f"{name}: xəta {e}")
            continue
        # tam skanda tapılan 'yeni' elan əslində köhnə ola bilər — yaşı məlum deyil
        new = store.upsert(items, ts, fresh=not full)
        all_new += new
        if full:
            if complete:
                g = store.mark_gone(name, {i["uid"] for i in items}, ts)
                log(f"{name}: tam skan {len(items)} elan, {len(new)} yeni, {g} yox oldu")
            else:
                log(f"{name}: tam skan sona çatmadı ({len(items)}) — yox olanlar işarələnmədi")
        else:
            log(f"{name}: {len(items)} elan, {len(new)} yeni")
    hash_new(store, all_new, limit=400 if full else 60)
    if full and not store.bootstrapped:
        store.set_meta("bootstrapped", "1")
        log("ilk tam skan bitdi — bundan sonra çıxan elanların yaşı dəqiq hesablanacaq")

    data = compute(store, ts)
    last_pub = int(store.meta("published", 0))
    if full or ts - last_pub >= PUBLISH_EVERY_MIN * 60:
        try:
            publish(data)
            store.set_meta("published", ts)
        except Exception as e:
            log("dərc xətası:", e)

    if not full and store.bootstrapped and alert_min > 0:
        for it in all_new:
            if it.get("disc") is not None and it["disc"] * 100 >= alert_min and not it["is_shop"]:
                tg_send(alert_text(it, data["models"].get(it["model"]), data["listings"].get(it["uid"])),
                        it.get("thumb"))


def main() -> None:
    ap = argparse.ArgumentParser(description="Telefon Flip bazar kəşfiyyatı")
    ap.add_argument("--loop", type=int, default=0, help="saniyə: hər N saniyədən bir sürətli yoxlama (məs. 120)")
    ap.add_argument("--full", action="store_true", help="indi tam skan et və çıx")
    ap.add_argument("--alert", type=float, default=float(os.environ.get("ALERT_MIN", 15)),
                    help="bazardan neçə %% ucuz yeni elan Telegram-a getsin (0 = göndərmə)")
    a = ap.parse_args()
    store = Store()
    if a.full or not a.loop:
        cycle(store, full=True, alert_min=0)
        store.set_meta("last_full", now())
        if not a.loop:
            return
    while True:
        t0 = time.time()
        last_full = int(store.meta("last_full", 0))
        full = now() - last_full >= FULL_EVERY_H * 3600
        try:
            cycle(store, full=full, alert_min=a.alert)
            if full:
                store.set_meta("last_full", now())
        except Exception as e:  # dövr dayanmasın
            log("Xəta:", e)
        time.sleep(max(30, a.loop - (time.time() - t0)))


if __name__ == "__main__":
    main()
