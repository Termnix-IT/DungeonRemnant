"""Make an effect's sprite sheet: ComfyUI paints a video on black, FFmpeg
cuts it into a sheet, and Godot adds the sheet to the scene as light.

manifest.json holds one entry per effect. `cut` is the first and last frame
of the video the sheet is taken from, spread evenly over its cells; `black`
is the brightness (0 to 1) below which a pixel is pushed to true black, so
that nothing is added where nothing is painted; `flip` mirrors it, as a sheet
shows a blow struck to the right. The prompt, seed, length and
size are put into the workflow (a ComfyUI "API format" JSON) before it is
sent; its models are named in the workflow and live in ComfyUI.

The videos stay out of the repository. Environment variables:

	COMFYUI_URL    the running ComfyUI (default http://127.0.0.1:8188)
	VFX_WORK_DIR   where the videos are kept (default ~/vfx_work)

Needs ffmpeg and ffprobe on PATH and nothing outside the standard library.
Run from the Godot project root, then import:

	python tools/vfx_pipeline/build_vfx.py slash_basic
	python tools/vfx_pipeline/build_vfx.py slash_basic --skip-generate
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SERVER = os.environ.get("COMFYUI_URL", "http://127.0.0.1:8188").rstrip("/")
WORK = Path(os.environ.get("VFX_WORK_DIR") or Path.home() / "vfx_work").resolve()
TIMEOUT = 3600


def ask(route: str, body: dict | None = None) -> bytes:
	data = None if body is None else json.dumps(body).encode()
	request = urllib.request.Request(SERVER + route, data, {"Content-Type": "application/json"})
	try:
		with urllib.request.urlopen(request, timeout=90) as response:
			return response.read()
	except urllib.error.HTTPError as error:
		sys.exit(f"ComfyUI refused {route}: {error.read().decode(errors='replace')[:2000]}")
	except urllib.error.URLError as error:
		sys.exit(f"ComfyUI does not answer at {SERVER} ({error.reason}); start it first")


def workflow(name: str, spec: dict) -> dict:
	"""The effect's workflow with its settings filled in."""
	graph = json.loads((HERE / spec["workflow"]).read_text(encoding="utf-8"))

	def node(kind: str) -> dict:
		return next(part["inputs"] for part in graph.values() if part["class_type"] == kind)

	sampler = node("KSampler")
	sampler["seed"] = spec["seed"]
	graph[sampler["positive"][0]]["inputs"]["text"] = spec["prompt"]
	graph[sampler["negative"][0]]["inputs"]["text"] = spec["negative"]
	latent = node("Wan22ImageToVideoLatent")
	latent["width"] = latent["height"] = spec["video_size"]
	# Wan makes 4n + 1 frames.
	latent["length"] = round(spec["fps"] * spec["seconds"] / 4) * 4 + 1
	node("CreateVideo")["fps"] = spec["fps"]
	node("SaveVideo")["filename_prefix"] = f"vfx/{name}"
	return graph


def generate(name: str, spec: dict, video: Path) -> None:
	job = json.loads(ask("/prompt", {"prompt": workflow(name, spec)}))["prompt_id"]
	print(f"{name}: sent to ComfyUI ({job})", flush=True)
	started = time.monotonic()
	while time.monotonic() - started < TIMEOUT:
		time.sleep(2)
		entry = json.loads(ask(f"/history/{job}")).get(job)
		if entry is None:
			continue
		if entry["status"]["status_str"] != "success":
			sys.exit(f"ComfyUI failed: {json.dumps(entry['status'])[-2000:]}")
		# A saved video is listed under "images" too.
		saved = next(item for output in entry["outputs"].values() for item in output.get("images", []))
		query = urllib.parse.urlencode({key: saved[key] for key in ("filename", "subfolder", "type")})
		video.parent.mkdir(parents=True, exist_ok=True)
		video.write_bytes(ask(f"/view?{query}"))
		print(f"{name}: {video} in {time.monotonic() - started:.0f} s")
		return
	sys.exit(f"ComfyUI took over {TIMEOUT} s; the job may still be running ({job})")


def probe(path: Path, entries: str) -> list[int]:
	command = ["ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames", "-show_entries", f"stream={entries}", "-of", "json", str(path)]
	stream = json.loads(subprocess.run(command, check=True, capture_output=True).stdout)["streams"][0]
	return [int(stream[entry]) for entry in entries.split(",")]


def build_sheet(name: str, spec: dict, video: Path) -> None:
	columns, rows, cell = spec["columns"], spec["rows"], spec["cell"]
	first, last = spec["cut"]
	cells = columns * rows
	(length,) = probe(video, "nb_read_frames")
	if not 0 <= first < last < length or last - first + 1 < cells:
		sys.exit(f"{name}: cut {first}-{last} must lie in the video's {length} frames and hold at least {cells}")
	frames = [round(first + (last - first) * index / (cells - 1)) for index in range(cells)]
	picked = "+".join(f"eq(n,{frame})" for frame in frames)
	black = spec["black"]
	filters = ",".join([
		f"select='{picked}'",
		"format=gbrp",
		f"colorlevels=rimin={black}:gimin={black}:bimin={black}",
		f"scale={cell}:{cell}:flags=lanczos",
		*(["hflip"] if spec["flip"] else []),
		f"tile={columns}x{rows}",
		"format=rgb24",
	])
	sheet = ROOT / spec["output"]
	sheet.parent.mkdir(parents=True, exist_ok=True)
	subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(video), "-vf", filters, "-fps_mode", "passthrough", "-frames:v", "1", "-update", "1", str(sheet)], check=True)
	size = probe(sheet, "width,height")
	if size != [columns * cell, rows * cell]:
		sys.exit(f"{name}: the sheet is {size}, not {columns}x{rows} cells of {cell}")
	print(f"{name}: {sheet.relative_to(ROOT)} {size[0]}x{size[1]}, {columns}x{rows} cells, video frames {frames}")


def main() -> None:
	parser = argparse.ArgumentParser(description="Build effect sheets from ComfyUI videos.")
	parser.add_argument("names", nargs="*", help="effects in manifest.json (default: all)")
	parser.add_argument("--skip-generate", action="store_true", help="cut the sheet again from the video already made")
	args = parser.parse_args()
	manifest = json.loads((HERE / "manifest.json").read_text(encoding="utf-8"))
	if WORK.is_relative_to(ROOT.parent):
		parser.error("VFX_WORK_DIR must be outside the repository")
	for name in args.names or manifest:
		if name not in manifest:
			parser.error(f"{name} is not in manifest.json")
		video = WORK / f"{name}.mp4"
		if not args.skip_generate:
			generate(name, manifest[name], video)
		elif not video.exists():
			parser.error(f"no video at {video}; run without --skip-generate")
		build_sheet(name, manifest[name], video)


if __name__ == "__main__":
	main()
