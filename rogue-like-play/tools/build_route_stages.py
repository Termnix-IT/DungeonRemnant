"""Build the route's event objects from their generated pictures.

art/ui/route/source/prop_<name>.png is an object standing on its base (an
event's: altar, curse, merchant, shelf, spring) on a flat magenta (#FF00FF)
background. This keys the magenta out, trims each to what is painted, scales
it to PROP_HEIGHT and writes art/ui/route/prop_<name>.png (what stands in the
gate), and to PLACE_HEIGHT as place_<name>.png (what she stands before, once in
it). The hall behind all of them, place_hall.png, is cut from inside_event.png.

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
PLACE_HEIGHT = 720
# The part of the gate's inside seen behind a place: the foot of its far wall,
# the steps and the floor.
HALL = "place_hall"
HALL_BOX = (304, 812, 1016, 1213)


def keyed(name: str) -> Image.Image:
	image = key_out(Image.open(SOURCE / f"{name}.png"), 2)
	box = image.getchannel("A").point(lambda value: 255 if value > 24 else 0).getbbox()
	return image.crop(box)


def build(name: str) -> list[Path]:
	if name == HALL:
		target = OUTPUT / f"{HALL}.png"
		hall = Image.open(SOURCE / "inside_event.png").convert("RGB").crop(HALL_BOX)
		hall.resize((hall.width * 2, hall.height * 2), Image.Resampling.LANCZOS).save(target)
		return [target]
	image = keyed(name)
	targets = []
	for target_name, height in ((name, PROP_HEIGHT), (name.replace("prop_", "place_"), PLACE_HEIGHT)):
		target = OUTPUT / f"{target_name}.png"
		image.resize((round(image.width * height / image.height), height), Image.Resampling.LANCZOS).save(target)
		targets.append(target)
	return targets


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument("names", nargs="*", choices=[*PROPS, HALL])
	for name in parser.parse_args().names or [*PROPS, HALL]:
		for target in build(name):
			with Image.open(target) as built:
				print(f"{target.relative_to(ROOT)}: {built.width}x{built.height}")


if __name__ == "__main__":
	main()
