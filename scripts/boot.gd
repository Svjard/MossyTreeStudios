extends Control

const LOGO: Texture2D = preload("res://assets/logo/mossy_tree_studio.png")
const STORM_SHADER: Shader = preload("res://shaders/intro_storm.gdshader")
const MENU_BUTTON = preload("res://scripts/menu_button.gd")
const MAIN_SCENE: String = "res://scenes/MainMenu.tscn"
const LOGO_HOLD: float = 0.70
const STRIKE_TIME: float = 1.08
const INTRO_DURATION: float = 3.98

static var _web_intro_started := false

var _storm: ColorRect
var _storm_material: ShaderMaterial
var _thunder: AudioStreamPlayer
var _elapsed: float = 0.0
var _finished: bool = false

func _ready() -> void:
    GameState.set_menu_music_enabled(false)
    var black := ColorRect.new()
    black.color = Color.BLACK
    black.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(black)
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var logo := TextureRect.new()
    logo.texture = LOGO
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(logo)
    logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    logo.anchor_left = 0.035
    logo.anchor_right = 0.965
    logo.anchor_top = 0.07
    logo.anchor_bottom = 0.93

    _storm_material = ShaderMaterial.new()
    _storm_material.shader = STORM_SHADER
    _storm_material.set_shader_parameter("strike_time", STRIKE_TIME)
    _storm = ColorRect.new()
    _storm.material = _storm_material
    _storm.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _storm.hide()
    add_child(_storm)
    _storm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    _thunder = AudioStreamPlayer.new()
    _thunder.stream = preload("res://assets/audio/lightning_pcm.wav")
    _thunder.bus = "SFX"
    add_child(_thunder)

    var skip := Button.new()
    skip.text = "SKIP INTRO  ›"
    skip.flat = true
    skip.add_theme_color_override("font_color", Color(0.76, 0.86, 0.89, 0.94))
    skip.add_theme_font_size_override("font_size", 16)
    skip.pressed.connect(_advance_to_menu)
    add_child(skip)
    skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    skip.offset_left = -180.0
    skip.offset_top = -55.0
    skip.offset_right = -16.0
    skip.offset_bottom = -15.0

    if OS.has_feature("web") and not _web_intro_started:
        _wait_for_web_start(skip)

func _wait_for_web_start(skip: Button) -> void:
    # Browser audio needs a gesture on the game page before the intro starts.
    set_process(false)
    skip.hide()
    var start := MENU_BUTTON.create("Start Game", true)
    add_child(start)
    start.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    start.offset_left = -90.0
    start.offset_right = 90.0
    start.offset_top = -72.0
    start.offset_bottom = -24.0
    start.pressed.connect(func():
        _web_intro_started = true
        start.hide()
        start.queue_free()
        skip.show()
        set_process(true)
    )
    start.grab_focus()

func _process(delta: float) -> void:
    var previous := _elapsed
    _elapsed += delta
    if _elapsed >= INTRO_DURATION:
        _advance_to_menu()
    elif not GameState.reduce_motion and _elapsed >= LOGO_HOLD:
        _storm.show()
        _storm_material.set_shader_parameter("elapsed", _elapsed - LOGO_HOLD)
        if previous < LOGO_HOLD + STRIKE_TIME and _elapsed >= LOGO_HOLD + STRIKE_TIME:
            if GameState.sound_effects_volume > 0:
                _thunder.play()

func _advance_to_menu() -> void:
    if _finished:
        return
    _finished = true
    get_tree().change_scene_to_file(MAIN_SCENE)

func _unhandled_key_input(event: InputEvent) -> void:
    if OS.has_feature("web") and not _web_intro_started:
        return
    if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
        _advance_to_menu()
