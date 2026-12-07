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

---

# Bazar kəşfiyyatı botu (`market_bot.py`)

tap.az və lalafo-dakı **bütün** şəxsi iPhone elanlarını izləyir və tətbiqdəki "Bazar kəşfiyyatı" kartı üçün məlumat yığır:

| Siqnal | Necə hesablanır |
|---|---|
| **Real satış qiyməti** | Elan yox olanda son qiyməti (son 45 gün, satılıb və ya silinib) |
| **Satılma sürəti** | Elanın çıxdığı andan yox olana qədər; bazardan ≥12% ucuzların ayrıca |
| **Elanın tarixçəsi** | Neçə gündür satılmır, qiyməti necə endirilib |
| **Yenidən yerləşdirmə** | Eyni şəkillər eyni modelin köhnə elanında (dHash) |
| **Şəkil başqa elanda** | Eyni şəkillər başqa model/satıcının elanında — fırıldaq siqnalı |
| **Alverçi satıcı** | Eyni satıcının ≥3 aktiv iPhone elanı (lalafo istifadəçi ID-si) |

Hər 2 dəqiqədə ən təzə 3 səhifəyə, hər 6 saatda bir bütün kateqoriyaya baxır (yox olanları tapmaq üçün). İlk tam skandan sonra çıxan elanların yaşı dəqiq olur — **siqnallar 2–4 həftəyə güclənir**.

## Quraşdırma

```bash
pip install requests pillow
```

**GitHub token** (bot nəticəni `data` budağına `market.json` kimi yazır, tətbiq oradan oxuyur):
GitHub → Settings → Developer settings → Personal access tokens → **Fine-grained tokens** → Generate:
- Repository access: **Only select repositories → telefon-flip**
- Permissions → Repository → **Contents: Read and write**

```bash
set GH_TOKEN=github_pat_...
set TG_TOKEN=...      # istəyə görə: ucuz yeni elanlar siqnallarla Telegram-a
set TG_CHAT=...
python market_bot.py --loop 120
```

İlk işə düşəndə tam skan edir (bir neçə dəqiqə). `ALERT_MIN=20` ilə yalnız 20%+ ucuzlar göndərilir; `--alert 0` Telegram-ı söndürür.

Baza `bots/market.db` faylındadır — silmə, bütün tarixçə oradadır. Bot daimi işlədikcə məlumat dəqiqləşir: kompüter sönəndə yox olan elanlar növbəti tam skanda tutulur, amma satılma vaxtı kobudlaşır.
