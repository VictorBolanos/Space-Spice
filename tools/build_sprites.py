"""Builds the sheets that come from the original art (art/), so they can be redone at any time.

    python tools/build_sprites.py

Writes Img/GUI/font.png with the Spanish letters, Img/Space/planets.png, Img/Space/ringed.png, Img/Space/impacts.png, Img/GUI/starMiniIcons.png,
Img/GUI/itemIcons.png, the three Img/GUI/mapDevice*.png without the placeholder pattern, and
Img/Equipment/weaponIcons.png with the fifth weapon. Needs Pillow.
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART, ORIG, OLD = ROOT / "art", ROOT / "art" / "original", ROOT / "art" / "gadget"
SHEET = (256, 64)

PLANETS = ["bloodmoon27x26", "org_machine_world", "toxicplanet32x32", "org_shattered_planet",
           "moon27x26", "dryhotplanet32x32", "org_lava_planet", "dryvenuslikeplane32x32t",
           "exoplanet32x32", "iceplanet32x32", "neptunlikeplanet32x32", "org_iceplanet",
           "purplevenuslikeplane32x32t", "strangeplanet32x32"]

# 16x16 icons, one character per pixel
ICON_COLORS = {".": None, "w": "ebebeb", "k": "1c1c1c", "r": "e8202c", "p": "ff7a7a", "d": "8c0f1c",
               "c": "4fdce0", "b": "2a8fa8", "g": "b0e61d", "n": "4e8a10", "y": "ffd21f"}
ICONS = [
    # 0 hull repair
    """................
    ...wwww..wwww...
    ..wrrrrwwrrrrw..
    .wrpprrrrrrrrrw.
    .wrprrrwwrrrrrw.
    .wrrrrrwwrrrrdw.
    .wrrrwwwwwwrrdw.
    .wrrrwwwwwwrrdw.
    ..wrrrrwwrrrdw..
    ..wrrrrwwrrrdw..
    ...wrrrrrrrdw...
    ....wrrrrrdw....
    .....wrrrdw.....
    ......wrdw......
    .......ww.......
    ................""",
    # 1 reactor upgrade
    """................
    .......wwwwww...
    ......wccccbw...
    .....wccccbw....
    ....wccccbw.....
    ...wccccbwwww...
    ..wcccccccccw...
    ..wbbbccccbw....
    ...wwwwccbw.....
    .....wccbw.www..
    ....wccbw.wggnw.
    ....wcbwwwwggnww
    ...wcbwwgggggggn
    ...wbw.wwwwggnww
    ...ww.....wggnw.
    ...........www..""",
    # 2 sold
    """................
    .wwww......wwww.
    .wrrdw....wrrdw.
    .wrrrdw..wrrrdw.
    ..wrrrdwwrrrdw..
    ...wrrrddrrdw...
    ....wrrrrrdw....
    .....wrrrdw.....
    .....wrrrdw.....
    ....wrrrrrdw....
    ...wrrrddrrdw...
    ..wrrrdwwrrrdw..
    .wrrrdw..wrrrdw.
    .wrrdw....wrrdw.
    .wwww......wwww.
    ................""",
]


def quantize(img, colors=200):
    """Few enough colours for the 256 of a gadget sheet, with binary alpha."""
    alpha = img.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    rgb = img.convert("RGB").quantize(colors, method=Image.Quantize.MEDIANCUT).convert("RGB")
    out = Image.new("RGBA", img.size)
    out.paste(rgb, (0, 0), alpha)
    return out


def save(img, path):
    img.save(ROOT / "Img" / path)
    print(path, len(img.getcolors(9999)), "colours")


def planets():
    sheet = Image.new("RGBA", SHEET)
    for i, name in enumerate(PLANETS):
        sheet.paste(Image.open(ORIG / "planets" / f"{name}.png").convert("RGBA"), (i % 8 * 32, i // 8 * 32))
    save(quantize(sheet), "Space/planets.png")
    sheet = Image.new("RGBA", SHEET)
    for i, name in enumerate(["sphereplanet70x70 red", "sphereplanet70x70"]):
        art = Image.open(ORIG / "planets" / f"{name}.png").convert("RGBA").crop((0, 18, 70, 52))
        sheet.paste(art, (i * 70, 0))
    save(quantize(sheet), "Space/ringed.png")


def impacts():
    """Four animations of four frames, two per row: 0 spark, 1 blast, 2 debris, 3 flash."""
    art = Image.open(ORIG / "equipment" / "weapon" / "Impacts.png").convert("RGBA")
    sheet = Image.new("RGBA", SHEET)
    for row in range(4):
        for col in range(4):
            sheet.paste(art.crop((col * 32, row * 34 + 1, col * 32 + 32, row * 34 + 33)),
                        ((row % 2 * 4 + col) * 32, row // 2 * 32))
    save(sheet, "Space/impacts.png")


def map_devices():
    for i in range(3):
        img = Image.open(OLD / f"mapDevice{i}.png").convert("RGBA")
        for y in range(14, 49):
            for x in range(25, 117):
                img.putpixel((x, y), (0, 0, 0, 0))
        save(img, f"GUI/mapDevice{i}.png")


def icons():
    sheet = Image.new("RGBA", SHEET)
    for i, text in enumerate(ICONS):
        for y, line in enumerate(text.split()):
            assert len(line) == 16, (i, y, line)
            for x, ch in enumerate(line):
                if ICON_COLORS[ch]:
                    sheet.putpixel((i * 16 + x, y), tuple(bytes.fromhex(ICON_COLORS[ch])) + (255,))
    save(sheet, "GUI/itemIcons.png")
    sheet = Image.new("RGBA", SHEET)
    sheet.paste(Image.open(ORIG / "ui" / "starMiniIcons.png").convert("RGBA"), (0, 0))
    save(sheet, "GUI/starMiniIcons.png")


def weapon_icons():
    """Fifth weapon (Debris Launcher): the Slow Launcher's body in rust, with the energy number 2."""
    sheet = Image.open(OLD / "weaponIcons.png").convert("RGBA")
    body, two = sheet.crop((54, 0, 72, 18)), sheet.crop((18, 0, 36, 8))
    for y in range(18):
        for x in range(18):
            r, g, b, a = body.getpixel((x, y))
            if a and max(r, g, b) - min(r, g, b) < 12 and 40 < r < 215:
                body.putpixel((x, y), (min(255, r + 40), int(g * 0.8), int(b * 0.45), a))
    body.paste(two.crop((1, 1, 11, 8)), (1, 1))
    sheet.paste(body, (72, 0))
    # The Slow Launcher uses 2 of energy now, not 3
    sheet.paste(two.crop((1, 1, 6, 8)), (55, 1))
    save(sheet, "Equipment/weaponIcons.png")


