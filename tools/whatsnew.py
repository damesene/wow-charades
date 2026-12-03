#!/usr/bin/env python3
"""What's new notes for the game.

Each version has a folder, whatsnew/<version>/ (1-3-0 for 1.3.0), with notes.md and the PNG
pictures it shows: ordinary Markdown, readable on GitHub or in an editor. The game cannot read
Markdown or PNG, only the Lua files the TOC lists and TGA textures, so `build` writes
built/notes.lua (which registers the version with ns.AddWhatsNew) and built/<picture>.tga.

Supported in notes.md: front matter (version, summary), "## " and "### " headings,
paragraphs, "- " list items, **bold** and `code` (both shown in colour, SimpleHTML has no
bold), and pictures: ![text|512x341](picture.png), shown at that size: up to 528 wide (the
notes column of the What's new window) and 1024 high, in the picture's own proportions so no
empty band is left (the clients of both TOCs, Interface 16001 and 120107, take textures that
are not powers of 2). The PNG is scaled to fit and centred.

Run from the repository:
  python3 tools/whatsnew.py build    notes.md and its PNGs -> built/ for every version
  python3 tools/whatsnew.py check    fails when something in built/ is out of date
"""

import os
import re
import struct
import sys
import zlib

COLUMN_WIDTH = 528  # the notes column: TEXT_WIDTH in WhatsNew.lua

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
NOTES = os.path.join(ROOT, "whatsnew")
BOLD = "|cffffffff"
CODE = "|cff9fd0ff"
END = "|r"


def escape(text, html):
    if html:
        text = text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    # "|" starts a colour code in the game's text: a typed one is doubled
    return text.replace("|", "||")


def inline(text, html=True):
    """Markdown inline marks as the game's colour codes; html: for the SimpleHTML body (the
    summary goes to plain text)"""
    text = escape(text, html)
    text = re.sub(r"\*\*(.+?)\*\*", lambda m: BOLD + m.group(1) + END, text)
    text = re.sub(r"`(.+?)`", lambda m: CODE + m.group(1) + END, text)
    return text


def unquote(value):
    """A YAML string in quotes ("..." or '...') as its text; quotes keep YAML editors happy with
    text that starts with ` or holds ": " """
    if len(value) >= 2 and value[0] == value[-1] == '"':
        return value[1:-1].replace('\\"', '"').replace("\\\\", "\\")
    if len(value) >= 2 and value[0] == value[-1] == "'":
        return value[1:-1].replace("''", "'")
    return value


def parse(path):
    with open(path, encoding="utf-8") as handle:
        lines = handle.read().split("\n")
    if not lines or lines[0].strip() != "---":
        raise SystemExit("%s: missing front matter (a first line ---)" % path)
    ends = [index for index in range(1, len(lines)) if lines[index].strip() == "---"]
    if not ends:
        raise SystemExit("%s: front matter has no closing ---" % path)
    end = ends[0]
    meta, summary, key = {}, [], None
    for line in lines[1:end]:
        item = line.strip()
        if item.startswith("- ") and key == "summary":
            summary.append(unquote(item[2:].strip()))
        elif ":" in line and not line.startswith((" ", "\t")):
            key, value = line.split(":", 1)
            key = key.strip()
            meta[key] = unquote(value.strip())
    if not meta.get("version") or not summary:
        raise SystemExit("%s: front matter needs version and summary" % path)
    return meta, summary, lines[end + 1:]


