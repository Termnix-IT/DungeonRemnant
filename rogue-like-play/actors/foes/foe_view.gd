class_name FoeView
extends Node2D

# How a foe looks, told by its Foe: mirrored to face its way, walking,
# bracing through a wind-up, striking, flinching and falling; a shadow, and
# for an elite a ring at its feet and a health bar once hurt. A crowd foe
# (FoeData.baked) is drawn from its rig baked into frames (FoeFrames), which
# costs far less than the skinned rig; the others draw the rig itself
# (EnemySprites). It never changes what happens in the fight.

const RIG_HEIGHT := 60.0
const FLASH := Color(2.6, 2.6, 2.6)
const FLASH_TIME := 0.12
# What turns that flash into a white body, worn only while it lasts: a crowd
# of 200 wearing it all the time costs 0.2 ms a frame. An elite or a boss
# fills far more of the screen and is struck again and again, so it whitens
# less.
const LOOK := preload("res://actors/foes/foe_look.tres")
const GREAT_LOOK := preload("res://actors/foes/great_foe_look.tres")
const SQUASH := Vector2(1.14, 0.86)
const SQUASH_TIME := 0.16
const SHADOW := Color(1.0, 1.0, 1.0, 0.78)
const SHADOW_SPREAD := 2.1
const ELITE_RING := Color(0.95, 0.3, 0.2, 0.55)
const BAR_BACK := Color(0.05, 0.04, 0.04, 0.8)
const BAR_FILL := Color(0.92, 0.3, 0.22)
const BAR_SIZE := Vector2(54, 5)
# The baked walk was drawn for this walking speed (world px/s); faster foes
# play it faster.
const WALK_SPEED := 100.0
const IDLE := &"idle"
const WALK := &"walk"
const BRACE := &"brace"
const ATTACK := &"attack_sword"
const HURT := &"hurt"
const DOWN := &"down"

var foe: Foe
var rig: CharacterRig
var rig_view: RigView
var sprite: AnimatedSprite2D
var height := RIG_HEIGHT
var _body: Node2D
var _flash: Tween
var _squash: Tween
var _braced := false
# White from a blow, and the material worn at rest (none in the game; the look
# lab lends its own).
var _white := false
var _lent: Material
# The tint of the status it carries (Status.TINT), under any flash.
var _tint := Color.WHITE


func setup(owner_foe: Foe) -> void:
	foe = owner_foe
	var baked := FoeFrames.of(foe.data.visual_id) if foe.data.baked else {}
	if not baked.is_empty():
		sprite = AnimatedSprite2D.new()
		sprite.name = "Sprite"
		sprite.sprite_frames = baked.frames
		sprite.centered = false
		sprite.offset = -baked.feet
		sprite.scale = Vector2.ONE * foe.data.size_scale / baked.scale
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.animation_finished.connect(_on_motion_finished)
		add_child(sprite)
		height = baked.height * foe.data.size_scale
		_body = sprite
		_tint = foe.data.tint
		_body.modulate = _tint
		_play(IDLE)
		sprite.frame = randi() % sprite.sprite_frames.get_frame_count(IDLE)
		return
	var path := EnemySprites.rig_path(foe.data.visual_id)
	if not ResourceLoader.exists(path):
		return
	rig_view = RigView.new()
	rig_view.name = "RigView"
	add_child(rig_view)
	rig = (load(path) as PackedScene).instantiate()
	height = float(rig.get_meta(&"world_height", RIG_HEIGHT)) * foe.data.size_scale
	rig.world_height = height
	rig_view.setup(rig)
	_body = rig_view
	_tint = foe.data.tint
	_body.modulate = _tint


# The material its kind wears while white.
func look() -> ShaderMaterial:
	return GREAT_LOOK if foe.data.elite or foe.data.boss else LOOK


# Lends it a material to wear all the time, or takes it back (null).
func lend(lent: Material) -> void:
	_lent = lent
	_dress()


func _whiten(on: bool) -> void:
	_white = on
	_dress()


# Its picture is the baked sprite, or each part of its rig.
func _dress() -> void:
	var worn: Material = _lent
	if worn == null and _white:
		worn = look()
	if sprite != null:
		sprite.material = worn
	elif rig != null:
		for part: Polygon2D in rig.find_children("*", "Polygon2D", true, false):
			part.material = worn


