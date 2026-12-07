#!/usr/bin/env python3
"""
Avto Flip — turbo.az Telegram botu.

Hər işə düşəndə turbo_watches.json-dakı axtarışları yoxlayır və Telegram-a göndərir:
  • bazardan X% ucuz olan YENİ elanlar
  • qiyməti ENDİRİLMİŞ elanlar (əvvəl görülmüş elanın qiyməti aşağı düşübsə)

Bazar ortası tətbiqdəki kimi hesablanır: eyni ad (marka+model), ±1 il, yürüşə görə düzəliş.
İlk işə düşəndə heç nə göndərmir — yalnız mövcud elanları yadda saxlayır (spam olmasın).

Quraşdırma:
  pip install requests beautifulsoup4
  cp turbo_watches.example.json turbo_watches.json   # və öz axtarışlarını yaz
  export TG_TOKEN=123456:ABC...   TG_CHAT=123456789   # Windows: set TG_TOKEN=...
  python turbo_bot.py              # bir dəfə yoxla
  python turbo_bot.py --loop 300   # hər 5 dəqiqədən bir (və ya cron / Task Scheduler)
"""

from __future__ import annotations

import argparse
import json
import os
import re
import statistics
import sys
import time
from pathlib import Path
from urllib.parse import urlencode

import requests
from bs4 import BeautifulSoup

BASE = "https://turbo.az"
HERE = Path(__file__).resolve().parent
WATCHES = HERE / "turbo_watches.json"
STATE = HERE / "turbo_state.json"
UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36")

session = requests.Session()
session.headers.update({"user-agent": UA, "accept-language": "az,en;q=0.8"})


# ───────────────────────── turbo.az ─────────────────────────

def search_url(w: dict, page: int) -> str:
    q: list[tuple[str, str]] = []
    if w.get("make_id"):
        q.append(("q[make][]", str(w["make_id"])))
    for m in w.get("model_ids", []):
        q.append(("q[model][]", str(m)))
    for k in ("year_from", "year_to", "price_from", "price_to", "mileage_to"):
        if w.get(k):
            q.append((f"q[{k}]", str(w[k])))
    if w.get("price_from") or w.get("price_to"):
        q.append(("q[currency]", "azn"))
    if w.get("not_crashed", True):
        q.append(("q[crashed]", "0"))
    if w.get("not_painted", False):
        q.append(("q[painted]", "0"))
    q.append(("q[sort]", "date"))
    if page > 1:
        q.append(("page", str(page)))
    return f"{BASE}/autos?{urlencode(q)}"


def num(s: str) -> int | None:
    d = re.sub(r"[^\d]", "", s or "")
    return int(d) if d else None


def parse_cards(html: str) -> list[dict]:
    soup = BeautifulSoup(html, "html.parser")
    out, seen = [], set()
    for c in soup.select(".products-i"):
        a = c.select_one(".products-i__link")
        href = a.get("href", "") if a else ""
        if not href.startswith("/autos/"):
            continue
        ad_id = c.get("data-ad-id") or (re.search(r"/autos/(\d+)", href) or [None, None])[1]
        if not ad_id or ad_id in seen:
            continue
        price_el = c.select_one(".products-i__price")
        price = num(price_el.get_text()) if price_el else None
        if not price:
            continue
        seen.add(ad_id)
        attrs_el = c.select_one(".products-i__attributes")
        attrs = attrs_el.get_text() if attrs_el else ""
        year = re.search(r"\b(19|20)\d{2}\b", attrs)
        km = re.search(r"([\d ]+)\s*km", attrs)
        dt = c.select_one(".products-i__datetime")
        dt = dt.get_text(strip=True) if dt else ""
        labels = [x.get_text(strip=True) for x in c.select(".products-i__label")]
        img = c.select_one(".products-i__top img")
        out.append({
            "id": ad_id,
            "url": BASE + href,
            "title": (c.select_one(".products-i__name").get_text(strip=True) if c.select_one(".products-i__name") else ""),
            "price": price,
            "approx": "≈" in price_el.get_text(),
            "year": int(year.group(0)) if year else None,
            "km": num(km.group(1)) if km else None,
            "attrs": attrs.strip(),
            "city": dt.split(",")[0].strip() if "," in dt else "",
            "when": dt.split(",", 1)[1].strip() if "," in dt else dt,
            "salon": "salon" in (c.get("class") or []) or any(x in ("Salon", "Rəsmi") for x in labels),
            "to_order": "Sifarişlə" in labels or dt.startswith("Sifarişlə"),
            "thumb": img.get("src") if img else None,
        })
    return out


def fetch_watch(w: dict) -> list[dict]:
    items: dict[str, dict] = {}
    for p in range(1, int(w.get("pages", 5)) + 1):
        r = session.get(search_url(w, p), timeout=30)
        r.raise_for_status()
        page = parse_cards(r.text)
        before = len(items)
        for it in page:
            items.setdefault(it["id"], it)
        if not page or len(items) == before:
            break
        time.sleep(1.5)  # sayta yük verməyək
    return list(items.values())


# ───────────────────────── Analiz ─────────────────────────

