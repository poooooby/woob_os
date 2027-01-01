#!/usr/bin/env python3
"""The Casino's Pokémon -- the fighters, the racers, the tables' hosts, Midnight Masquerade's guests, the Cage's
cashier -- cut from PMD SpriteCollab (https://github.com/PMDCollab/SpriteCollab,
CC BY-NC 4.0; the Mystery Dungeon games' own sprites there are Chunsoft's).

    python tools/build_pmd.py [path to a SpriteCollab checkout]     (default: ../../SpriteCollab)

For every Pokémon in FIGHTERS / RACERS / HOSTS / GUESTS it takes one row of a few animations (facing right,
the window flips it for the other side; a host or guest faces the player where it stands), trims each row to what's drawn, stacks them into assets/pmd/<id>.png and writes
src/pmd_data.lua (each animation's place, frame size, how long each frame shows in 1/60 s, where the frame's
middle is, the Attack's hit frame; where the ground is under it), the faces (portraits) of STAFF and FACED, and
docs/sprite-credits.md (who drew each).
Nothing else of the checkout is read or shipped."""
import json
import os
import sys
import xml.etree.ElementTree as ET

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.dirname(ROOT)), "SpriteCollab")

# the fighters (National Dex numbers), then the racers (Rapidash and Ponyta, and their shiny coats)
FIGHTERS = [
    3, 6, 9, 25, 26, 34, 39, 52, 54, 57, 59, 62, 65, 68, 76, 80, 94, 95, 106, 107, 108, 112, 115, 123, 125,
    126, 127, 128, 129, 130, 131, 143, 149,
    154, 157, 160, 181, 185, 197, 202, 208, 212, 214, 217, 229, 237, 241, 248,
    254, 257, 260, 272, 286, 288, 289, 296, 297, 302, 303, 306, 308, 335, 336, 373, 376,
]
FIGHT_ANIMS = ["Idle", "Walk", "Attack", "Hurt", "Sleep", "Charge", "Hop"]
RACERS = [("78", "0078", None), ("78s", "0078/0000/0001", "0078"), ("77", "0077", None), ("77s", "0077/0000/0001", "0077")]
RACE_ANIMS = ["Idle", "Walk", "Hop"]
# the staff: the Cage's cashier (Persian ran the bank in the Mystery Dungeon games), its portraits (40 x 40
# faces, one under another in assets/pmd/<key>.png; each face an "animation" of one frame)
STAFF = [("53p", "0053")]
FACES = ["Normal", "Happy", "Joyous", "Surprised", "Worried", "Sigh", "Angry", "Inspired"]
RIGHT = 2  # the sheets' rows: down, down-right, right, up-right, up, up-left, left, down-left
DOWN = 0
# the tables' hosts: key, path, its animations (name, the row: facing the player or to the right), what it is.
# Rotom's forms are its subfolders 0001..0005 (Heat, Wash, Frost, Fan, Mow).
HOSTS = [
    ("marowak", "0105", [("Idle", DOWN), ("Swing", DOWN), ("Hop", DOWN), ("Attack", DOWN)], "Bone Club's host"),
    ("meowscarada", "0908", [("Idle", DOWN), ("Swing", DOWN), ("Hop", DOWN)], "Midnight Masquerade's dealer"),
    ("hitmontop", "0237", [("Idle", DOWN), ("Twirl", DOWN), ("Hop", DOWN)], "Rapid Spin's host"),
    ("passimian", "0766", [("Idle", DOWN), ("Hop", DOWN), ("Swing", DOWN)], "Flame Body Derby's announcer"),
    ("cinderace", "0815", [("Idle", DOWN), ("Hop", DOWN), ("Kick", DOWN)], "Flame Body Derby's announcer"),
    ("honchkrow", "0430", [("Idle", DOWN), ("Nod", DOWN), ("Pose", DOWN)], "Murder's Count's dealer"),
    ("murkrow", "0198", [("Idle", DOWN), ("Sit", DOWN), ("FlapAround", RIGHT), ("Float", RIGHT)], "Murder's Count's spotters"),
    ("rotom", "0479", [("Idle", DOWN), ("Walk", RIGHT), ("Attack", RIGHT), ("Charge", DOWN), ("Emit", DOWN), ("Hop", DOWN)],
     "Volt Switch Slots' host"),
    ("rotom_heat", "0479/0001", [("Idle", DOWN), ("Walk", RIGHT), ("Attack", RIGHT), ("Charge", DOWN)], "Volt Switch Slots"),
    ("rotom_wash", "0479/0002", [("Idle", DOWN), ("Walk", RIGHT), ("Attack", RIGHT), ("Charge", DOWN)], "Volt Switch Slots"),
    ("rotom_frost", "0479/0003", [("Idle", DOWN), ("Walk", RIGHT), ("Attack", RIGHT), ("Charge", DOWN)], "Volt Switch Slots"),
    ("rotom_fan", "0479/0004", [("Idle", DOWN), ("Walk", RIGHT), ("Attack", RIGHT), ("Charge", DOWN)], "Volt Switch Slots"),
    ("rotom_mow", "0479/0005", [("Idle", DOWN), ("Walk", RIGHT), ("Attack", RIGHT), ("Charge", DOWN)], "Volt Switch Slots"),
    ("gholdengo", "1000", [("Idle", DOWN), ("Hop", DOWN), ("Charge", DOWN), ("Swing", DOWN), ("Shoot", DOWN)], "the Prize Vault's keeper"),
    ("persian", "0053", [("Idle", DOWN), ("Hop", DOWN), ("Swing", DOWN), ("Charge", DOWN)], "the Cage's cashier"),
    ("meowth", "0052", [("Idle", DOWN), ("Walk", RIGHT), ("Hop", DOWN), ("Pose", DOWN)], "the lobby's guide"),
    ("hitmonchan", "0107", [("Idle", DOWN), ("Punch", RIGHT), ("Uppercut", RIGHT), ("Double", RIGHT), ("Hop", DOWN),
                            ("Charge", DOWN)], "the Dojo's sensei"),
]
# Midnight Masquerade's guests (National Dex numbers): sitting facing the player, and their faces
GUESTS = [571, 510, 553, 302, 65, 448, 395, 327, 143, 54, 202, 199, 115, 359]
# who has faces (portraits, 40 x 40 each, one under another in assets/pmd/<key>_f.png): the hosts (Murkrow none) and
# the guests; a face a Pokémon has no portrait for is left out (the window falls back to Normal)
PEOPLE_FACES = ["Normal", "Happy", "Joyous", "Surprised", "Worried", "Sigh", "Angry", "Inspired", "Determined",
                "Shouting", "Crying", "Stunned", "Pain"]
