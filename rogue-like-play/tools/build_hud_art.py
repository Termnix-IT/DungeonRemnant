"""Build the fight HUD's painted parts from their generated pictures.

The pictures in art/ui/source/ were made with Codex's image generation (see
docs/絵の制作記録/拠点とUIの絵.md): the key caps, the notice band at the screen's
top edge, the level-up cards' rank pips and the result's seals, all painted
on flat magenta (#FF00FF). This keys the backdrop out, cuts each part and
scales it to the size the game draws it, writing art/ui/hud/*.png. The
nine-patch margins in ui/theme/dungeon_theme.tres follow the sizes printed
here; update them whenever a picture changes.

	python tools/build_hud_art.py
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

from image_boards import key_out

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "art" / "ui" / "source"
OUTPUT = ROOT / "art" / "ui" / "hud"
SPILL_REACH = 2
# Key caps: drawn this tall (two pixels more than a line of 16px text).
CAP_HEIGHT = 30
# The notice band: notice_band.png holds two bands, one above the other; the
# game draws the upper one, with blue gems, this tall.
NOTICE_HEIGHT = 80
PIP_WIDTH = 24
# The seal over a run's result, at twice the size it is drawn.
SEAL_SIZE = 240


def keyed(name: str) -> Image.Image:
	return key_out(Image.open(SOURCE / name), SPILL_REACH)


def trim(image: Image.Image) -> Image.Image:
	box = image.getchannel("A").point(lambda value: 255 if value > 8 else 0).getbbox()
	return image.crop(box)


def runs(filled: np.ndarray, gap: int) -> list[tuple[int, int]]:
	"""The spans of filled lines, joining spans parted by fewer than gap."""
	spans: list[list[int]] = []
	for index in np.flatnonzero(filled):
		if spans and index - spans[-1][1] <= gap:
			spans[-1][1] = index + 1
		else:
			spans.append([int(index), int(index) + 1])
	return [(start, end) for start, end in spans]


def pieces(image: Image.Image, gap: int = 12) -> list[list[Image.Image]]:
	"""The parts of a picture, row by row, each trimmed to what it holds.

	Parts are found by the clear rows and columns between them, so a part
	may reach past an even share of the picture (the crossed swords do)."""
	alpha = np.asarray(image.getchannel("A")) > 8
	found: list[list[Image.Image]] = []
	for top, bottom in runs(alpha.any(axis=1), gap):
		band = alpha[top:bottom]
		found.append([trim(image.crop((left, top, right, bottom))) for left, right in runs(band.any(axis=0), gap)])
	return found


def scaled(image: Image.Image, factor: float) -> Image.Image:
	size = (max(1, round(image.width * factor)), max(1, round(image.height * factor)))
	return image.resize(size, Image.Resampling.LANCZOS)


def fit(image: Image.Image, extent: int) -> Image.Image:
	"""Scaled to fit a square of extent pixels, centred on a clear square."""
	factor = extent / max(image.size)
	small = scaled(image, factor)
	square = Image.new("RGBA", (extent, extent))
	square.alpha_composite(small, ((extent - small.width) // 2, (extent - small.height) // 2))
	return square


def save(image: Image.Image, name: str) -> None:
	OUTPUT.mkdir(parents=True, exist_ok=True)
	image.save(OUTPUT / f"{name}.png")
	print(f"{name}.png {image.size}")


def build() -> None:
	[[normal, active]] = pieces(keyed("key_caps.png"))
	for image, name in ((normal, "key_cap"), (active, "key_cap_active")):
		save(scaled(image, CAP_HEIGHT / image.height), name)
	[[empty, full]] = pieces(keyed("ability_pips.png"))
	for image, name in ((empty, "pip_empty"), (full, "pip_full")):
		save(scaled(image, PIP_WIDTH / image.width), name)
	[seals] = pieces(keyed("result_seals.png"))
	for image, name in zip(seals, ("seal_clear", "seal_return", "seal_defeat"), strict=True):
		save(fit(image, SEAL_SIZE), name)
	[[usual], _warning] = pieces(keyed("notice_band.png"))
	save(scaled(usual, NOTICE_HEIGHT / usual.height), "notice_band")


if __name__ == "__main__":
	build()
