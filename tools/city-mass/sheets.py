"""SKETCH TOOL. Labelled sheets, one per camera: python tools/city-mass/sheets.py <picture dir> <out dir> <layout> [...]

Writes buildings-<view>.jpg with the layouts side by side (two rows from four on), plus buildings-plan and -inside.
"""
import json, os, sys
from PIL import Image, ImageDraw
from render import HERE, ROOT, font

GAP, HEAD, FOOT = 14, 64, 40


def sheet(tiles, title, note, out):
    # tiles: (label, picture)
    cols = 2 if len(tiles) == 4 else len(tiles)
    w = 1200 if cols < 3 else 1000
    pics = [(l, p.resize((w, round(p.height * w / p.width)), Image.LANCZOS)) for l, p in tiles]
    h = max(p.height for _, p in pics)
    rows = -(-len(pics) // cols)
    S = Image.new("RGB", (cols * (w + GAP) + GAP, HEAD + rows * (h + GAP) + FOOT), (14, 16, 20))
    d = ImageDraw.Draw(S)
    d.text((GAP, HEAD / 2), title, font=font(34), fill=(240, 240, 240), anchor="lm")
    for i, (label, p) in enumerate(pics):
        x, y = GAP + i % cols * (w + GAP), HEAD + i // cols * (h + GAP)
        S.paste(p, (x, y))
        f = font(38)
        box = d.textbbox((x + 26, y + 20), label, font=f)
        d.rectangle([x + 10, y + 10, box[2] + 16, box[3] + 12], fill=(255, 204, 64))
        d.text((x + 26, y + 20), label, font=f, fill=(16, 18, 22))
    d.text((GAP, S.height - FOOT / 2), note, font=font(20, False), fill=(170, 176, 184), anchor="lm")
    S.save(out, quality=90)
    print(out)


if __name__ == "__main__":
    src, dst, names = sys.argv[1], sys.argv[2], sys.argv[3:]
    word = os.environ.get("MASS_NAME", "buildings")
    os.makedirs(dst, exist_ok=True)
    title = {n: json.load(open(f"{ROOT}/build/mass/{n}.json"))["title"] for n in names}
    views = json.load(open(HERE + "/cameras.json"))["views"]
    note = "Block models, offline picture: not the game's light and not finished art."
    for v in views + [{"id": "plan", "label": "Plan from above, same scale"}, {"id": "inside", "label": "Inside a building people fight over (red walls break, dark steel is reinforced, pink is a portal place)"}]:
        tiles = [(title[n], Image.open(f"{src}/{n}-{v['id']}.jpg")) for n in names if os.path.exists(f"{src}/{n}-{v['id']}.jpg")]
        if tiles:
            same = v["id"] != "inside" and not (set(v.get("own", {})) & set(names))
            sheet(tiles, v["label"], note + (" Same camera in every picture." if same else ""), f"{dst}/{word}-{v['id']}.jpg")
