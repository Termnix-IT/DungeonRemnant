extends SceneTree

# The cost of a crowd, drawn for real at 1600x900 with vsync off: the
# sandbox held at 30, 50, 100 and 200 foes around the hero, who keeps
# swinging at the nearest (so hits, effects and numbers are counted too) and
# is kept alive. Report wall frame times, actual population and kills.
# Append -- --long for a nine-second sample of just the 200-foe fight.
#   godot --path . --log-file .godot/crowd-perf.log --script res://tests/capture_crowd_perf.gd

const FRAME := 1.0 / 60.0
const COUNTS: Array[int] = [30, 50, 100, 200]
const SWING_GAP := 0.4
var sandbox: BattleArea
var _swing_left := 0.0


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	sandbox = load("res://world/areas/sandbox.tscn").instantiate()
	sandbox.seed_value = 21
	root.add_child(sandbox)
	# Keep pickups and their effects, but don't open a hand mid-sample.
	sandbox.gems.collected.disconnect(sandbox._on_gems)
	var hero := sandbox.hero
	hero.controlled = false
	hero.health.max_hp = 1000000
	hero.health.hp = 1000000
	physics_frame.connect(_drive)
	var result := OK
	var extended := "--long" in OS.get_cmdline_user_args()
	for count in COUNTS:
		if extended and count != 200:
			continue
		sandbox.director.fixed_alive = count
		var waited := 0
		while sandbox.foes.size() < count and waited < 1200:
			await physics_frame
			waited += 1
		if sandbox.foes.size() < count:
			push_error("Crowd did not reach %d foes" % count)
			result = FAILED
			break
		for settle in 90:
			await physics_frame
		if not await _measure(count, 9.0 if extended else 3.0):
			result = FAILED
			break
		var image := root.get_texture().get_image()
		result |= image.save_png("res://.godot/crowd_%d.png" % count)
	physics_frame.disconnect(_drive)
	sandbox.hit_stop.release()
	quit(0 if result == OK else 1)


# Each physics frame: the hero stands and swings at the nearest foe.
func _drive() -> void:
	if sandbox == null or sandbox.hero == null:
		return
	_swing_left -= FRAME
	var input := HeroInput.new()
	if _swing_left <= 0.0:
		_swing_left = SWING_GAP
		var nearest := INF
		for foe: Foe in sandbox.foes:
			var distance := foe.global_position.distance_to(sandbox.hero.global_position)
			if distance < nearest:
				nearest = distance
				input.aim = (foe.global_position - sandbox.hero.global_position).normalized()
		input.strike_pressed = true
		input.strike_held = true
	sandbox.hero.step(input, FRAME)


func _measure(count: int, seconds: float) -> bool:
	await process_frame
	var started := Time.get_ticks_usec()
	var last := started
	var samples: Array[int] = []
	var low := sandbox.foes.size()
	var high := low
	var kills := sandbox.kills
	var on_screen := 0
	while last - started < int(seconds * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(now - last)
		last = now
		low = mini(low, sandbox.foes.size())
		high = maxi(high, sandbox.foes.size())
		# Allow a short dip while replacements for slain foes arrive.
		if paused or sandbox.choosing() or low < count * 0.9:
			push_error("Invalid crowd sample: target %d, minimum %d, paused %s" % [count, low, paused])
			return false
	for foe: Foe in sandbox.foes:
		if foe.on_screen:
			on_screen += 1
	samples.sort()
	var n := samples.size()
	print("%d foes (%d..%d, %d on screen), %d kills, %d frames: mean %.2f ms, p95 %.2f ms, p99 %.2f ms" % [
		count, low, high, on_screen, sandbox.kills - kills, n, (last - started) / (1000.0 * n),
		samples[ceili(n * 0.95) - 1] / 1000.0, samples[ceili(n * 0.99) - 1] / 1000.0])
	return true