def compute_medians(items: list[dict]) -> None:
    by_name: dict[str, list[dict]] = {}
    for it in items:
        by_name.setdefault(it["title"].lower().strip(), []).append(it)
    for it in items:
        peers = [o for o in by_name[it["title"].lower().strip()]
                 if o["id"] != it["id"] and not o["to_order"]
                 and (it["year"] is None or o["year"] is None or abs(o["year"] - it["year"]) <= 1)]
        it["sample"] = len(peers)
        if len(peers) < 3:
            it["median"] = None
            continue
        adj = []
        for o in peers:
            p = float(o["price"])
            if it["km"] is not None and o["km"] is not None:
                diff = (o["km"] - it["km"]) / 10000
                p *= 1 + max(-0.25, min(0.25, diff * 0.015))
            adj.append(p)
        it["median"] = statistics.median(adj)


def discount(it: dict) -> float | None:
    m = it.get("median")
    return None if not m else 1 - it["price"] / m


# ───────────────────────── Telegram ─────────────────────────

def send(text: str, photo: str | None = None) -> None:
    token, chat = os.environ.get("TG_TOKEN"), os.environ.get("TG_CHAT")
    if not token or not chat:
        print("[telegram yoxdur]\n" + text + "\n")
        return
    api = f"https://api.telegram.org/bot{token}"
    try:
        if photo:
            r = session.post(f"{api}/sendPhoto", data={"chat_id": chat, "photo": photo, "caption": text,
                                                         "parse_mode": "HTML"}, timeout=30)
            if r.ok:
                return
        session.post(f"{api}/sendMessage", data={"chat_id": chat, "text": text, "parse_mode": "HTML",
                                                  "disable_web_page_preview": "false"}, timeout=30)
    except requests.RequestException as e:
        print("Telegram xətası:", e, file=sys.stderr)


def fmt(n: float | int) -> str:
    return f"{int(round(n)):,}".replace(",", " ")


def message(it: dict, kind: str, prev: int | None = None) -> str:
    d = discount(it)
    lines = []
    if kind == "drop":
        lines.append(f"🔻 <b>Qiymət endirildi</b>: {fmt(prev)} → <b>{fmt(it['price'])} ₼</b> (−{fmt(prev - it['price'])})")
    else:
        lines.append(f"🚗 <b>Yeni ucuz elan</b>")
    lines.append(f"<b>{it['title']}</b> — {it['attrs']}")
    price = f"{'≈ ' if it['approx'] else ''}{fmt(it['price'])} ₼"
    if it.get("median"):
        rel = f"{round(d * 100)}% ucuz" if d >= 0 else f"{round(-d * 100)}% baha"
        lines.append(f"💰 {price}  |  bazar ~{fmt(it['median'])} ₼  ({rel}, {it['sample']} elan)")
    else:
        lines.append(f"💰 {price}")
    lines.append(f"📍 {it['city']} · {it['when']}{' · salon' if it['salon'] else ''}")
    lines.append(it["url"])
    return "\n".join(lines)


# ───────────────────────── Əsas dövr ─────────────────────────

def load_json(p: Path, default):
    try:
        return json.loads(p.read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError):
        return default


def run_once() -> None:
    watches = load_json(WATCHES, [])
    if not watches:
        print(f"{WATCHES.name} tapılmadı və ya boşdur — turbo_watches.example.json-dan köçür.")
        return
    state = load_json(STATE, {"prices": {}, "initialized": []})
    prices: dict[str, int] = state["prices"]

    for w in watches:
        name = w.get("name", "axtarış")
        try:
            items = fetch_watch(w)
        except requests.RequestException as e:
            print(f"[{name}] turbo.az xətası: {e}", file=sys.stderr)
            continue
        compute_medians(items)
        first_run = name not in state["initialized"]
        min_disc = w.get("min_discount", 10) / 100
        sent = 0
        for it in items:
            old = prices.get(it["id"])
            prices[it["id"]] = it["price"]
            if first_run:
                continue
            if w.get("only_private", True) and it["salon"]:
                continue
            if w.get("hide_to_order", True) and it["to_order"]:
                continue
            d = discount(it)
            if old is None:
                if d is not None and d >= min_disc:
                    send(message(it, "new"), it.get("thumb"))
                    sent += 1
            elif it["price"] < old and w.get("notify_drops", True):
                send(message(it, "drop", old), it.get("thumb"))
                sent += 1
        if first_run:
            state["initialized"].append(name)
            print(f"[{name}] ilk yoxlama: {len(items)} elan yadda saxlandı (bildiriş göndərilmədi)")
        else:
            print(f"[{name}] {len(items)} elan, {sent} bildiriş")

    if len(prices) > 20000:  # fayl şişməsin
        for k in list(prices)[: len(prices) - 20000]:
            prices.pop(k)
    STATE.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser(description="turbo.az ucuz maşın botu")
    ap.add_argument("--loop", type=int, default=0, help="saniyə: hər N saniyədən bir təkrarla")
    ap.add_argument("--test", action="store_true", help="Telegram-a test mesajı göndər")
    a = ap.parse_args()
    if a.test:
        send("✅ Avto Flip botu işləyir")
        return
    while True:
        started = time.time()
        try:
            run_once()
        except Exception as e:  # dövr dayanmasın
            print("Xəta:", e, file=sys.stderr)
        if not a.loop:
            break
        time.sleep(max(30, a.loop - (time.time() - started)))


if __name__ == "__main__":
    main()
