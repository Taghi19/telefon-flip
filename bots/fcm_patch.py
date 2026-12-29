"""bot.py-a Android push əlavə edir (bir dəfə işlədilir, təkrar işlətmək təhlükəsizdir).

    sudo python3 fcm_patch.py /opt/telefon-bot/bot.py

tg_send funksiyasını bükür: Telegram-a gedən hər mesajın surəti fcm_push.py ilə
Android-ə göndərilir. Əvvəlcə bot.py.bak-fcm ehtiyat nüsxəsi saxlanılır.
"""
import re
import shutil
import sys

MARK = "# --- FCM push (Android) ---"
BLOCK = f'''{MARK}
try:
    import fcm_push as _fcm
    _tg_send_orig = tg_send

    def tg_send(*a, **k):
        r = _tg_send_orig(*a, **k)
        try:
            _fcm.from_telegram(*a, **k)
        except Exception as _e:
            print("FCM:", _e)
        return r
except Exception as _e:
    print("FCM söndürülüb:", _e)
# --- FCM son ---

'''

path = sys.argv[1] if len(sys.argv) > 1 else "/opt/telefon-bot/bot.py"
src = open(path, encoding="utf-8").read()
if MARK in src:
    print("Artıq əlavə olunub, heç nə dəyişmədi.")
    sys.exit(0)
if not re.search(r"^def tg_send\(", src, re.M):
    sys.exit("XƏTA: bot.py-da 'def tg_send(' tapılmadı, dəyişmədim.")
m = re.search(r'^if __name__ == ["\']__main__["\']:', src, re.M)
if not m:
    sys.exit("XƏTA: 'if __name__ == \"__main__\":' tapılmadı, dəyişmədim.")
shutil.copy2(path, path + ".bak-fcm")
src = src[:m.start()] + BLOCK + src[m.start():]
compile(src, path, "exec")  # sintaksis yoxlaması
open(path, "w", encoding="utf-8").write(src)
print("OK: tg_send bükülüb, ehtiyat nüsxə:", path + ".bak-fcm")
