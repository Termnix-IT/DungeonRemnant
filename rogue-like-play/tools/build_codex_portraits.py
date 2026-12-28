"""Cut the bestiary's standing portraits from their painted sources.

Each source in art/enemies/codex/source/<visual id>.png is one foe painted
whole, turned three-quarters toward the image's left, on a transparent
canvas (or flat magenta, keyed out here). It is cut to its opaque extent
with a little margin and shrunk to at most HEIGHT px tall as
art/enemies/codex/<visual id>.png, which the bestiary stands on its stage
(EnemySprites.codex_portrait()). Its import makes mipmaps, since the
stage draws it smaller than this.

From each portrait its face is cut too, as art/enemies/codex/icons/<visual id>.png
(EnemySprites.codex_icon()): the part that tells the foe apart at a glance (a
head; the eye or the mouth of a foe with no head), masked to a circle, for the
row of faces at the foot of the bestiary. For a foe not met its whole figure is
laid in the circle as a shape alone, icons/<visual id>_shape.png.

	python tools/build_codex_portraits.py [visual id ...]
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw

from image_boards import key_out

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "art" / "enemies" / "codex"
# About the tallest the stage draws it at 1920x1080 (about 600 px).
HEIGHT = 640
# Clear pixels kept round the figure, as a share of the cut's height.
MARGIN = 0.02
# Alpha below this is the generator's faint haze, not the figure.
HAZE = 24
# Pixels across an icon; the largest the bestiary draws one at 1920x1080 is 72.
ICON = 112
# How much of the circle's width a shape's corners may reach.
SHAPE = 0.9
# Where each icon is cut: its centre (shares of the figure's width and height)
# and its side (a share of its height).
CROPS = {
	"basic": (0.36, 0.24, 0.46),
	"moss_sentinel": (0.38, 0.22, 0.42),
	"skeleton": (0.38, 0.15, 0.28),
	"wraith": (0.37, 0.2, 0.36),
	"wisp": (0.42, 0.6, 0.5),
	"bell": (0.5, 0.6, 0.72),
	"fast": (0.25, 0.48, 0.95),
	"gale_rat": (0.22, 0.55, 0.62),
	"proximity": (0.29, 0.45, 0.9),
	"spore_swell": (0.27, 0.55, 0.95),
	"turret": (0.36, 0.3, 0.6),
	"summoner": (0.5, 0.45, 0.85),
	"charge": (0.22, 0.58, 0.6),
	"boss_spore_cannon": (0.22, 0.55, 0.45),
	"boss_gale_warden": (0.4, 0.2, 0.38),
	"boss_stone_gate": (0.42, 0.33, 0.42),
	"boss": (0.35, 0.2, 0.42),
	"boss_cannon_watcher": (0.35, 0.34, 0.5),
	"boss_ruin_king": (0.48, 0.2, 0.36),
	"boss_gale_wolf_king": (0.2, 0.58, 0.55),
	"boss_summoning_priest": (0.36, 0.42, 0.34),
	"boss_master_of_echoes": (0.46, 0.19, 0.27),
}


def is_magenta(image: Image.Image) -> bool:
	rgba = np.asarray(image.convert("RGBA")).astype(int)
	if rgba[..., 3].min() < 250:
		return False
	edge = np.concatenate([rgba[0], rgba[-1], rgba[:, 0], rgba[:, -1]])
	return bool(np.median(edge[:, 0]) > 200 and np.median(edge[:, 1]) < 80 and np.median(edge[:, 2]) > 200)


def build(source: Path) -> None:
	image = Image.open(source).convert("RGBA")
	if is_magenta(image):
		image = key_out(image, 6)
	pixels = np.asarray(image).copy()
	pixels[pixels[..., 3] < HAZE, 3] = 0
	image = Image.fromarray(pixels)
	box = image.getchannel("A").getbbox()
	if box is None:
		print(f"Skipped {source.name}: nothing opaque")
		return
	cut = image.crop(box)
	pad = round(cut.height * MARGIN)
	framed = Image.new("RGBA", (cut.width + pad * 2, cut.height + pad * 2))
	framed.paste(cut, (pad, pad))
	if framed.height > HEIGHT:
		width = max(2, round(framed.width * HEIGHT / framed.height))
		framed = framed.resize((width, HEIGHT), Image.LANCZOS)
	target = FOLDER / source.name
	framed.save(target)
	print(f"Saved {target.name} ({framed.width}x{framed.height})")
	build_icon(framed, source.stem)


def build_icon(portrait: Image.Image, name: str) -> None:
	figure = portrait.crop(portrait.getchannel("A").getbbox())
	across, down, share = CROPS[name]
	side = max(1, round(share * figure.height))
	left = round(across * figure.width) - side // 2
	top = round(down * figure.height) - side // 2
	icon = figure.crop((left, top, left + side, top + side)).resize((ICON, ICON), Image.LANCZOS)
	# Drawn large and shrunk, so the circle's edge is smooth.
	circle = Image.new("L", (ICON * 4, ICON * 4))
	ImageDraw.Draw(circle).ellipse((0, 0, ICON * 4 - 1, ICON * 4 - 1), fill=255)
	icon.putalpha(ImageChops.multiply(icon.getchannel("A"), circle.resize((ICON, ICON), Image.LANCZOS)))
	target = FOLDER / "icons" / f"{name}.png"
	target.parent.mkdir(exist_ok=True)
	icon.save(target)
	# The figure's box laid in the circle, corner to corner.
	reach = SHAPE * ICON / (figure.width ** 2 + figure.height ** 2) ** 0.5
	small = figure.getchannel("A").resize((max(1, round(figure.width * reach)), max(1, round(figure.height * reach))), Image.LANCZOS)
	shape = Image.new("L", (ICON, ICON))
	shape.paste(small, ((ICON - small.width) // 2, (ICON - small.height) // 2))
	black = Image.new("RGBA", (ICON, ICON))
	black.putalpha(shape)
	black.save(FOLDER / "icons" / f"{name}_shape.png")


def main() -> None:
	wanted = set(sys.argv[1:])
	for source in sorted((FOLDER / "source").glob("*.png")):
		name = source.stem
		if wanted and name not in wanted:
			continue
		build(source)


if __name__ == "__main__":
	main()
