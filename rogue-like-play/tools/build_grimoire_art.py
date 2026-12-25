"""Turn the generated parchment into the grain of the bestiary's plates.

Reads art/ui/source/grimoire/paper_a.png (a flat face from Codex's image
generation) and writes art/ui/grimoire/paper.png, which the plate's shader
lays over its paper.

The output keeps only the face's detail, not its colour: the shader mixes
the theme's page_dark and page_light by the grain, so the paper's colours
stay the theme's and its words keep the contrast test_ui_theme checks. So
the face is
- flattened: a blurred copy is divided out, removing any light falloff the
  generation left, which would read as a lit patch on the page;
- turned to grey and normalised to a mid grey with a set spread
  (PAPER_CONTRAST); values are clipped to 0..1, the range the shader mixes
  over;
- scaled to the size it is shown at on the 1920x1080 screen.

The paper is laid once (it does not tile), so it need not be seamless.

	python tools/build_grimoire_art.py
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "art" / "ui" / "source" / "grimoire"
OUTPUT = ROOT / "art" / "ui" / "grimoire"

# Radius of the blur divided out to flatten the light, as a share of the width.
FLATTEN = 0.12
# Output size at 1920x1080.
PAPER_SIZE = (1608, 790)
# The spread of the grain round mid grey (one standard deviation). The paper
# is kept quiet so the ink reads everywhere.
PAPER_CONTRAST = 0.15


def grain(path: Path, size: tuple[int, int], contrast: float) -> Image.Image:
	face = Image.open(path).convert("RGB")
	# Cover the output's shape from the middle of the face.
	scale = max(size[0] / face.width, size[1] / face.height)
	face = face.resize((round(face.width * scale), round(face.height * scale)), Image.LANCZOS)
	left = (face.width - size[0]) // 2
	top = (face.height - size[1]) // 2
	face = face.crop((left, top, left + size[0], top + size[1]))
	grey = np.asarray(face.convert("L"), dtype=np.float64) / 255.0
	blurred = np.asarray(face.convert("L").filter(ImageFilter.GaussianBlur(size[0] * FLATTEN)), dtype=np.float64) / 255.0
	flat = grey / np.maximum(blurred, 1e-3)
	flat = (flat - flat.mean()) / max(flat.std(), 1e-6)
	out = np.clip(0.5 + flat * contrast, 0.0, 1.0)
	return Image.fromarray(np.round(out * 255.0).astype(np.uint8), "L")


def main() -> None:
	OUTPUT.mkdir(parents=True, exist_ok=True)
	grain(SOURCE / "paper_a.png", PAPER_SIZE, PAPER_CONTRAST).save(OUTPUT / "paper.png")
	print(f"wrote paper to {OUTPUT.relative_to(ROOT).as_posix()}")


if __name__ == "__main__":
	main()
