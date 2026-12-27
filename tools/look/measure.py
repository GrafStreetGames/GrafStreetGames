"""Measures the light and colour of a picture and compares a capture with a target frame.

    python3 tools/look/measure.py show picture.png [...]
    python3 tools/look/measure.py target <name> picture.png      stores the numbers in targets.json
    python3 tools/look/measure.py compare <name> capture.png     capture against the stored target
    python3 tools/look/measure.py sheet out.png a.png b.png      side by side, for looking
    python3 tools/look/measure.py patch picture.png x y w h      middle brightness of one rectangle, in its own pixels

Every picture except for patch is cropped to 16:9 from the centre and scaled to 960 x 540 first.
"show" and "compare" also print the light rule of docs/ART_DIRECTION.md: dark, soft and bright shares.
"""

import json
import pathlib
import sys

import numpy as np
from PIL import Image

SIZE = (960, 540)
LUMINANCE = [0.2126, 0.7152, 0.0722]
# Shares in percent, from docs/ART_DIRECTION.md: dark is below 64, bright is above 130.
RULE = {"dark": (60, 80), "soft": (15, 35), "bright": (3, 10)}
PERCENTILES = (5, 25, 50, 75, 95, 99)
COLOURS = 6
TARGETS = pathlib.Path(__file__).with_name("targets.json")


def load(path: str) -> Image.Image:
    image = Image.open(path).convert("RGB")
    width, height = image.size
    if width * 9 > height * 16:
        crop = height * 16 // 9
        left = (width - crop) // 2
        image = image.crop((left, 0, left + crop, height))
    else:
        crop = width * 9 // 16
        top = (height - crop) // 2
        image = image.crop((0, top, width, top + crop))
    return image.resize(SIZE, Image.BOX)


def main_colours(pixels: np.ndarray) -> list:
    """k-means from fixed starting points, so the same picture always gives the same answer."""
    sample = pixels[::23]
    order = np.argsort(sample.sum(axis=1))
    spots = np.linspace(0.02, 0.995, COLOURS)
    centres = sample[order[(spots * (len(sample) - 1)).astype(int)]].copy()
    for _ in range(30):
        distance = ((sample[:, None, :] - centres[None, :, :]) ** 2).sum(axis=2)
        nearest = distance.argmin(axis=1)
        for index in range(COLOURS):
            members = sample[nearest == index]
            if len(members):
                centres[index] = members.mean(axis=0)
    share = np.bincount(nearest, minlength=COLOURS) / len(sample) * 100
    ranked = np.argsort(-share)
    return [[*(int(round(v)) for v in centres[i]), round(float(share[i]), 1)] for i in ranked]


def measure(path: str) -> dict:
    grid = np.asarray(load(path)).astype(float)
    light = grid @ LUMINANCE
    high, low = grid.max(axis=2), grid.min(axis=2)
    saturation = np.where(high > 0, (high - low) / np.maximum(high, 1), 0)
    bright = light > 130
    edges = np.abs(np.diff(light, axis=1)).mean()
    result = {f"p{p}": round(float(np.percentile(light, p)), 1) for p in PERCENTILES}
    result |= {
        "black<12 %": round(float((light < 12).mean() * 100), 1),
        "dark<24 %": round(float((light < 24).mean() * 100), 1),
        "mid 64-130 %": round(float(((light >= 64) & (light < 130)).mean() * 100), 1),
        "bright>130 %": round(float(bright.mean() * 100), 1),
        "saturation": round(float(saturation.mean()), 3),
        "sat of bright": round(float(saturation[bright].mean()), 3) if bright.any() else 0.0,
        "edges": round(float(edges), 2),
    }
    for name, band in zip(("top", "middle", "bottom"), np.array_split(grid, 3)):
        result[f"{name} rgb"] = [int(v) for v in np.median(band.reshape(-1, 3), axis=0)]
    result["colours"] = main_colours(grid.reshape(-1, 3))
    return result


def light_rule(numbers: dict) -> str:
    soft, bright = numbers["mid 64-130 %"], numbers["bright>130 %"]
    shares = {"dark": 100 - soft - bright, "soft": soft, "bright": bright}
    parts = []
    for name, (low, high) in RULE.items():
        verdict = "ok" if low <= shares[name] <= high else f"OUTSIDE {low}-{high}"
        parts.append(f"{name} {shares[name]:.1f}% {verdict}")
    return "light rule: " + ", ".join(parts)


def main() -> None:
    command, *rest = sys.argv[1:] or ["help"]
    targets = json.loads(TARGETS.read_text()) if TARGETS.exists() else {}
    if command == "show":
        for path in rest:
            print(path)
            numbers = measure(path)
            for key, value in numbers.items():
                print(f"  {key:14} {value}")
            print(" ", light_rule(numbers))
    elif command == "target":
        targets[rest[0]] = measure(rest[1])
        TARGETS.write_text(json.dumps(targets, indent=1) + "\n")
    elif command == "compare":
        want, have = targets[rest[0]], measure(rest[1])
        print(f"{'':14} {'target':>18} {'capture':>18} {'difference':>18}")
        for key, value in have.items():
            if key == "colours":
                continue
            goal = want[key]
            if isinstance(value, list):
                gap = [a - b for a, b in zip(value, goal)]
            else:
                gap = f"{value - goal:+.3g}"
            print(f"{key:14} {goal!s:>18} {value!s:>18} {gap!s:>18}")
        print("main colours (r, g, b, share %)\n  target ", want["colours"], "\n  capture", have["colours"])
        print(light_rule(have))
    elif command == "patch":
        x, y, w, h = (int(v) for v in rest[1:])
        pixels = np.asarray(Image.open(rest[0]).convert("RGB").crop((x, y, x + w, y + h))).astype(float)
        print(round(float(np.median(pixels @ LUMINANCE)), 1))
    elif command == "sheet":
        pictures = [load(path) for path in rest[1:]]
        sheet = Image.new("RGB", (SIZE[0] * 2, SIZE[1] * ((len(pictures) + 1) // 2)))
        for index, picture in enumerate(pictures):
            sheet.paste(picture, (index % 2 * SIZE[0], index // 2 * SIZE[1]))
        sheet.save(rest[0])
    else:
        print(__doc__)


if __name__ == "__main__":
    main()