# Spanish letters, 5 x 7 pixels each. Only the light pixels: the shadow goes under them.
# Each one goes to the cell of its Latin-1 code, like the ASCII ones.
LETTERS = {
    "\u00e1": "...#. ..#.. ..... ..##. .#.#. .###.",      # a acute
    "\u00e9": "...#. ..#.. ..... .###. .##.. .###.",      # e acute
    "\u00ed": "...#. ..#.. ..... ..#.. ..#.. ..#..",      # i acute
    "\u00f3": "...#. ..#.. ..... .###. .#.#. .###.",      # o acute
    "\u00fa": "...#. ..#.. ..... .#.#. .#.#. .###.",      # u acute
    "\u00fc": "..... .#.#. ..... .#.#. .#.#. .###.",      # u diaeresis
    "\u00f1": "..... .###. ..... .###. .#.#. .#.#.",      # n tilde
    "\u00c1": "..##. ..... .###. .#.#. .###. .#.#.",
    "\u00c9": "..##. ..... .###. .##.. .#... .###.",
    "\u00cd": "..##. ..... ..#.. ..#.. ..#.. ..#..",
    "\u00d3": "..##. ..... .###. .#.#. .#.#. .###.",
    "\u00da": "..##. ..... .#.#. .#.#. .#.#. .###.",
    "\u00d1": ".###. ..... .###. .#.#. .#.#. .#.#.",
    "\u00bf": "..... ..#.. ..... ..#.. .#... .###.",      # inverted question mark
    "\u00a1": "..... ..#.. ..... ..#.. ..#.. ..#..",      # inverted exclamation mark
}
LIGHT, SHADOW = (220, 220, 220, 255), (62, 53, 70, 255)


def font():
    sheet = Image.open(OLD / "font.png").convert("RGBA")
    for letter, art in LETTERS.items():
        code, rows = ord(letter), art.split()
        x0, y0 = code % 32 * 5, code // 32 * 8
        for color, down in ((SHADOW, 1), (LIGHT, 0)):
            for y, row in enumerate(rows):
                for x, ch in enumerate(row):
                    if ch == "#":
                        sheet.putpixel((x0 + x, y0 + y + down), color)
    save(sheet, "GUI/font.png")


for step in (font, planets, impacts, map_devices, icons, weapon_icons):
    step()
