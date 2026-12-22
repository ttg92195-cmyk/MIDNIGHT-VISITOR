extends Control

@export var anim : AnimationPlayer
@export var game_scene: PackedScene

var skip:bool = false
var _switched:bool = false
var _elapsed:float = 0.0

const ZOOM_DURATION := 40.0  # seconds until the slow zoom-in finishes
const ZOOM_AMOUNT := 0.12    # final scale = 1.0 + ZOOM_AMOUNT (no visible quality loss)
const DIM_ALPHA := 0.45      # darkness layer over the background image for text readability

@onready var _bg: TextureRect = $Background
@onready var _dim: ColorRect = $Dim

func _ready() -> void:
	# Phones: no keyboard, so drop the "(Space)" hint
	if OS.has_feature("mobile"):
		$skipText.text = "ကျော်ချင်ရင် မျက်နှာပြင် နှိပ်ပါ"
	# Fade in from black, then keep a dim layer so the text stays readable
	_dim.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_dim, "color:a", DIM_ALPHA, 1.5)
	animation()

func _input(event: InputEvent) -> void:
	# On phones: tapping anywhere skips the intro
	if event is InputEventScreenTouch and event.pressed:
		skip = true
	# Desktop: mouse click also skips
	elif event is InputEventMouseButton and event.pressed:
		skip = true

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		skip = true

	# Slow Ken Burns zoom-in on the background image (replaces the plain black screen)
	_elapsed += delta
	var f := minf(_elapsed / ZOOM_DURATION, 1.0)
	_bg.pivot_offset = _bg.size / 2.0
	_bg.scale = Vector2.ONE * (1.0 + ZOOM_AMOUNT * f)

	if skip == true and not _switched:
		_switched = true  # guard: change_scene must run only once
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func animation():
	# ~40s total: each section reveals in ~2s (fast type speed) then holds for reading
	await get_tree().create_timer(1.0).timeout
	$"1".visible = true
	$skipText.visible = true
	anim.play("type", -1, 7.5)
	await get_tree().create_timer(8.0).timeout
	$"1".visible = false
	$"2".visible = true
	anim.play("2", -1, 7.5)
	await get_tree().create_timer(9.0).timeout
	$"2".visible = false
	$"3".visible = true
	anim.play("3", -1, 7.5)
	await get_tree().create_timer(10.0).timeout
	$"3".visible = false
	$"4".visible = true
	anim.play("4", -1, 5.0)
	await get_tree().create_timer(8.0).timeout
	$"4".visible = false
	$"5".visible = true
	await get_tree().create_timer(4.0).timeout
	get_tree().change_scene_to_packed(game_scene)