FACED = [(k, p, what) for k, p, _, what in HOSTS if k != "murkrow"] + [(f"g{d}", f"{d:04d}", "Midnight Masquerade's guest")
                                                                        for d in GUESTS]


def anim_data(folder):
    """AnimData.xml -> { name: { w, h, durations, hit, copyOf } }, the shadow's size."""
    tree = ET.parse(os.path.join(folder, "AnimData.xml"))
    out = {}
    for a in tree.getroot().find("Anims"):
        name = a.findtext("Name")
        copy = a.findtext("CopyOf")
        if copy:
            out[name] = {"copyOf": copy}
            continue
        out[name] = {
            "w": int(a.findtext("FrameWidth")), "h": int(a.findtext("FrameHeight")),
            "d": [int(d.text) for d in a.find("Durations")],
            "hit": a.findtext("HitFrame"),
        }
    return out, int(tree.getroot().findtext("ShadowSize") or 1)


def resolve(data, name):
    seen = set()
    while name in data and "copyOf" in data[name] and name not in seen:
        seen.add(name)
        name = data[name]["copyOf"]
    return name if name in data and "copyOf" not in data[name] else None


def row_of(sheet, info, want=RIGHT):
    rows = sheet.height // info["h"]
    return want if rows > want else 0


def cut(folder, base, data, name, want=RIGHT):
    """One animation's row, trimmed -> (image, record) or None."""
    real = resolve(data, name)
    if not real:
        return None
    path = os.path.join(folder, real + "-Anim.png")
    if not os.path.exists(path) and base:
        path = os.path.join(base, real + "-Anim.png")
    if not os.path.exists(path):
        return None
    info = data[real]
    sheet = Image.open(path).convert("RGBA")
    fw, fh, n = info["w"], info["h"], len(info["d"])
    row = row_of(sheet, info, want)
    strip = sheet.crop((0, row * fh, fw * n, (row + 1) * fh))
    # the box every frame's drawing fits in
    box = None
    for i in range(n):
        b = strip.crop((i * fw, 0, (i + 1) * fw, fh)).getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    if box is None:
        return None
    cw, ch = box[2] - box[0], box[3] - box[1]
    out = Image.new("RGBA", (cw * n, ch), (0, 0, 0, 0))
    for i in range(n):
        out.paste(strip.crop((i * fw + box[0], box[1], i * fw + box[2], box[3])), (i * cw, 0))
    rec = {"w": cw, "h": ch, "n": n, "d": info["d"], "ox": box[0] - fw // 2, "oy": box[1] - fh // 2}
    if info.get("hit") is not None:
        rec["hit"] = int(info["hit"])
    return out, rec


def ground(folder, base, data, want=RIGHT):
    """Where the shadow sits under the frame's middle (Idle, facing right): dx, dy."""
    real = resolve(data, "Idle")
    for f in (folder, base):
        if not f or not real:
            continue
        path = os.path.join(f, real + "-Shadow.png")
        if os.path.exists(path):
            info = data[real]
            sheet = Image.open(path).convert("RGBA")
            row = row_of(sheet, info, want)
            b = sheet.crop((0, row * info["h"], info["w"], (row + 1) * info["h"])).getbbox()
            if b:
                return (b[0] + b[2]) // 2 - info["w"] // 2, (b[1] + b[3]) // 2 - info["h"] // 2
    return 0, 8


def names_of():
    """credit_names.txt: the Discord id -> the name to show."""
    out = {}
    with open(os.path.join(SRC, "credit_names.txt"), encoding="utf-8") as f:
        next(f)
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) >= 2:
                out[parts[1]] = parts[0] or parts[1]
    return out