func walk(direction: Vector2) -> void:
	if absf(direction.x) > 8.0:
		face(direction.x < 0.0)
	var moving := direction.length_squared() > 400.0
	if rig != null:
		if moving:
			rig.step(direction)
	elif sprite != null and (sprite.animation == IDLE or sprite.animation == WALK):
		if moving:
			if sprite.animation != WALK:
				_play(WALK)
			sprite.speed_scale = clampf(direction.length() / WALK_SPEED, 0.6, 2.2)
		elif sprite.animation != IDLE:
			_play(IDLE)


func face(left: bool) -> void:
	if sprite != null:
		if sprite.flip_h != left:
			sprite.flip_h = left
	elif rig_view != null:
		rig_view.scale.x = -1.0 if left else 1.0


func brace(on: bool) -> void:
	_braced = on
	if rig != null:
		rig.braced = on
	elif sprite != null and sprite.animation in [IDLE, WALK, BRACE]:
		_play(BRACE if on and sprite.sprite_frames.has_animation(BRACE) else IDLE)


func strike() -> void:
	if rig != null:
		rig.attack()
	elif sprite != null:
		_play(ATTACK, true)


func hurt(flinch: bool) -> void:
	if _body == null:
		return
	if _flash != null:
		_flash.kill()
	_body.modulate = FLASH
	_whiten(true)
	_flash = create_tween()
	_flash.tween_property(_body, "modulate", _tint, FLASH_TIME)
	_flash.tween_callback(_whiten.bind(false))
	# It gives under the blow: squashed for a moment, then back.
	if _squash != null:
		_squash.kill()
	scale = SQUASH
	_squash = create_tween()
	_squash.tween_property(self, "scale", Vector2.ONE, SQUASH_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if flinch:
		if rig != null:
			rig.hurt()
		elif sprite != null:
			_play(HURT, true)
	queue_redraw()


func fall() -> void:
	_braced = false
	if rig != null:
		rig.braced = false
		rig.fall()
	elif sprite != null:
		_play(DOWN, true)
	queue_redraw()


# Tints by the status it carries: burning over shocked.
func show_statuses(statuses: Dictionary) -> void:
	_tint = foe.data.tint
	for id: StringName in [Status.SHOCK, Status.BURN]:
		if statuses.has(id):
			_tint = foe.data.tint * Status.TINT[id]
	if _body != null and (_flash == null or not _flash.is_running()):
		_body.modulate = _tint


func revive() -> void:
	_braced = false
	_tint = foe.data.tint
	if _flash != null:
		_flash.kill()
	if _squash != null:
		_squash.kill()
	scale = Vector2.ONE
	if _body != null:
		_body.modulate = _tint
	_whiten(false)
	if rig != null:
		rig.braced = false
		rig.idle()
	elif sprite != null:
		_play(IDLE, true)
	queue_redraw()


# Plays a motion from its start when asked, or carries on if it already
# plays; one missing from the bake falls back to the idle.
func _play(motion: StringName, restart: bool = false) -> void:
	if not sprite.sprite_frames.has_animation(motion):
		motion = IDLE
	if sprite.animation == motion and not restart and sprite.is_playing():
		return
	sprite.speed_scale = 1.0
	sprite.play(motion)
	if restart:
		sprite.frame = 0


# A one-shot motion over: back to the brace or the idle (the fall holds).
func _on_motion_finished() -> void:
	if sprite.animation == DOWN:
		return
	_play(BRACE if _braced else IDLE)


func _draw() -> void:
	var size := foe.data.size_scale
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
	# A soft dark under it, wider than its feet: it grounds the figure and
	# parts it from a floor of cracks and glints.
	var dark := 13.0 * size * SHADOW_SPREAD
	draw_texture_rect(Vfx.shade(), Rect2(Vector2.ONE * -dark, Vector2.ONE * dark * 2.0), false, SHADOW)
	if foe.data.elite and not foe.dying:
		draw_arc(Vector2.ZERO, foe.hit_radius + 6.0, 0.0, TAU, 36, ELITE_RING, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if foe.data.elite and not foe.dying and foe.health.hp < foe.health.max_hp:
		var top := Vector2(-BAR_SIZE.x * 0.5, -height - 12.0)
		draw_rect(Rect2(top - Vector2.ONE, BAR_SIZE + Vector2.ONE * 2.0), BAR_BACK)
		draw_rect(Rect2(top, Vector2(BAR_SIZE.x * foe.health.hp / foe.health.max_hp, BAR_SIZE.y)), BAR_FILL)
