"""Lists what the linked gadget really has: modules (name, position, side), audio and sheets.

    python tools/gadget_info.py [FILE.rgadget]

Read only. Without FILE it uses the gadget linked in .rgsync/config.json.
"""
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT.parent / "rgsync"))
import rgsync  # noqa: E402

FORMATS = {0x0F: "b", 0x11: "B", 0x13: "h", 0x15: "H", 0x17: "i", 0x19: "I", 0x1B: "q", 0x1D: "Q", 0x1F: "f",
           0x21: "d", 0x25: "H"}
END = object()


class Reader:
    """Odin binary format (the one Unity's serializer uses in the .rgadget) -> dicts and lists."""

    def __init__(self, data):
        self.data, self.pos, self.types = data, 0, {}

    def num(self, fmt):
        value = struct.unpack_from("<" + fmt, self.data, self.pos)[0]
        self.pos += struct.calcsize("<" + fmt)
        return value

    def text(self):
        wide, size = self.num("B"), self.num("i")
        size *= 2 if wide else 1
        raw = self.data[self.pos:self.pos + size]
        self.pos += size
        return raw.decode("utf-16-le" if wide else "latin1", "replace")

    def type(self):
        tag = self.num("B")
        if tag == 0x2F:
            key = self.num("i")
            self.types[key] = self.text()
            return self.types[key]
        if tag == 0x30:
            return self.types[self.num("i")]
        if tag == 0x2E:
            return None
        raise ValueError(f"type {tag:#x} at {self.pos}")

    def children(self):
        while True:
            name, value = self.entry()
            if value is END:
                return
            yield name, value

    def entry(self):
        tag = self.num("B")
        if tag in (5, 7, 0x31):
            return None, END
        if tag == 6:
            self.num("q")
            return None, [value for _, value in self.children()]
        if tag == 8:
            size = self.num("i") * self.num("i")
            self.pos += size
            return None, f"<{size} bytes>"
        if tag in (0x32, 0x33):
            return None, self.text()
        base = tag if tag % 2 else tag - 1
        name = self.text() if tag % 2 else None
        if base in (1, 3):
            self.type()
            if base == 1:
                self.num("i")
            out = {}
            for i, (key, value) in enumerate(self.children()):
                out[key if key is not None else f"#{i}"] = value
            return name, out
        if base in (9, 0x0B):
            self.num("i")
            return name, None
        if base in (0x0D, 0x29, 0x23):
            self.pos += 16
            return name, None
        if base in FORMATS:
            return name, self.num(FORMATS[base])
        if base == 0x27:
            return name, self.text()
        if base == 0x2B:
            return name, bool(self.num("B"))
        if base == 0x2D:
            return name, None
        raise ValueError(f"entry {tag:#x} at {self.pos}")


def modules(data):
    for i, board in enumerate(data["motherboards"]["#0"]):
        for m in board["modules"]["#0"]:
            x, y = [v for k, v in m["position"].items()][:2]
            yield i, m["descriptor"]["displayName"], x, y, m["pcbSide"]


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else json.loads((ROOT / ".rgsync/config.json").read_text())["gadget"]
    gadget = rgsync.Gadget(Path(path))
    for section in gadget.sections:
        raw = gadget.section_bytes(section[0])
        if section[0] == rgsync.ASSET_SECTION or "motherboards".encode("utf-16-le") not in raw[:4096]:
            continue
        for board, name, x, y, side in sorted(modules(Reader(raw).entry()[1]), key=lambda m: (m[0], m[1])):
            print(f"board {board}  {name:18} x {x:6.2f}  y {y:6.2f}  {'back' if side else 'front'}")
    for blob in gadget.audio_blobs():
        print(f"audio    {blob['name']:18} {len(blob['payload']) / 1e6:6.2f} MB")
    print("sheets  ", ", ".join(sorted(b["name"] for b in gadget.blobs if b["sheet"] is not None)))


if __name__ == "__main__":
    main()
