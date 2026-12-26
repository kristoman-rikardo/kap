"""Draws the app icon (a stamped file on the desk) and writes every size in place.

  python3 app/tool/make_icons.py      # needs Pillow
"""
import pathlib
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

APP = pathlib.Path(__file__).resolve().parent.parent
S = 1024
FOREST, INK, PAPER, DESK, DARK = "#23492F", "#211C16", "#EDE3CD", "#4A3425", "#33231A"


def draw(full_bleed_safe=False):
    img = Image.new("RGB", (S, S), DESK)
    d = ImageDraw.Draw(img)
    rnd = random.Random(4)
    for y in range(0, S, 24):
        d.line([(0, y + rnd.randint(-6, 6)), (S, y + rnd.randint(-6, 6))], fill=DARK, width=rnd.choice((2, 3, 5)))
    sheet = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    s = ImageDraw.Draw(sheet)
    k = 0.8 if full_bleed_safe else 1.0
    w, h = 600 * k, 760 * k
    x, y = (S - w) / 2, (S - h) / 2
    s.rectangle([x + 18, y + 26, x + w + 18, y + h + 26], fill=(0, 0, 0, 110))
    s.rectangle([x, y, x + w, y + h], fill=PAPER)
    s.rectangle([x + 60 * k, y + 84 * k, x + 400 * k, y + 150 * k], fill=INK)
    for i, frac in enumerate((0.8, 0.8, 0.55)):
        s.rectangle([x + 60 * k, y + (206 + i * 52) * k, x + w * frac, y + (218 + i * 52) * k], fill="#B9AB8B")
    stamp = Image.new("RGBA", (int(470 * k), int(300 * k)), (0, 0, 0, 0))
    t = ImageDraw.Draw(stamp)
    t.rounded_rectangle([12, 12, stamp.width - 12, stamp.height - 12], 26, outline=FOREST, width=int(24 * k))
    font = ImageFont.truetype(str(APP / "assets/fonts/IBMPlexMono-SemiBold.ttf"), int(150 * k))
    t.text((stamp.width / 2, stamp.height / 2 - 6), "BUY", font=font, fill=FOREST, anchor="mm")
    stamp = stamp.rotate(11, expand=True, resample=Image.BICUBIC)
    sheet.alpha_composite(stamp, (int(x + w / 2 - stamp.width / 2 + 10), int(y + 385 * k)))
    sheet = sheet.rotate(-4, resample=Image.BICUBIC)
    img.paste(sheet, (0, 0), sheet)
    return img


normal, safe = draw(), draw(True)
paths = [APP / "web/favicon.png", *APP.glob("web/icons/*.png"), *APP.glob("android/app/src/main/res/mipmap-*/ic_launcher.png"),
         *APP.glob("ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png"), *APP.glob("macos/Runner/Assets.xcassets/AppIcon.appiconset/*.png")]
for p in paths:
    size = Image.open(p).size
    (safe if "maskable" in p.name else normal).resize(size, Image.LANCZOS).save(p)
print(len(paths), "icons")
