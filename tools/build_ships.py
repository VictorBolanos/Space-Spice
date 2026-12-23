"""Draws the art that did not exist in art/: the ships 4 to 7 (side, front, cabin and map device), the small
enemies, the three final bosses, the icons of the new weapons and systems, and the windows of shop and hold.

    python tools/build_sprites.py      first: it makes the base of weaponIcons.png
    python tools/build_ships.py

Same style as the original sheets: an outline in the light tone of the ship, three or four tones, grey metal
and dark windows. Machines, never animals: flat plates, straight cuts, guns and vents.
To replace something with hand-made art, delete its call at the end. Needs Pillow.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
IMG, OLD = ROOT / "Img", ROOT / "art" / "gadget"
SHEET = (256, 64)

COPPER = dict(edge="f7c08a", light="e8944a", mid="cf7430", shade="a4521c", deep="6e3410")
JADE = dict(edge="c2fbea", light="7fe8cf", mid="45c9ac", shade="259680", deep="135a50")
RUST = dict(edge="d9a37c", light="b8734a", mid="96532f", shade="6f3a1f", deep="462412")
EMBER = dict(edge="f08a78", light="c94b3c", mid="a02c26", shade="741a1c", deep="45100f")
COBALT = dict(edge="a9c8ff", light="5f8df0", mid="3a63cf", shade="27449a", deep="182b66")
ONYX = dict(edge="a3a6bd", light="6d7088", mid="4a4c62", shade="333547", deep="1f202c")
SLATE = dict(edge="c4d2d8", light="8ba0aa", mid="667b86", shade="475861", deep="2c383e")
BRASS = dict(edge="ffe9a0", light="e0b84a", mid="b88f2c", shade="876519", deep="523c0c")
IONIC = dict(edge="b9f4ff", light="6fb6d8", mid="4a84ad", shade="335f82", deep="1e3b54")
ACID = dict(edge="dcf28a", light="a3c43e", mid="78962a", shade="546b1c", deep="333f10")
IRON = dict(edge="d0cabf", light="9c9488", mid="767066", shade="545049", deep="33302c")
VOID = dict(edge="d8b8ff", light="9468d8", mid="6c43ad", shade="4a2c7c", deep="2c194d")
SOLAR = dict(edge="ffffff", light="ece4cf", mid="cbbf9f", shade="998c6b", deep="5f5540")
METAL = dict(edge="c3c3c3", light="a2a2a2", mid="7f7f7f", shade="5c5c5c", deep="3a3a3a")
DARK, GLINT, LAVA, GLOW = "1a1a1a", "e0e0e0", "ff9a1f", "fff07a"


# --- Masks: sets of pixels ---------------------------------------------------------------------

def mask(size, draw):
    img = Image.new("1", size)
    draw(ImageDraw.Draw(img))
    px = img.load()
    return {(x, y) for x in range(size[0]) for y in range(size[1]) if px[x, y]}


def poly(*points, size=(192, 64)):
    return mask(size, lambda d: d.polygon(points, fill=1))


def oval(x0, y0, x1, y1, size=(192, 64)):
    return mask(size, lambda d: d.ellipse((x0, y0, x1, y1), fill=1))


def line(*points, width=1, size=(192, 64)):
    return mask(size, lambda d: d.line(points, fill=1, width=width))


def box(x0, y0, x1, y1):
    return {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}


def flip(pixels, width):
    return {(width - 1 - x, y) for x, y in pixels}


def border(pixels):
    return {(x, y) for x, y in pixels
            if any(p not in pixels for p in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))}


class Canvas:
    def __init__(self, width, height):
        self.w, self.h, self.px = width, height, {}

    def paint(self, pixels, color, inside=None):
        for x, y in pixels:
            if 0 <= x < self.w and 0 <= y < self.h and (inside is None or (x, y) in inside):
                self.px[x, y] = color

    def erase(self, pixels):
        for p in pixels:
            self.px.pop(p, None)

    def solid(self, pixels, tones, top=2, bottom=3, edge=True):
        """A volume lit from above: light on its upper pixels, shade on the lower ones, and its outline."""
        for x, y in pixels:
            up = next((i for i in range(1, top + 2) if (x, y - i) not in pixels), 99)
            down = next((i for i in range(1, bottom + 2) if (x, y + i) not in pixels), 99)
            self.paint([(x, y)], tones["light"] if up <= top + 1 else tones["shade"] if down <= bottom + 1 else tones["mid"])
        if edge:
            self.paint(border(pixels), tones["edge"])

    def mirror(self):
        """The left half, repeated on the right. The column next to the axis copies its neighbour, to hide the seam."""
        for y in range(self.h):
            self.px.pop((self.w // 2 - 1, y), None)
            if (self.w // 2 - 2, y) in self.px:
                self.px[self.w // 2 - 1, y] = self.px[self.w // 2 - 2, y]
        for (x, y), color in list(self.px.items()):
            if x >= self.w // 2:
                del self.px[x, y]
        for (x, y), color in list(self.px.items()):
            self.px[self.w - 1 - x, y] = color

    def paste(self, sheet, x0=0, y0=0):
        for (x, y), color in self.px.items():
            sheet.putpixel((x0 + x, y0 + y), tuple(bytes.fromhex(color)) + (255,))


def save(img, path):
    img.save(IMG / path)
    print(path, len(img.getcolors(9999)), "colours")


def single(canvas, path):
    sheet = Image.new("RGBA", SHEET)
    canvas.paste(sheet)
    save(sheet, path)


# --- Pieces shared by the ships --------------------------------------------------------------------

def gun(c, x, y, length=4):
    """A cannon that hangs from the hull and points at the player: mount and barrel. x: its left side."""
    c.solid(box(x, y, x + 5, y + 3), METAL, 0, 1)
    c.paint(box(x + 1, y + 4, x + 4, y + 2 + length), METAL["mid"])
    c.paint(box(x + 1, y + 4, x + 1, y + 2 + length), METAL["light"])
    c.paint(box(x + 1, y + 3 + length, x + 4, y + 3 + length), METAL["deep"])


def recess(c, pixels, tones):
    """A panel sunk in the armour."""
    c.paint(pixels, tones["shade"])
    c.paint({(x, y) for x, y in pixels if (x, y - 1) not in pixels}, tones["deep"])


# --- Copper Titan: a dreadnought. Two armoured gun blocks, a bridge and a slit for the crew ----------

def titan_front():
    c, t = Canvas(96, 34), COPPER
    # The arms between the hull and the gun blocks, with the mount of its system
    c.solid(poly((20, 13), (36, 10), (36, 24), (20, 22)), METAL, 1, 3)
    for x in (26, 30):
        c.paint(box(x, 13, x, 21), METAL["deep"])
    c.solid(box(27, 6, 32, 11), METAL, 0, 1)
    c.paint(box(28, 4, 28, 5) | box(31, 4, 31, 5), METAL["light"])
    # Gun block
    gun(c, 14, 25, 3)
    block = poly((1, 13), (6, 7), (19, 7), (23, 11), (23, 23), (19, 27), (6, 27), (1, 22))
    c.solid(block, t, 1, 3)
    recess(c, poly((5, 13), (8, 11), (15, 11), (15, 22), (8, 22), (5, 20)), t)
    c.paint(box(18, 9, 18, 25), t["shade"])
    for y in (13, 16, 19):
        c.paint(box(8, y + 1, 12, y + 1), t["light"])
    # Hull
    hull = poly((47, 5), (39, 5), (33, 11), (33, 23), (44, 32), (47, 32))
    c.solid(hull, t, 2, 4)
    c.paint(line((34, 19), (47, 19)), t["shade"])
    c.paint(line((40, 6), (37, 11)) | line((40, 20), (44, 31)), t["shade"])
    # Bridge, window and the grille of the reactor
    c.solid(box(42, 1, 47, 6), METAL, 1, 1)
    c.paint(box(44, 3, 47, 3), DARK)
    slit = poly((36, 13), (40, 10), (47, 10), (47, 15), (38, 15))
    c.paint({(x + dx, y + dy) for x, y in slit for dx, dy in ((0, 0), (0, 1), (0, -1), (-1, 0))}, METAL["shade"])
    c.paint(slit, DARK)
    c.paint(box(43, 9, 43, 16), METAL["shade"])
    for x in (36, 38):
        c.paint(box(x, 21, x, 23), t["deep"])
    c.mirror()
    c.paint(line((45, 13), (47, 11)) | line((46, 13), (48, 11)), GLINT)
    single(c, "Ships/FrontCT.png")


def titan_side():
    c, t = Canvas(32, 32), COPPER
    c.solid(box(28, 13, 31, 16), METAL, 0, 1)
    c.solid(box(28, 18, 31, 21), METAL, 0, 1)
    hull = poly((0, 18), (5, 12), (24, 11), (28, 13), (28, 22), (24, 25), (7, 25), (2, 21))
    c.solid(hull, t, 1, 3)
    c.paint(line((3, 18), (27, 18)), t["shade"])
    c.paint(box(12, 13, 12, 23) | box(21, 13, 21, 23), t["shade"])
    recess(c, box(14, 20, 19, 22), t)
    c.solid(poly((15, 11), (16, 6), (22, 6), (24, 11)), METAL, 1, 1)
    c.paint(box(16, 8, 18, 8), DARK)
    c.paint(box(20, 3, 20, 5), METAL["light"])
    c.paint(poly((4, 15), (7, 13), (10, 13), (10, 15)), DARK)
    c.paint([(7, 13), (8, 13)], GLINT)
    c.solid(box(6, 25, 13, 27), METAL, 0, 1)
    c.paint(box(2, 26, 5, 26), METAL["mid"])
    return c


# --- Jade Phantom: a stealth bomber, all flat facets ----------------------------------------------

def phantom_front():
    c, t = Canvas(96, 34), JADE
    gun(c, 15, 21, 3)
    # Tail fins behind the wing
    fin = poly((33, 11), (27, 1), (23, 1), (25, 13))
    c.solid(fin, t, 0, 0)
    c.paint(line((26, 3), (29, 11)), t["shade"])
    # The wing: the upper facets take the light, the lower ones are in the shade
    wing = poly((47, 7), (35, 9), (0, 18), (0, 20), (12, 23), (33, 25), (47, 27))
    c.paint(wing, t["mid"])
    c.paint(poly((0, 19), (47, 17), (47, 27), (33, 25), (12, 23)), t["shade"])
    c.paint(poly((14, 21), (34, 19), (47, 19), (47, 27), (33, 25)), t["deep"])
    c.paint(line((22, 13), (30, 18)), t["shade"], wing)
    c.paint(border(wing), t["edge"])
    # Air intake
    intake = poly((25, 16), (34, 13), (35, 17), (27, 19))
    c.paint({(x + dx, y + dy) for x, y in intake for dx, dy in ((0, 0), (0, 1), (0, -1), (1, 0), (-1, 0))}, t["light"])
    c.paint(intake, DARK)
    # Body with the faceted canopy
    body = poly((47, 1), (42, 5), (36, 16), (40, 27), (47, 32))
    c.paint(body, t["mid"])
    c.paint(poly((36, 16), (47, 22), (47, 32), (40, 27)), t["shade"])
    c.paint(poly((47, 1), (42, 5), (39, 11), (47, 6)), t["light"])
    c.paint(border(body), t["edge"])
    c.paint(line((37, 17), (47, 22)), t["light"])
    glass = poly((47, 6), (43, 9), (40, 16), (47, 20))
    c.paint(glass, DARK)
    c.paint(line((47, 6), (43, 9), (40, 16), (47, 20)), t["deep"])
    c.paint(box(46, 26, 47, 28), GLOW)
    c.mirror()
    c.paint(line((44, 10), (42, 14)), GLINT)
    c.paint(line((45, 10), (43, 14)), METAL["mid"])
    single(c, "Ships/FrontJP.png")


def phantom_side():
    c, t = Canvas(32, 32), JADE
    c.solid(poly((18, 13), (25, 4), (29, 4), (27, 14)), t, 0, 1)
    body = poly((0, 19), (9, 14), (19, 12), (30, 14), (31, 17), (24, 21), (10, 22))
    c.paint(body, t["mid"])
    c.paint(poly((0, 19), (16, 18), (31, 17), (24, 21), (10, 22)), t["shade"])
    c.paint(line((2, 19), (16, 18), (30, 16)), t["light"])
    c.paint(border(body), t["edge"])
    c.paint(poly((6, 17), (10, 14), (15, 13), (14, 16)), DARK)
    c.paint(line((9, 15), (11, 14)), GLINT)
    c.solid(poly((14, 19), (27, 21), (22, 25), (18, 24)), t, 0, 1)
    c.solid(box(10, 21, 16, 23), METAL, 0, 1)
    c.paint(box(7, 22, 9, 22), METAL["mid"])
    return c


# --- Cobalt Lancer: a hull built around a rail gun as long as the ship ------------------------------

def lancer_front():
    c, t = Canvas(96, 34), COBALT
    gun(c, 11, 20, 3)
    # Swept wing, folded down at the tip, with an engine block over it
    wing = poly((47, 10), (30, 8), (8, 12), (2, 17), (2, 22), (12, 21), (30, 19), (47, 22))
    c.solid(wing, t, 1, 3)
    c.paint(line((12, 13), (14, 20)) | line((22, 10), (24, 19)), t["shade"])
    c.paint(line((4, 19), (30, 15)), t["edge"], wing)
    c.solid(poly((24, 5), (33, 5), (36, 9), (36, 16), (24, 14)), METAL, 1, 2)
    for x in (27, 30, 33):
        c.paint(box(x, 7, x, 13), METAL["deep"])
    # Hull
    hull = poly((47, 1), (41, 3), (37, 10), (37, 18), (42, 25), (47, 25))
    c.solid(hull, t, 2, 4)
    c.paint(line((41, 5), (40, 20)), t["shade"])
    glass = poly((47, 6), (43, 7), (41, 13), (47, 13))
    c.paint({(x + dx, y + dy) for x, y in glass for dx, dy in ((0, 0), (0, 1), (0, -1), (-1, 0))}, METAL["shade"])
    c.paint(glass, DARK)
    # The rail gun: two long bars with the light of the coils between them
    c.solid(box(41, 17, 47, 23), METAL, 1, 2)
    c.solid(box(43, 17, 45, 32), METAL, 0, 0)
    c.paint(box(46, 18, 47, 30), "56dedb")
    for y in (20, 24, 28):
        c.paint(box(46, y, 47, y), METAL["deep"])
    c.mirror()
    c.paint(line((44, 11), (46, 8)), GLINT)
    single(c, "Ships/FrontCL.png")


def lancer_side():
    c, t = Canvas(32, 32), COBALT
    c.solid(box(26, 12, 31, 16), METAL, 0, 1)
    c.solid(poly((19, 12), (25, 4), (30, 4), (28, 12)), t, 0, 1)
    c.solid(poly((4, 17), (12, 11), (28, 11), (29, 18), (22, 22), (9, 21)), t, 1, 3)
    c.paint(line((7, 18), (28, 17)), t["shade"])
    c.paint(poly((9, 15), (13, 12), (17, 12), (16, 15)), DARK)
    c.paint(line((12, 14), (13, 13)), GLINT)
    # The gun runs under the whole hull
    c.solid(box(0, 20, 21, 23), METAL, 0, 1)
    c.paint(box(1, 21, 14, 21), "56dedb")
    c.solid(poly((16, 18), (28, 20), (24, 26), (20, 25)), t, 0, 1)
    return c


# --- Onyx Warden: a black fortress, two armoured towers and a gun deck ------------------------------

def warden_front():
    c, t = Canvas(96, 34), ONYX
    gun(c, 13, 24, 3)
    c.solid(box(19, 11, 38, 22), t, 1, 3)
    for x in (27, 31, 35):
        c.paint(box(x, 14, x + 1, 20), t["deep"])
    # Tower
    tower = poly((4, 8), (8, 4), (20, 4), (24, 8), (24, 23), (20, 27), (8, 27), (4, 23))
    c.solid(tower, t, 1, 3)
    recess(c, box(9, 9, 19, 21), t)
    c.paint(box(9, 14, 19, 15), "ed1c24")
    c.paint(box(14, 9, 14, 21), t["mid"])
    c.solid(box(1, 10, 4, 21), METAL, 1, 2)
    c.solid(box(9, 1, 13, 4), METAL, 0, 1)
    # Hull: a wedge of plates with the bridge on top
    hull = poly((47, 5), (38, 7), (33, 13), (33, 22), (41, 30), (47, 30))
    c.solid(hull, t, 2, 4)
    c.paint(line((34, 18), (47, 18)), t["deep"])
    c.paint(line((40, 19), (40, 28)), t["deep"])
    for y in (21, 24, 27):
        c.paint(box(43, y, 47, y), t["deep"])
    c.solid(poly((47, 1), (42, 1), (40, 6), (47, 6)), METAL, 1, 1)
    slit = poly((38, 13), (41, 10), (47, 10), (47, 14), (39, 14))
    c.paint({(x + dx, y + dy) for x, y in slit for dx, dy in ((0, 0), (0, 1), (0, -1), (-1, 0))}, METAL["shade"])
    c.paint(slit, DARK)
    c.mirror()
    c.paint(line((44, 13), (46, 11)), GLINT)
    single(c, "Ships/FrontOW.png")


def warden_side():
    c, t = Canvas(32, 32), ONYX
    c.solid(box(28, 11, 31, 22), METAL, 1, 2)
    c.solid(poly((1, 17), (6, 11), (28, 9), (28, 24), (5, 24), (1, 21)), t, 1, 3)
    c.paint(box(11, 11, 11, 23) | box(21, 10, 21, 23), t["deep"])
    recess(c, box(13, 13, 19, 20), t)
    c.paint(box(13, 16, 19, 17), "ed1c24")
    c.solid(poly((12, 10), (14, 5), (22, 5), (24, 9)), METAL, 1, 1)
    c.paint(box(14, 7, 17, 7), DARK)
    c.paint(poly((4, 16), (7, 13), (9, 13), (9, 16)), DARK)
    c.paint([(7, 14)], GLINT)
    c.solid(box(8, 24, 15, 26), METAL, 0, 1)
    c.paint(box(2, 25, 7, 25), METAL["mid"])
    return c


def sides():
    sheet = Image.open(OLD / "UISides.png").convert("RGBA")
    sheet.paste((0, 0, 0, 0), (128, 0, 256, 32))
    titan_side().paste(sheet, 128)
    phantom_side().paste(sheet, 160)
    lancer_side().paste(sheet, 192)
    warden_side().paste(sheet, 224)
    save(sheet, "Ships/UISides.png")


# --- Small enemies ---------------------------------------------------------------------------------

def raider():
    """Rust Raider: a light interceptor, with an engine at the tip of each wing and a cannon under the nose."""
    c, t = Canvas(32, 32), RUST
    gun(c, 13, 22, 2)
    c.solid(box(14, 2, 17, 8), t, 0, 1)
    wing = poly((15, 10), (8, 11), (3, 14), (3, 18), (9, 20), (15, 20))
    c.solid(wing, t, 1, 2)
    c.paint(line((7, 13), (9, 19)), t["deep"])
    c.solid(box(0, 11, 4, 20), METAL, 1, 2)
    c.paint(box(1, 21, 3, 21), METAL["deep"])
    c.paint(box(1, 14, 3, 14), RUST["light"])
    body = poly((15, 6), (12, 6), (8, 12), (8, 17), (13, 23), (15, 23))
    c.solid(body, t, 1, 3)
    c.paint(line((9, 17), (15, 17)), t["deep"])
    glass = poly((15, 9), (13, 9), (11, 13), (11, 14), (15, 14))
    c.paint({(x + dx, y + dy) for x, y in glass for dx, dy in ((0, 0), (-1, 0), (0, 1), (0, -1))}, METAL["shade"])
    c.paint(glass, DARK)
    c.mirror()
    c.paint(line((12, 12), (14, 10)), GLINT)
    single(c, "Ships/FrontRR.png")


def siege():
    """Ember Siege: an armoured gunship built around its mortar."""
    c, t = Canvas(32, 32), EMBER
    c.solid(poly((15, 5), (9, 5), (6, 9), (6, 21), (10, 25), (15, 25)), t, 1, 3)
    # Side armour with its vents
    armour = poly((0, 9), (3, 4), (7, 4), (9, 8), (9, 20), (6, 25), (3, 25), (0, 20))
    c.solid(armour, t, 1, 3)
    recess(c, box(3, 10, 6, 19), t)
    for y in (12, 15, 18):
        c.paint(box(3, y, 6, y), LAVA)
    # Slit of the crew, and the mortar
    c.solid(box(12, 3, 15, 6), METAL, 0, 1)
    c.paint(box(11, 9, 15, 12), METAL["shade"])
    c.paint(box(12, 10, 15, 11), DARK)
    c.solid(box(11, 15, 15, 24), METAL, 1, 2)
    c.paint(box(12, 18, 15, 18), METAL["shade"])
    c.solid(box(10, 23, 15, 28), METAL, 0, 1)
    c.paint(box(12, 25, 15, 28), DARK)
    c.paint(box(13, 27, 15, 28), LAVA)
    c.mirror()
    c.paint([(12, 10), (13, 10)], GLINT)
    single(c, "Ships/FrontES.png")


def slate():
    """Slate Warden: a guard ship behind a thick front plate, with the emitters of its shield on both sides."""
    c, t = Canvas(32, 32), SLATE
    gun(c, 13, 22, 3)
    c.solid(box(1, 9, 6, 20), METAL, 1, 2)
    c.paint(box(2, 11, 3, 18), "56dedb")
    c.solid(poly((15, 2), (10, 2), (5, 8), (5, 19), (10, 24), (15, 24)), t, 1, 3)
    c.paint(line((7, 9), (12, 9), (15, 9)) | line((7, 18), (15, 18)), t["deep"])
    c.solid(poly((15, 11), (10, 11), (9, 16), (15, 16)), METAL, 1, 1)
    c.paint(box(11, 13, 15, 14), DARK)
    c.solid(box(12, 4, 15, 7), METAL, 0, 1)
    c.mirror()
    c.paint([(12, 14), (13, 13)], GLINT)
    single(c, "Ships/FrontSW.png")


def dart():
    """Cobalt Dart: hardly more than an engine and a rail gun."""
    c, t = Canvas(32, 32), COBALT
    c.solid(poly((15, 12), (10, 13), (1, 21), (1, 23), (10, 20), (15, 20)), t, 0, 2)
    c.solid(box(14, 0, 15, 5), t, 0, 1)
    c.solid(box(8, 1, 15, 3), t, 0, 1)
    c.solid(poly((15, 4), (12, 6), (10, 13), (11, 20), (13, 23), (15, 23)), t, 1, 3)
    c.paint(poly((15, 8), (13, 9), (12, 14), (15, 14)), DARK)
    c.solid(box(13, 18, 15, 27), METAL, 0, 1)
    c.paint(box(15, 19, 15, 26), "56dedb")
    c.mirror()
    c.paint(line((13, 12), (15, 9)), GLINT)
    single(c, "Ships/FrontCD.png")


def volley():
    """Brass Volley: a rotary gun with a drum of ammunition on each side."""
    c, t = Canvas(32, 32), BRASS
    drum = poly((1, 11), (3, 8), (8, 8), (10, 11), (10, 20), (8, 23), (3, 23), (1, 20))
    c.solid(drum, METAL, 2, 3)
    for y in (11, 14, 17, 20):
        c.paint(box(3, y, 8, y), t["light"])
    c.solid(poly((15, 3), (11, 3), (8, 7), (8, 18), (11, 22), (15, 22)), t, 1, 3)
    c.paint(line((9, 15), (15, 15)), t["deep"])
    c.paint(box(10, 7, 15, 12), METAL["shade"])
    c.paint(box(11, 8, 15, 11), DARK)
    c.solid(box(11, 17, 15, 22), METAL, 1, 1)
    for x in (12, 14):
        c.paint(box(x, 22, x, 28), METAL["light"])
        c.paint(box(x + 1, 22, x + 1, 28), METAL["deep"])
    c.paint(box(12, 25, 15, 25), METAL["shade"])
    c.mirror()
    c.paint(line((12, 11), (14, 9)), GLINT)
    single(c, "Ships/FrontBV.png")


def frigate():
    """Ion Frigate: two long emitters joined by a bridge."""
    c, t = Canvas(32, 32), IONIC
    c.solid(poly((5, 9), (15, 6), (15, 21), (5, 18)), t, 1, 3)
    c.solid(box(2, 3, 8, 21), t, 1, 3)
    c.paint(box(4, 6, 6, 17), t["deep"])
    for y in (7, 10, 13, 16):
        c.paint(box(4, y, 6, y), GLINT)
    c.solid(box(3, 21, 7, 24), METAL, 0, 1)
    c.paint(box(4, 25, 6, 26), "56dedb")
    c.solid(poly((15, 3), (12, 4), (11, 11), (15, 11)), METAL, 1, 1)
    c.paint(box(13, 6, 15, 7), DARK)
    c.solid(poly((15, 13), (12, 14), (12, 20), (15, 23)), METAL, 1, 2)
    c.paint(box(14, 16, 15, 18), t["edge"])
    c.mirror()
    single(c, "Ships/FrontIF.png")


def tanker():
    """Acid Tanker: a frame of steel with two tanks and a hose gun under each one."""
    c, t = Canvas(32, 32), ACID
    c.solid(box(9, 8, 15, 22), METAL, 1, 3)
    c.paint(box(9, 15, 15, 15) | box(9, 18, 15, 18), METAL["deep"])
    tank = poly((1, 8), (3, 4), (9, 4), (11, 8), (11, 20), (9, 23), (3, 23), (1, 20))
    c.solid(tank, t, 2, 4)
    c.paint(box(2, 10, 10, 10) | box(2, 18, 10, 18), METAL["shade"])
    c.paint(box(4, 12, 5, 16), t["edge"])
    c.solid(box(4, 1, 8, 4), METAL, 0, 1)
    c.solid(box(4, 23, 8, 25), METAL, 0, 1)
    c.paint(box(5, 26, 7, 27), METAL["mid"])
    c.solid(poly((15, 4), (12, 5), (11, 11), (15, 13)), t, 1, 2)
    c.paint(box(13, 7, 15, 9), DARK)
    c.solid(box(12, 22, 15, 26), METAL, 0, 1)
    c.mirror()
    c.paint([(14, 8), (15, 7)], GLINT)
    single(c, "Ships/FrontAT.png")


# --- Final bosses ------------------------------------------------------------------------------------

def citadel():
    """Iron Citadel: a fortress. Two walls with their towers, and the keep over the main gun."""
    c, t = Canvas(128, 38), IRON
    # Wall
    c.solid(box(22, 14, 46, 27), t, 1, 3)
    for x in (24, 30, 36):
        c.solid(box(x, 10, x + 3, 14), t, 0, 1)
        c.paint(box(x, 18, x + 3, 23), t["deep"])
        c.paint(box(x, 22, x + 3, 23), "ed1c24" if x == 30 else t["deep"])
    # Tower
    gun(c, 11, 27, 4)
    tower = poly((2, 9), (6, 5), (21, 5), (25, 9), (25, 25), (21, 29), (6, 29), (2, 25))
    c.solid(tower, t, 1, 3)
    for x in (5, 11, 17):
        c.solid(box(x, 1, x + 4, 5), t, 0, 1)
    recess(c, box(7, 11, 20, 23), t)
    c.paint(line((7, 23), (20, 11)) | line((7, 11), (20, 23)), t["light"])
    c.solid(box(11, 14, 16, 20), METAL, 1, 1)
    # Keep
    keep = poly((63, 3), (49, 3), (42, 10), (42, 27), (50, 33), (63, 33))
    c.solid(keep, t, 2, 4)
    c.paint(line((43, 12), (63, 12)) | line((43, 26), (63, 26)), t["deep"])
    c.paint(line((50, 4), (50, 11)) | line((52, 27), (52, 32)), t["shade"])
    c.solid(box(55, 0, 63, 3), METAL, 0, 1)
    c.paint(box(53, 6, 63, 8), METAL["shade"])
    c.paint(box(54, 7, 63, 7), LAVA)
    # Armoured door of the reactor
    c.solid(poly((63, 14), (55, 14), (52, 17), (52, 21), (55, 24), (63, 24)), METAL, 1, 2)
    c.paint(box(57, 17, 63, 21), DARK)
    for x in (58, 61):
        c.paint(box(x, 17, x, 21), LAVA)
    for y in (15, 19, 23):
        c.paint(box(45, y, 48, y), t["deep"])
    c.solid(box(57, 28, 63, 33), METAL, 1, 1)
    for x in (59, 62):
        c.paint(box(x, 33, x, 36), METAL["light"])
        c.paint(box(x + 1, 33, x + 1, 36), METAL["deep"])
    c.mirror()
    single(c, "Ships/FrontIC.png")


def carrier():
    """Void Carrier: a flight deck with ten launch bays, and the control tower."""
    c, t = Canvas(96, 38), VOID
    c.solid(poly((47, 8), (30, 8), (18, 13), (18, 18), (47, 18)), t, 1, 2)
    for x in (24, 29, 34):
        c.paint(box(x, 12, x, 16), t["deep"])
    # Flight deck: a row of launch bays under a strip of lights
    deck = poly((0, 17), (4, 14), (47, 14), (47, 29), (12, 29), (0, 23))
    c.solid(deck, t, 1, 3)
    c.paint(box(6, 17, 37, 17), LAVA)
    for x in range(6, 36, 6):
        c.paint(box(x, 19, x + 4, 24), METAL["shade"])
        c.paint(box(x + 1, 20, x + 3, 24), DARK)
        c.paint(box(x + 1, 23, x + 3, 23), METAL["mid"])
    c.solid(box(31, 26, 37, 29), METAL, 0, 1)
    c.paint(box(32, 30, 33, 32) | box(35, 30, 36, 32), METAL["light"])
    # Tower
    c.solid(poly((47, 3), (42, 3), (38, 8), (38, 18), (47, 20)), t, 1, 2)
    c.solid(box(43, 0, 47, 3), METAL, 0, 1)
    c.paint(box(41, 6, 47, 7), DARK)
    c.solid(poly((47, 10), (43, 10), (42, 15), (47, 16)), METAL, 1, 1)
    c.paint(box(45, 12, 47, 14), t["edge"])
    c.solid(poly((47, 24), (41, 24), (39, 29), (43, 35), (47, 35)), t, 1, 3)
    c.paint(line((41, 29), (47, 29)), t["deep"])
    c.mirror()
    c.paint([(44, 7), (45, 6)], GLINT)
    single(c, "Ships/FrontVC.png")


def dreadnought():
    """Solar Dreadnought: white armour, two fields of solar panels and the gun they feed."""
    c, t = Canvas(128, 38), SOLAR
    # Panels
    c.solid(box(20, 13, 50, 18), METAL, 1, 2)
    for y0 in (2, 17):
        c.paint(box(1, y0, 37, y0 + 12), t["edge"])
        for x in range(2, 38, 6):
            for y in (y0 + 1, y0 + 7):
                c.paint(box(x, y, x + 4, y + 4), "8a5a10")
                c.paint(line((x, y + 3), (x + 3, y)), "ffd34d")
                c.paint(line((x, y + 4), (x + 4, y)), LAVA)
    gun(c, 15, 27, 3)
    # Hull
    hull = poly((63, 1), (52, 1), (42, 11), (42, 20), (49, 31), (63, 31))
    c.solid(hull, t, 2, 4)
    c.paint(line((43, 15), (63, 15)) | line((52, 2), (52, 14)), t["shade"])
    for y in (5, 8, 11):
        c.paint(box(54, y, 57, y), t["deep"])
    c.solid(box(60, 0, 63, 6), METAL, 1, 1)
    c.paint(box(61, 3, 63, 3), DARK)
    c.solid(box(60, 8, 63, 13), METAL, 1, 1)
    c.paint(box(62, 10, 63, 11), LAVA)
    # The sun lance: a square mouth with its cooling plates
    c.solid(box(53, 17, 63, 25), METAL, 1, 2)
    c.solid(box(55, 24, 63, 34), METAL, 1, 2)
    for x in (55, 58, 61):
        c.paint(box(x, 19, x + 1, 22), LAVA)
    c.paint(box(57, 27, 63, 33), DARK)
    c.paint(box(60, 29, 63, 33), LAVA)
    for y in (27, 30):
        c.paint(box(57, y, 63, y), METAL["shade"])
    c.mirror()
    single(c, "Ships/FrontSD.png")


# --- Cabins: only the frame and the dashboard; the window stays transparent ----------------------

def readout(c, edge):
    """The dark screen in the middle, with something written on it."""
    c.paint(box(55, 51, 136, 62), edge)
    c.paint(box(56, 52, 135, 61), DARK)


def rivets(c, points, tones):
    for x, y in points:
        c.paint(box(x, y, x + 1, y + 1), tones["shade"])
        c.paint([(x, y)], tones["edge"])


def titan_cabin():
    """Thick plates bolted around an eight-sided window."""
    c, t = Canvas(192, 64), COPPER
    c.paint(box(0, 0, 95, 63), t["mid"])
    window = poly((27, 0), (20, 9), (20, 29), (32, 42), (48, 45), (95, 45), (95, 0))
    frame = poly((17, 0), (12, 7), (12, 33), (28, 48), (46, 50), (95, 50), (95, 0))
    c.paint(frame, t["light"])
    c.paint(border(frame) - box(95, 0, 95, 63) - box(0, 0, 95, 0), t["edge"])
    c.paint(line((21, 0), (15, 8), (15, 31), (30, 45), (47, 48), (95, 48)), t["shade"])
    # Side plates: a column of vents and a small screen
    c.paint(box(0, 21, 11, 21) | box(0, 42, 18, 42), t["deep"])
    c.paint(box(0, 22, 11, 22) | box(0, 43, 19, 43), t["edge"])
    for y in (4, 8, 12, 16):
        c.paint(box(2, y, 8, y + 1), t["deep"])
        c.paint(box(2, y + 2, 8, y + 2), t["light"])
    c.paint(box(1, 26, 9, 37), METAL["edge"])
    c.paint(box(2, 27, 8, 36), DARK)
    for y, x in ((29, 7), (31, 5), (33, 6), (35, 4)):
        c.paint(box(3, y, x, y), LAVA)
    rivets(c, ((14, 11), (14, 27), (22, 39), (38, 46), (2, 46), (2, 59), (16, 59)), t)
    # Dashboard: levers in their slots and a row of lights
    c.paint(box(20, 51, 95, 51), t["edge"])
    c.paint(box(20, 62, 95, 63), t["shade"])
    for x, y in ((25, 54), (32, 57), (39, 55)):
        c.paint(box(x, 53, x + 4, 61), METAL["shade"])
        c.paint(box(x + 2, 54, x + 2, 60), DARK)
        c.paint(box(x, y, x + 4, y + 1), METAL["edge"])
    for y, color in ((54, "ed1c24"), (57, LAVA), (60, "b5e61d")):
        c.paint(box(48, y, 51, y + 1), color)
    c.paint(line((5, 47), (5, 60)) | line((9, 47), (9, 60)) | line((13, 47), (13, 60)), t["shade"])
    c.erase(window)
    readout(c, METAL["edge"])
    c.mirror()
    single(c, "GUI/cabin3.png")


def phantom_cabin():
    """A fighter canopy: thin straight struts, side windows and flat facets."""
    c, t = Canvas(192, 64), JADE
    window = poly((27, 0), (19, 26), (32, 41), (56, 46), (95, 46), (95, 0))
    side = poly((0, 0), (20, 0), (12, 25), (0, 33))
    c.paint(box(0, 0, 95, 63), t["shade"])
    c.paint(poly((0, 34), (13, 26), (19, 28), (30, 43), (55, 49), (95, 49), (95, 53), (50, 53), (0, 63)), t["mid"])
    c.paint(poly((20, 0), (27, 0), (19, 26), (12, 25)), t["mid"])
    c.paint(line((23, 0), (15, 26), (30, 44), (55, 49), (95, 49)), t["light"])
    c.paint(line((0, 48), (24, 40)) | line((0, 63), (50, 53)), t["deep"])
    c.paint(line((0, 47), (24, 39)), t["light"])
    # Screens on the dashboard
    for x, y, w in ((4, 51, 12), (22, 49, 10)):
        c.paint(box(x, y, x + w, y + 7), t["edge"])
        c.paint(box(x + 1, y + 1, x + w - 1, y + 6), DARK)
    c.paint(line((6, 56), (9, 53), (11, 55), (14, 53)), GLOW)
    c.paint(box(24, 51, 29, 51) | box(24, 53, 27, 53) | box(24, 55, 30, 55), "56dedb")
    for x in (38, 42, 46):
        c.paint(box(x, 56, x + 2, 58), t["edge"])
        c.paint(box(x, 57, x + 2, 58), GLOW if x == 42 else t["light"])
    c.erase(window)
    c.erase(side)
    glass = window | side
    c.paint({(x, y) for x in range(96) for y in range(64) if (x, y) not in glass
             and any(p in glass for p in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))}, t["edge"])
    readout(c, t["edge"])
    c.mirror()
    single(c, "GUI/cabin4.png")


def lancer_cabin():
    """The bridge of a gunship: a wide low window between two straight pillars, and a sight over it."""
    c, t = Canvas(192, 64), COBALT
    c.paint(box(0, 0, 95, 63), t["mid"])
    window = poly((24, 0), (18, 5), (18, 36), (25, 45), (95, 45), (95, 0))
    frame = poly((20, 0), (14, 4), (14, 38), (22, 49), (95, 49), (95, 0))
    c.paint(frame, t["light"])
    c.paint(border(frame) - box(95, 0, 95, 63) - box(0, 0, 95, 0), t["edge"])
    c.paint(line((16, 5), (16, 37), (24, 47), (95, 47)), t["shade"])
    # Side plates: coils of the gun and a display
    c.paint(box(2, 3, 10, 26), t["deep"])
    for y in range(5, 25, 4):
        c.paint(box(3, y, 9, y + 1), METAL["light"])
        c.paint(box(5, y, 7, y + 1), "56dedb")
    c.paint(box(1, 31, 11, 41), t["edge"])
    c.paint(box(2, 32, 10, 40), DARK)
    c.paint(line((3, 38), (5, 34), (7, 37), (9, 33)), "56dedb")
    c.paint(box(0, 28, 13, 28) | box(0, 44, 18, 44), t["deep"])
    c.paint(line((0, 50), (16, 50), (22, 54), (54, 54)), t["edge"])
    c.paint(poly((0, 57), (18, 57), (24, 61), (54, 61), (54, 63), (0, 63)), t["shade"])
    for x in (28, 34, 40, 46):
        c.paint(box(x, 56, x + 3, 59), METAL["edge"])
        c.paint(box(x + 1, 57, x + 3, 59), "56dedb" if x == 34 else METAL["shade"])
    rivets(c, ((2, 47), (10, 47), (2, 53), (12, 53)), t)
    c.erase(window)
    readout(c, t["edge"])
    c.mirror()
    single(c, "GUI/cabin5.png")


def warden_cabin():
    """A bunker: heavy black plates and a window with cut corners, split by two bars."""
    c, t = Canvas(192, 64), ONYX
    c.paint(box(0, 0, 95, 63), t["mid"])
    window = poly((34, 0), (19, 12), (19, 32), (34, 45), (95, 45), (95, 0))
    frame = poly((26, 0), (13, 10), (13, 35), (30, 50), (95, 50), (95, 0))
    c.paint(frame, t["shade"])
    c.paint(border(frame) - box(95, 0, 95, 63) - box(0, 0, 95, 0), t["edge"])
    c.paint(line((30, 0), (16, 11), (16, 33), (32, 47), (95, 47)), t["light"])
    c.paint(poly((0, 0), (22, 0), (10, 9), (0, 9)), t["light"])
    c.paint(box(0, 10, 10, 10) | box(0, 37, 14, 37), t["deep"])
    # Rack with the red lights of the towers
    c.paint(box(1, 13, 10, 34), t["deep"])
    for y in (15, 20, 25, 30):
        c.paint(box(2, y, 9, y + 2), METAL["shade"])
        c.paint(box(7, y + 1, 8, y + 1), "ed1c24")
    for y in (41, 46, 51, 56):
        c.paint(line((2, y), (12 + (y - 41) // 2, y)), t["deep"])
        c.paint(line((2, y + 1), (12 + (y - 41) // 2, y + 1)), t["light"])
    c.paint(box(24, 53, 51, 61), t["edge"])
    c.paint(box(25, 54, 50, 60), DARK)
    for i, h in enumerate((2, 4, 3, 5, 1, 4)):
        c.paint(box(27 + i * 4, 59 - h, 28 + i * 4, 59), "ed1c24" if i == 3 else METAL["mid"])
    c.erase(window)
    # The bars are thin, to let the enemies be seen
    c.paint(line((38, 0), (30, 41)), t["edge"], window)
    c.paint(line((37, 0), (29, 41)), t["shade"], window)
    readout(c, t["edge"])
    c.mirror()
    single(c, "GUI/cabin6.png")


# --- Map devices: a frame of 144 px with a hole, and the column of the three panels -------------

def map_device(tones, path, corner):
    c = Canvas(192, 64)
    c.paint(box(0, 0, 191, 63), tones["mid"])
    c.paint(border(box(0, 0, 143, 63)), tones["light"])
    c.paint(border(box(1, 1, 142, 62)), tones["shade"])
    hole = box(3, 3, 140, 60)
    corners = set()
    for piece in corner:
        for a in (piece, flip(piece, 144)):
            corners |= a | {(x, 63 - y) for x, y in a}
    window = hole - corners
    c.erase(window)
    c.paint({(x, y) for x, y in border(hole | set()) | corners
             if any(p in window for p in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))}, tones["edge"])
    for y in (3, 23, 43):
        c.paint(box(147, y, 188, y + 18), "344e74")
        c.paint(box(149, y + 2, 186, y + 16), tones["shade"])
    single(c, path)


def map_devices():
    plates = [poly((3, 3), (17, 3), (13, 7), (8, 7), (7, 8), (7, 13), (3, 17)), poly((60, 3), (71, 3), (71, 6), (63, 6)),
              box(3, 27, 5, 31)]
    map_device(COPPER, "GUI/mapDevice3.png", plates)
    facets = [poly((3, 3), (24, 3), (3, 13)), poly((48, 3), (71, 3), (71, 5), (54, 5))]
    map_device(JADE, "GUI/mapDevice4.png", facets)
    rails = [box(3, 3, 5, 15), box(3, 3, 30, 4), box(66, 3, 71, 6)]
    map_device(COBALT, "GUI/mapDevice5.png", rails)
    bunker = [poly((3, 3), (12, 3), (3, 12)), box(30, 3, 45, 4), box(3, 26, 4, 31)]
    map_device(ONYX, "GUI/mapDevice6.png", bunker)


# --- Icons: one character per pixel; the white outline and the energy label are added -------------

INK = {".": None, "k": "3a3a3a", "g": "7f7f7f", "a": "b0b0b0", "w": "f4f4f4", "x": "1a1a1a", "r": "ed1c24", "d": "a01018",
       "c": "56dedb", "b": "00a2e8", "y": "fff200", "o": "ff9a1f", "n": "c25a12", "p": "be82ff", "v": "7a3fc0",
       "e": "3fbf6a", "f": "1f7a40"}

WEAPONS = [
    ("1", """....ggg.......
             ...gaaag..c...
             ....ggg..cw..c
             ...kkkkk..wc.c
             ...gaaag...cwc
             ...kkkkk.c.wc.
             ...gaaag.cc...
             ..kkkkkkk.wc..
             ..gaaaaag..c..
             ..kgggggk....."""),
    ("2", """.......kkkkk..
             ..rrwwwgaaagyo
             .rrrwwwgaaagyy
             ..rrwwwgaaagyo
             .......kkkkk..
             ....kkkkk.....
             .rrwwwgaaagyo.
             rrrwwwgaaagyy.
             .rrwwwgaaagyo.
             ....kkkkk....."""),
    ("2", """.........kk...
             ........kggk..
             .....vvvvvgak.
             ....vpppppvgk.
             rr.vpwpppppv..
             rrkvpppppppv..
             rr.vprrrrrrv..
             ....vrrrrrv...
             .r...vvvvv....
             rrr..........."""),
    ("2", """..........yo..
             ........oyyyo.
             .......noyyon.
             ......kgnoonk.
             .....kgaagnk..
             ....kgaagggk..
             ..kkgaagggk...
             .kggkgagkk....
             kgaaggkkk.....
             kkkkkkkkkk...."""),
    ("2", """..............
             gggggggggggg..
             kaaaaaaaaaaak.
             kkkkkkkkkkk...
             bccccccwwwwwww
             bccccccwwwwwww
             kkkkkkkkkkk...
             kaaaaaaaaaaak.
             gggggggggggg..
             .kk....kk....."""),
    ("2", """..kkkkkkk.....
             .kgggggggaaaaa
             .kggggggkkkkkk
             kkgyyyygaaaaaa
             kaggggggkkkkkk
             kagyyyygaaaaaa
             kkggggggkkkkkk
             .kgyyyygaaaaaa
             .kkkkkkkk.....
             ...kk........."""),
    ("2", """...........c..
             kkkkkk....cwc.
             kgaagkkkkkwcw.
             kgccgbbbbbccwc
             kgwwgccccccwww
             kgccgbbbbbccwc
             kgaagkkkkkwcw.
             kkkkkk....cwc.
             .kggk......c..
             .kkkk........."""),
    ("2", """.....kkkk.....
             ...kkeeeekk...
             ..keeffffeek..
             ..kyyyyyyyyk..
             ..keeffffeek..
             ...kkeeeekk...
             .....kkkk...o.
             .oy...oy...oyo
             oyyo.oyyo...o.
             .oy...oy......"""),
    ("1", """...kkkk.......
             ..kggggk......
             ..kaaaakkk....
             .keeeeeegak..e
             .keyyyyyegkke.
             .keeeyeeek.eye
             .kefeeefek..e.
             .kfffffffk.e.e
             ..kffffffk...e
             ...kkkkkk....."""),
    ("2", """........kkkkk.
             ......kkgaaap.
             kkkkkkggkkkppw
             kgaagppk...pw.
             kgppgpk.......
             kgppgpk.......
             kgaagppk...pw.
             kkkkkkggkkkppw
             ......kkgaaap.
             ........kkkkk."""),
]

# Energy of each system, in the order of its icons. The same numbers as in BD.lua (check.js compares them).
SYSTEM_ENERGY = "222132133122"

SYSTEMS = [
    # Overclocker: a chip with a bolt
    """..g..g..g..g..
       ..a..a..a..a..
       .kkkkkkkkkkkk.
       gkeeeeeyyeeekg
       .kffffyyffffk.
       .keeeyyeeeeek.
       gkffyyyyyyffkg
       .keeyyyyyyeek.
       .kfffffyyfffk.
       gkeeeeyyeeeekg
       .kfffyyfffffk.
       .kkkkkkkkkkkk.
       ..a..a..a..a..
       ..g..g..g..g..""",
    # Flak Drone: a twin turret and its burst
    """..........yo..
       .........oywyo
       ..kk..kk..oyo.
       ..ga..ga...o..
       ..ga..ga......
       ..ga..ga......
       ..ga..ga......
       .kkkkkkkkk....
       .kgaaaaagkk...
       .kgaccaaggk...
       .kggggggggk...
       ..kkkkkkkk....
       ...gaaaag.....
       ..kkkkkkkk....""",
    # Targeting Array: the cross of a gun sight
    """......rr......
       ......rr......
       ...gggggggg...
       ..gg..rr..gg..
       ..g........g..
       ..g...cc...g..
       rrr..cwwc..rrr
       rrr..cwwc..rrr
       ..g...cc...g..
       ..g........g..
       ..gg..rr..gg..
       ...gggggggg...
       ......rr......
       ......rr......""",
    # Attack Drone: from the side, with its engine and the gun under the hull
    """..............
       ......kk......
       ......ga......
       ...kkkkkkkk...
       oy.kgaaaaagkk.
       yykgaaaaccccgk
       oykgaaaaccccgk
       oy.kgggggggkk.
       ...kkkkkkkk...
       ....rrrrr.....
       ....kgggkkkkk.
       ....kgggaaaaak
       ....kkkkkkkkk.
       ..............""",
    # Cloak Field: a ship that fades from one side to the other
    """..............
       .........p.p..
       ........p...p.
       .......p.p.p..
       ......vp.p..p.
       .....vvp...p..
       kkkkkvvvp.p.p.
       kggggvvv.p..pp
       kaaaavvvp..p..
       kkkkkvvv.p..p.
       .....vvp..p...
       ......vp.p..p.
       .......p...p..
       ........p.p...""",
    # Nano Plating: two plates, one over the other
    """..............
       ......kkkkkkk.
       ......kaaaaak.
       ......kagggak.
       ......kagggak.
       .kkkkkkkkkgak.
       .kccccccbkgak.
       .kcwccccbkgak.
       .kccccccbkgak.
       .kccccccbkaak.
       .kccccccbkkkk.
       ..kcccbbk.....
       ...kcbbk......
       ....kkk.......""",
    # Ammo Recycler: a shell inside an arrow that comes back
    """.......eeee...
       .....eeffffe..
       ....ee....fe..
       ...ee..yy..e..
       ..ee..kyyk....
       ..ee..knnk.e..
       ..ef..kook.ee.
       eeeef.kook.ee.
       .eef..kook.ef.
       ..e...kkkk.ef.
       ..........eef.
       ...e.....eef..
       ...eeeeeeef...
       ....fffffff...""",
    # Signal Jammer: a dish with a cut wave
    """..........r..r
       ...........rr.
       ...k.......rr.
       ...kk.....r..r
       ...kgk..cc....
       ...kagkc......
       ...kaagk......
       ...kwaagk.....
       ...kkkkgkk....
       .....kk.kkk...
       ....kggk......
       ...kggggk.....
       ..kggggggk....
       ..kkkkkkkk....""",
]


def icon(text, width):
    rows = text.split()
    assert all(len(r) == width for r in rows), [r for r in rows if len(r) != width]
    pixels = {(x, y): INK[ch] for y, r in enumerate(rows) for x, ch in enumerate(r) if INK[ch]}
    c = Canvas(18, 18)
    for x, y in pixels:
        c.paint([(x + dx, y + dy) for dx in (0, 1, 2) for dy in (0, 1, 2)], "e9e9e9")
    for (x, y), color in pixels.items():
        c.paint([(x + 1, y + 1)], color)
    return c


def icons():
    sheet = Image.open(IMG / "Equipment" / "weaponIcons.png").convert("RGBA")
    # Label of the original icons: the number of each cost, and the bolt of the first one
    old = Image.open(OLD / "weaponIcons.png").convert("RGBA")
    labels = {n: old.crop((x, 1, x + 5, 7)) for n, x in (("1", 1), ("2", 19), ("3", 55))}
    bolt = sheet.crop((6, 1, 11, 7))
    sheet.paste((0, 0, 0, 0), (90, 0, 256, 64))
    for i, (energy, text) in enumerate(WEAPONS, 5):
        cell = Image.new("RGBA", (18, 18))
        icon(text, 14).paste(cell, 1, 6)
        cell.paste(labels[energy], (1, 1))
        cell.paste(bolt, (6, 1))
        sheet.paste(cell, (i % 14 * 18, i // 14 * 18))
    save(sheet, "Equipment/weaponIcons.png")
    base = Image.open(OLD / "systemIcons.png").convert("RGBA")
    sheet = Image.new("RGBA", SHEET)
    for i, energy in enumerate(SYSTEM_ENERGY):
        cell = Image.new("RGBA", (16, 16))
        if i < 4:
            cell.paste(base.crop((i * 16, 0, i * 16 + 16, 16)), (0, 0))
        else:
            icon(SYSTEMS[i - 4], 14).paste(cell)
        # Only the number: the bolt of the weapons would cover the drawing
        cell.paste((233, 233, 233, 255), (0, 0, 6, 8))
        cell.paste(labels[energy], (0, 1))
        sheet.paste(cell, (i * 16, 0))
    save(sheet, "Equipment/systemIcons.png")


# --- Windows of the shop and the hold: the original shop, with the button C -------------------------

# Signs instead of words, so that the sheets serve every language: > leave, = the list of the hold, + upgrades
LETTERS = {"O": "777 7.7 7.7 7.7 777", "K": "7.7 77. 77. 7.7 7.7", ">": "7.. .7. ..7 .7. 7..", "<": "..7 .7. 7.. .7. ..7",
           "=": "777 ... 777 ... 777", "+": "... .7. 777 .7. ..."}


def label(sheet, x, y, text):
    """A dark plate with letters of 3 x 5. x: its centre."""
    w = len(text) * 4 + 3
    x -= w // 2
    sheet.paste((195, 195, 195, 255), (x, y, x + w, y + 9))
    sheet.paste((28, 28, 28, 255), (x + 1, y + 1, x + w - 1, y + 8))
    for i, ch in enumerate(text):
        for dy, row in enumerate(LETTERS[ch].split()):
            for dx, dot in enumerate(row):
                if dot == "7":
                    sheet.putpixel((x + 2 + i * 4 + dx, y + 2 + dy), (255, 255, 255, 255))


def windows():
    shop = Image.open(IMG / "GUI" / "shop.png").convert("RGBA")
    buttons = Image.open(IMG / "GUI" / "controlsMiniIcons.png").convert("RGBA")

    def keys(sheet, texts):
        sheet.paste((0, 0, 0, 0), (4, 4, 19, 60))
        for i, text in enumerate(texts):
            y = 3 + i * 19
            sheet.alpha_composite(buttons.crop((12 + i * 12, 52, 24 + i * 12, 64)), (5, y))
            label(sheet, 11, y + 10, text)

    sheet = shop.copy()
    keys(sheet, ("OK", ">>", "=="))
    save(sheet, "GUI/shopCargo.png")
    # The hold: a third row over the box of the credits, and the first row (what is fitted) in blue
    sheet = shop.copy()
    keys(sheet, ("OK", "<<", "++"))
    row = shop.crop((20, 24, 89, 43))
    sheet.paste((0, 0, 0, 0), (20, 43, 89, 60))
    sheet.paste(row, (20, 41))
    grey, blue = shop.getpixel((30, 15)), (52, 78, 116, 255)
    for y in range(7, 25):
        for x in range(20, 89):
            if sheet.getpixel((x, y)) == grey:
                sheet.putpixel((x, y), blue)
    save(sheet, "GUI/cargo.png")


for step in (titan_front, phantom_front, lancer_front, warden_front, sides, raider, siege, slate, dart, volley, frigate, tanker,
             citadel, carrier, dreadnought, titan_cabin, phantom_cabin, lancer_cabin, warden_cabin, map_devices, icons, windows):
    step()