def credit_of(tracker, path, names):
    node = tracker[path.split("/")[0]]
    for part in path.split("/")[1:]:
        node = node["subgroups"][part]
    c = node["sprite_credit"]
    who = [c.get("primary")] + list(c.get("secondary") or [])
    return node, [names.get(w, w) for w in who if w]


def lua(v, depth=0):
    if isinstance(v, dict):
        return "{ " + ", ".join(f"{k} = {lua(x)}" for k, x in v.items()) + " }"
    if isinstance(v, list):
        return "{ " + ", ".join(lua(x) for x in v) + " }"
    if isinstance(v, str):
        return json.dumps(v)
    return str(v)


def main():
    out_dir = os.path.join(ROOT, "assets", "pmd")
    os.makedirs(out_dir, exist_ok=True)
    for old in os.listdir(out_dir):
        if old.endswith(".png"):
            os.remove(os.path.join(out_dir, old))
    tracker = json.load(open(os.path.join(SRC, "tracker.json"), encoding="utf-8"))
    names = names_of()
    jobs = [(str(d), f"{d:04d}", None, [(a, RIGHT) for a in FIGHT_ANIMS], ("Idle", "Walk"), None) for d in FIGHTERS] + \
        [(k, p, b, [(a, RIGHT) for a in RACE_ANIMS], ("Idle", "Walk"), None) for k, p, b in RACERS] + \
        [(k, p, None, a, ("Idle",), what) for k, p, a, what in HOSTS] + \
        [(f"g{d}", f"{d:04d}", None, [("Idle", DOWN)], ("Idle",), "Midnight Masquerade's guest") for d in GUESTS]
    records, credits, total = [], [], 0
    for key, path, base, anims, need, what in jobs:
        folder = os.path.join(SRC, "sprite", *path.split("/"))
        base_folder = os.path.join(SRC, "sprite", base) if base else None
        xml_folder = folder if os.path.exists(os.path.join(folder, "AnimData.xml")) else base_folder
        data, shadow = anim_data(xml_folder)
        strips, recs = [], {}
        for name, want in anims:
            got = cut(folder, base_folder, data, name, want)
            if got:
                strips.append((name, got[0]))
                recs[name] = got[1]
        missing = [a for a in need if a not in recs]
        if missing:
            print(f"!! {key}: no {missing}, left out")
            continue
        w = max(s.width for _, s in strips)
        h = sum(s.height for _, s in strips)
        sheet = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        y = 0
        for name, s in strips:
            sheet.paste(s, (0, y))
            recs[name]["y"] = y
            y += s.height
        file = f"assets/pmd/{key}.png"
        # (few colours each: a palette where it fits, else as it is)
        small = sheet
        if len(sheet.getcolors(maxcolors=1 << 16) or []) and len(sheet.getcolors(maxcolors=1 << 16)) <= 256:
            small = sheet.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
            if small.convert("RGBA").tobytes() != sheet.tobytes():
                small = sheet
        small.save(os.path.join(ROOT, file), optimize=True)
        total += os.path.getsize(os.path.join(ROOT, file))
        gx, gy = ground(folder, base_folder, data, dict(anims).get("Idle", RIGHT))
        node, who = credit_of(tracker, path, names)
        dex = int(path.split("/")[0])
        label = tracker[path.split("/")[0]]["name"]
        if "/" in path and what:
            label = label + " (" + (node.get("name") or path) + ")"
        if what:
            label = label + " (" + what + ")"
        elif key.endswith("s"):
            label = label + " (shiny)"
        records.append((key, {"file": file, "dex": dex, "w": w, "h": h, "gx": gx, "gy": gy, "shadow": shadow, "anims": recs}))
        credits.append((dex, label, who))

    # the portraits: each face a row of one 40 x 40 frame (the Cage's cashier under its own key; the hosts' and
    # guests' as <key>_f)
    portraits = [(key, path, FACES, "the Cage's cashier, portraits") for key, path in STAFF] + \
        [(key + "_f", path, PEOPLE_FACES, what + ", portraits") for key, path, what in FACED]
    for pkey, path, faces_wanted, what in portraits:
        folder = os.path.join(SRC, "portrait", *path.split("/"))
        faces = [(f, Image.open(os.path.join(folder, f + ".png")).convert("RGBA")) for f in faces_wanted
                 if os.path.exists(os.path.join(folder, f + ".png"))]
        if not faces:
            print(f"!! {pkey}: no portraits")
            continue
        sheet = Image.new("RGBA", (40, 40 * len(faces)), (0, 0, 0, 0))
        recs = {}
        for i, (f, im) in enumerate(faces):
            sheet.paste(im.crop((0, 0, 40, 40)), (0, i * 40))
            recs[f] = {"w": 40, "h": 40, "n": 1, "d": [60], "ox": -20, "oy": -40, "y": i * 40}
        file = f"assets/pmd/{pkey}.png"
        sheet.save(os.path.join(ROOT, file), optimize=True)
        total += os.path.getsize(os.path.join(ROOT, file))
        node = tracker[path.split("/")[0]]
        sub = node
        for part in path.split("/")[1:]:
            sub = sub["subgroups"][part]
        c = sub["portrait_credit"]
        who = [names.get(w, w) for w in [c.get("primary")] + list(c.get("secondary") or []) if w]
        dex = int(path.split("/")[0])
        label = node["name"] + (" (" + sub["name"] + ")" if sub is not node and sub.get("name") else "")
        records.append((pkey, {"file": file, "dex": dex, "w": 40, "h": 40 * len(faces), "gx": 0, "gy": 0, "shadow": 0,
                               "anims": recs}))
        credits.append((dex, label + " (" + what + ")", who))

    with open(os.path.join(ROOT, "src", "pmd_data.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("-- Made by tools/build_pmd.py from PMD SpriteCollab: don't edit. Each sprite's sheet and its animations\n")
        f.write("-- (a row of frames facing right: y its top in the sheet, w x h a frame, n frames, d how long each shows\n")
        f.write("-- in 1/60 s, ox / oy the frame's corner from the Pokémon's middle, hit the Attack's hit frame from 0),\n")
        f.write("-- gx / gy the ground under its middle, shadow 0..2 its size.\nreturn {\n")
        for key, rec in records:
            f.write(f"  [{json.dumps(key)}] = {{ file = {json.dumps(rec['file'])}, dex = {rec['dex']}, w = {rec['w']}, h = {rec['h']}, "
                    f"gx = {rec['gx']}, gy = {rec['gy']}, shadow = {rec['shadow']},\n    anims = {{\n")
            for name, a in rec["anims"].items():
                f.write(f"      {name} = {lua(a)},\n")
            f.write("    } },\n")
        f.write("}\n")

    with open(os.path.join(ROOT, "docs", "sprite-credits.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("# The Casino's sprites\n\n")
        f.write("The Pokémon in the Casino -- Bone Club's fighters, Flame Body Derby's racers, the tables' hosts, Midnight "
                "Masquerade's guests and the Cage's cashier -- are from [PMD SpriteCollab](https://github.com/PMDCollab/SpriteCollab) "
                "([sprites.pmdcollab.org](https://sprites.pmdcollab.org/)), used under "
                "[CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). One row of a few animations was cut "
                "from each sheet and trimmed; nothing was redrawn. CHUNSOFT marks a sprite from the Pokémon Mystery "
                "Dungeon games themselves.\n\n[← Back to the README](../README.md)\n\n| No. | Pokémon | Sprite by |\n| --- | --- | --- |\n")
        for dex, label, who in sorted(credits, key=lambda c: (c[0], c[1])):
            f.write(f"| {dex:03d} | {label} | {', '.join(who)} |\n")
    print(f"{len(records)} sprites, {total / 1024:.0f} KB")


if __name__ == "__main__":
    main()