def to_html(body, folder, pictures):
    """The body as SimpleHTML; pictures gets (png, tga name, width, height) for each picture"""
    out, paragraph = [], []

    def gap():
        # Room above a heading (SimpleHTML has no margins): an empty line, unless the notes start
        # there, a picture's line is just before, or it is a subheading right under its heading
        last = out[-1] if out else ""
        if out and last != "<br/>" and not last.startswith("<h2>") and not last.startswith("<h3>"):
            out.append("<br/>")

    def flush():
        if paragraph:
            out.append("<p>%s</p>" % inline(" ".join(paragraph)))
            paragraph.clear()

    for raw in body:
        line = raw.strip()
        image = re.match(r"!\[([^|\]]*)\|(\d+)x(\d+)\]\((\S+)\)$", line)
        if not line:
            flush()
        elif line.startswith("### "):
            flush()
            gap()
            out.append("<h3>%s</h3>" % inline(line[4:]))
        elif line.startswith("## "):
            flush()
            gap()
            out.append("<h2>%s</h2>" % inline(line[3:]))
        elif line.startswith("- "):
            flush()
            out.append("<p>  • %s</p>" % inline(line[2:]))
        elif line.startswith("![") and not image:
            raise SystemExit("%s: write a picture as ![text|512x256](file.tga): %s" % (folder, line))
        elif image:
            flush()
            source = image.group(4)
            name = os.path.splitext(source)[0]
            if "/" in source or "\\" in source:
                raise SystemExit("%s: %s: keep pictures next to notes.md (no folders)" % (folder, source))
            if any(p[1] == name and (p[2], p[3]) != (int(image.group(2)), int(image.group(3))) for p in pictures):
                raise SystemExit("%s: %s is shown at two sizes; copy it under another name" % (folder, source))
            width, height = int(image.group(2)), int(image.group(3))
            if not source.lower().endswith(".png") or not os.path.exists(os.path.join(NOTES, folder, source)):
                raise SystemExit("%s: picture %s not found (a PNG next to notes.md)" % (folder, source))
            if width <= 0 or height <= 0 or width > COLUMN_WIDTH or height > 1024:
                raise SystemExit("%s: %s: up to %d wide (the notes column) and 1024 high" % (folder, source, COLUMN_WIDTH))
            pictures.append((source, name, width, height))
            # %ADDON% becomes the addon's folder name in the game
            src = "Interface\\AddOns\\%ADDON%\\whatsnew\\" + folder + "\\built\\" + name
            out.append('<img src="%s" width="%s" height="%s" align="center"/>' % (src, image.group(2), image.group(3)))
            out.append("<br/>")
        else:
            paragraph.append(line)
    flush()
    return "<html><body>" + "".join(out) + "</body></html>"


def lua_string(text):
    level = 0
    while ("]" + "=" * level + "]") in text:
        level += 1
    return "[" + "=" * level + "[" + text + "]" + "=" * level + "]"


def generate(folder):
    """built/notes.lua's text and the pictures to convert"""
    meta, summary, body = parse(os.path.join(NOTES, folder, "notes.md"))
    if meta["version"].replace(".", "-") != folder:
        raise SystemExit("%s: version %s does not match the folder (it would be %s)" % (folder, meta["version"], meta["version"].replace(".", "-")))
    pictures = []
    lines = [
        "-- Generated by tools/whatsnew.py from ../notes.md; edit that and run the tool.",
        "local _, ns = ...",
        "",
        "ns.AddWhatsNew({",
        "    version = %s," % lua_string(meta["version"]),
        "    summary = {",
    ]
    for item in summary:
        lines.append("        %s," % lua_string(inline(item, html=False)))
    lines.append("    },")
    lines.append("    html = %s," % lua_string(to_html(body, folder, pictures)))
    lines.append("})")
    return "\n".join(lines) + "\n", pictures


def folders():
    names = sorted(name for name in os.listdir(NOTES) if os.path.isdir(os.path.join(NOTES, name)))
    for name in names:
        if not os.path.isfile(os.path.join(NOTES, name, "notes.md")):
            raise SystemExit("%s: a folder without notes.md (remove it, with its built/)" % name)
    return names


def build(check):
    stale = []
    for folder in folders():
        text, pictures = generate(folder)
        built = os.path.join(NOTES, folder, "built")
        outputs = [("notes.lua", text.encode("utf-8"))]
        for source, name, width, height in pictures:
            outputs.append((name + ".tga", tga(os.path.join(NOTES, folder, source), width, height)))
        for file, data in outputs:
            target = os.path.join(built, file)
            old = open(target, "rb").read() if os.path.exists(target) else None
            if old != data:
                stale.append(folder + "/built/" + file)
                if not check:
                    os.makedirs(built, exist_ok=True)
                    with open(target, "wb") as handle:
                        handle.write(data)
        # A file left from an earlier build (a picture no longer used)
        for file in sorted(os.listdir(built)) if os.path.isdir(built) else []:
            if file not in dict(outputs):
                stale.append(folder + "/built/" + file + " (unused)")
                if not check:
                    os.remove(os.path.join(built, file))
    if check and stale:
        raise SystemExit("out of date: " + ", ".join(stale) + " (run tools/whatsnew.py build)")


