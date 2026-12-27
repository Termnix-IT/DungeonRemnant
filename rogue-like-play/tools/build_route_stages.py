"""Build the route's event objects from their generated pictures.

art/ui/route/source/prop_<name>.png is an object standing on its base (an
event's: altar, curse, merchant, shelf, spring) on a flat magenta (#FF00FF)
background. This keys the magenta out, trims each to what is painted, scales
it to PROP_HEIGHT and writes art/ui/route/prop_<name>.png.

	python tools/build_route_stages.py              # everything
	python tools/build_route_stages.py prop_altar
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

from image_boards import key_out

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "art" / "ui" / "route" / "source"
OUTPUT = ROOT / "art" / "ui" / "route"
PROPS = ["prop_altar", "prop_curse", "prop_merchant", "prop_shelf", "prop_spring"]
PROP_HEIGHT = 260


def keyed(name: str) -> Image.Image:
	image = key_out(Image.open(SOURCE / f"{name}.png"), 2)
	box = image.getchannel("A").point(lambda value: 255 if value > 24 else 0).getbbox()
	return image.crop(box)


def build(name: str) -> Path:
	image = keyed(name)
	size = (round(image.width * PROP_HEIGHT / image.height), PROP_HEIGHT)
	target = OUTPUT / f"{name}.png"
	image.resize(size, Image.Resampling.LANCZOS).save(target)
	return target


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument("names", nargs="*", choices=PROPS)
	for name in parser.parse_args().names or PROPS:
		target = build(name)
		with Image.open(target) as built:
			print(f"{target.relative_to(ROOT)}: {built.width}x{built.height}")


if __name__ == "__main__":
	main()
