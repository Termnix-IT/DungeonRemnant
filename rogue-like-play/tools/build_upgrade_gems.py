"""Build the gems of an upgrade's ranks (ui/upgrade_tree.gd, draw_gems).

From the boon cards' pips (art/ui/source/ability_pips.png, on flat magenta)
this writes, into art/ui/upgrade/, gem_empty.png a socket, gem_full.png one
held, and gem_next.png the one the echo can set.

    python tools/build_upgrade_gems.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art/ui/upgrade"
GEM_HEIGHT = 48


def pixels(path):
	return np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255.0


def keyed(path):
	"""A picture on magenta as colour and alpha, the magenta taken out of its edges."""
	colour = pixels(path)
	red, green, blue = colour[..., 0], colour[..., 1], colour[..., 2]
	spill = np.clip(np.minimum(red, blue) - green, 0, 1)
	alpha = np.clip(1.0 - spill * 1.15, 0, 1)
	alpha[alpha < 0.08] = 0.0
	clean = colour.copy()
	clean[..., 0] = np.minimum(red, green + np.maximum(0, red - blue) + 0.02)
	clean[..., 2] = np.minimum(blue, green + np.maximum(0, blue - red) + 0.02)
	return clean, alpha


def shrunk(colour, alpha, size):
	"""A picture resized with its colour weighed by its alpha, so no dark rim creeps in."""
	stack = np.dstack([np.clip(colour, 0, 1) * (alpha[..., None] > 0), np.clip(alpha, 0, 1)])
	image = Image.fromarray((stack * 255.0 + 0.5).astype(np.uint8), "RGBA")
	return image.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def build_gems():
	colour, alpha = keyed(ROOT / "art/ui/source/ability_pips.png")
	half = colour.shape[1] // 2
	halves = [(colour[:, :half], alpha[:, :half]), (colour[:, half : half * 2], alpha[:, half : half * 2])]
	made = {"gem_empty.png": halves[0], "gem_full.png": halves[1]}
	# The gem in the echo's blue: only the stone turns, its socket stays.
	stone, seen = halves[1]
	inside = np.argwhere(seen > 0.5)
	(top, left), (bottom, right) = inside.min(axis=0), inside.max(axis=0)
	down, across = np.mgrid[0 : seen.shape[0], 0 : seen.shape[1]].astype(np.float32)
	far = np.abs(across - (left + right) / 2) / ((right - left) * 0.375) + np.abs(down - (top + bottom) / 2) / ((bottom - top) * 0.335)
	apart = np.clip((1.0 - far) * 40.0, 0, 1)[..., None]
	light = stone.max(axis=2, keepdims=True) * 0.55 + stone.mean(axis=2, keepdims=True) * 0.6
	blue = light * np.array([0.36, 0.66, 1.1], np.float32) + np.clip(stone[..., 2:] - 0.5, 0, 1) * 0.7
	made["gem_next.png"] = (stone * (1 - apart) + np.clip(blue, 0, 1) * apart, seen)
	for name, (part, shown) in made.items():
		rows = np.where(shown.max(axis=1) > 0.5)[0]
		columns = np.where(shown.max(axis=0) > 0.5)[0]
		cut = np.s_[rows[0] : rows[-1] + 1, columns[0] : columns[-1] + 1]
		tall, wide = shown[cut].shape
		shrunk(part[cut], shown[cut], (round(GEM_HEIGHT * wide / tall), GEM_HEIGHT)).save(OUT / name, optimize=True)


if __name__ == "__main__":
	build_gems()
