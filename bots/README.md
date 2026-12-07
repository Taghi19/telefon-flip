# Avto Flip — turbo.az Telegram botu

Tətbiq arxa fonda işləyə bilmədiyi üçün bildirişləri bu bot göndərir. Kompüterdə və ya VPS-də (məs. Bakı lokasiyalı Ubuntu VPS) 5 dəqiqədən bir işləyir.

**Nə göndərir**
- Bazardan `min_discount`% ucuz olan **yeni** elanlar (şəkil + link)
- Əvvəl görülmüş elanın qiyməti **endiriləndə**

İlk işə düşəndə heç nə göndərmir, yalnız mövcud elanları yadda saxlayır.

## Quraşdırma

```bash
pip install requests beautifulsoup4
cp turbo_watches.example.json turbo_watches.json   # öz axtarışlarını yaz
```

Telegram: `@BotFather` → yeni bot → token. Chat ID üçün bota bir mesaj yaz, sonra
`https://api.telegram.org/bot<TOKEN>/getUpdates` aç → `chat.id`.

```bash
export TG_TOKEN=123456:ABC...
export TG_CHAT=123456789
python turbo_bot.py --test        # test mesajı
python turbo_bot.py --loop 300    # hər 5 dəqiqədən bir
```

Windows-da `export` əvəzinə `set TG_TOKEN=...` yaz.

## Axtarış parametrləri (`turbo_watches.json`)

| Sahə | Məna |
|---|---|
| `make_id` | Marka ID-si (Mercedes 4, Toyota 23, Hyundai 1, Kia 8) |
| `model_ids` | Model ID-ləri, qrup üçün `group7` (E-Class). Boş = hamısı |
| `year_from` / `year_to` | Buraxılış ili |
| `price_from` / `price_to` | Qiymət, AZN |
| `mileage_to` | Maksimum yürüş, km |
| `not_crashed` / `not_painted` | turbo.az-ın "Vuruğu yoxdur" / "Rənglənməyib" filtrləri |
| `only_private` | Salonları gizlət |
| `hide_to_order` | "Sifarişlə" elanları gizlət |
| `min_discount` | Bazardan neçə % ucuz olanda bildiriş göndərsin |
| `notify_drops` | Qiymət enəndə bildiriş |
| `pages` | Neçə səhifəyə baxsın (~30 elan/səhifə) |

Marka və model ID-ləri turbo.az-da axtarış edəndə URL-də görünür: `q[make][]=4`, `q[model][]=group7`.

## Linux VPS-də daimi işləmə (systemd)

```ini
# /etc/systemd/system/turbo-bot.service
[Unit]
Description=Avto Flip turbo.az bot
After=network-online.target

[Service]
WorkingDirectory=/opt/telefon-flip/bots
Environment=TG_TOKEN=123456:ABC...
Environment=TG_CHAT=123456789
ExecStart=/usr/bin/python3 turbo_bot.py --loop 300
Restart=always

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload && sudo systemctl enable --now turbo-bot
journalctl -u turbo-bot -f
```