# PNG -> TGA ------------------------------------------------------------------------------------

def read_png(path):
    data = open(path, "rb").read()
    pos, chunks = 8, {}
    idat = b""
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            chunks["IHDR"] = body
        elif kind == b"IDAT":
            idat += body
        pos += 12 + length
    width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", chunks["IHDR"])
    if depth != 8 or color not in (2, 6) or interlace:
        raise SystemExit("%s: only 8-bit RGB/RGBA PNG without interlacing" % path)
    channels = 4 if color == 6 else 3
    raw = zlib.decompress(idat)
    stride = width * channels
    rows, previous, pos = [], bytearray(stride), 0
    for _ in range(height):
        kind = raw[pos]
        line = bytearray(raw[pos + 1:pos + 1 + stride])
        pos += 1 + stride
        for i in range(stride):
            left = line[i - channels] if i >= channels else 0
            up = previous[i]
            corner = previous[i - channels] if i >= channels else 0
            if kind == 1:
                line[i] = (line[i] + left) & 255
            elif kind == 2:
                line[i] = (line[i] + up) & 255
            elif kind == 3:
                line[i] = (line[i] + (left + up) // 2) & 255
            elif kind == 4:
                p = left + up - corner
                pa, pb, pc = abs(p - left), abs(p - up), abs(p - corner)
                line[i] = (line[i] + (left if pa <= pb and pa <= pc else up if pb <= pc else corner)) & 255
        rows.append([tuple(line[x * channels:x * channels + 3]) + ((line[x * channels + 3],) if channels == 4 else (255,)) for x in range(width)])
        previous = line
    return width, height, rows


def tga(source, width, height):
    """The PNG scaled to fit width x height, centred on transparency, as TGA bytes"""
    sw, sh, rows = read_png(source)
    scale = min(width / sw, height / sh)
    dw, dh = max(1, int(sw * scale)), max(1, int(sh * scale))
    ox, oy = (width - dw) // 2, (height - dh) // 2
    out = [[(0, 0, 0, 0)] * width for _ in range(height)]
    for y in range(dh):
        for x in range(dw):
            # area average over the source pixels this one covers
            x0, x1 = int(x / scale), max(int(x / scale) + 1, int((x + 1) / scale))
            y0, y1 = int(y / scale), max(int(y / scale) + 1, int((y + 1) / scale))
            if scale > 1:
                # Larger than the source: blend the four nearest source pixels
                fx, fy = max(0.0, (x + 0.5) / scale - 0.5), max(0.0, (y + 0.5) / scale - 0.5)
                ix, iy = min(int(fx), sw - 1), min(int(fy), sh - 1)
                jx, jy = min(ix + 1, sw - 1), min(iy + 1, sh - 1)
                tx, ty = fx - ix, fy - iy
                samples = [(rows[iy][ix], (1 - tx) * (1 - ty)), (rows[iy][jx], tx * (1 - ty)),
                           (rows[jy][ix], (1 - tx) * ty), (rows[jy][jx], tx * ty)]
            else:
                samples = [(rows[yy][xx], 1) for yy in range(y0, min(y1, sh)) for xx in range(x0, min(x1, sw))]
            # Colours weighted by alpha, so transparent pixels do not darken the edges
            weight = sum(w for _, w in samples) or 1
            alpha = sum(p[3] * w for p, w in samples)
            colour = [sum(p[i] * p[3] * w for p, w in samples) / alpha if alpha else 0 for i in range(3)]
            out[oy + y][ox + x] = tuple(int(round(c)) for c in colour) + (int(round(alpha / weight)),)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 8)
    body = bytearray()
    for row in reversed(out):
        for r, g, b, a in row:
            body += bytes((b, g, r, a))
    return header + bytes(body)


def main():
    if len(sys.argv) == 2 and sys.argv[1] in ("build", "check"):
        build(sys.argv[1] == "check")
    else:
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main()
