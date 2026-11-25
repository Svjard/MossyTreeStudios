extends Control
## Responsive iOS/iPadOS menu: 1-column portrait, 4-column landscape.

const SETTINGS_SCENE = "res://scenes/Settings.tscn"
const STARFIELD_SCENE = preload("res://scenes/Starfield.tscn")
const MENU_BUTTON = preload("res://scripts/menu_button.gd")
const SAVE_SLOTS = preload("res://scripts/save_slots.gd")
const OFFWHITE = Color(0.88, 0.95, 0.98, 1.0)

var starfield: ColorRect
var star_material: ShaderMaterial
var ship_glow: ColorRect
var ship_view: TextureRect
var title_label: Label
var title_fallback: TextureRect
var command_panel: Control
var button_bar: GridContainer
var buttons: Array[Button] = []
var _ship_home := Vector2.ZERO
var _clock := 0.0
var _using_official_font := false

func _ready() -> void:
    GameState.set_menu_music_enabled(true)
    _build_background()
    _build_title()
    _build_ship()
    _build_navigation()
    _apply_preferences()
    resized.connect(_layout)
    get_viewport().size_changed.connect(_layout)
    _layout()

func _process(delta: float) -> void:
    if GameState.reduce_motion:
        ship_view.position = _ship_home
        ship_view.rotation_degrees = 0.0
        return
    _clock += delta
    ship_view.position = _ship_home + Vector2(0.0, sin(_clock * 0.85) * 7.0)
    ship_view.rotation_degrees = sin(_clock * 0.57) * 0.65

func _build_background() -> void:
    starfield = STARFIELD_SCENE.instantiate() as ColorRect
    add_child(starfield)
    star_material = starfield.material as ShaderMaterial

func _build_title() -> void:
    title_label = _make_label("LAST HEGEMON", 64, OFFWHITE)
    title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    # The official Sixtyfour is downloaded locally with tools/install_sixtyfour.sh.
    # If missing, the provided pixel-art title image is shown instead.
    var font_path := "res://assets/fonts/Sixtyfour.ttf"
    if ResourceLoader.exists(font_path):
        var font_resource := load(font_path) as Font
        if font_resource != null:
            title_label.add_theme_font_override("font", font_resource)
            _using_official_font = true
    add_child(title_label)

    title_fallback = TextureRect.new()
    title_fallback.texture = load("res://assets/ui/title_fallback.png")
    title_fallback.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    title_fallback.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    title_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(title_fallback)
    title_label.visible = _using_official_font
    title_fallback.visible = not _using_official_font

    # Angular command HUD from the reference, immediately below the title.
    # Its border is drawn in Godot, rather than baked into an image.
    command_panel = Control.new()
    command_panel.set_script(load("res://scripts/command_panel.gd"))
    command_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(command_panel)

func _build_ship() -> void:
    ship_glow = ColorRect.new()
    ship_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var glow_material := ShaderMaterial.new()
    glow_material.shader = load("res://shaders/ship_glow.gdshader")
    ship_glow.material = glow_material
    add_child(ship_glow)

    ship_view = TextureRect.new()
    ship_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    ship_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    ship_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(ship_view)

func _build_navigation() -> void:
    # One GridContainer can switch from four landscape columns to one
    # portrait column without reparenting any buttons or losing signals.
    button_bar = GridContainer.new()
    button_bar.add_theme_constant_override("h_separation", 14)
    button_bar.add_theme_constant_override("v_separation", 10)
    add_child(button_bar)

    var new_game := _create_button("NEW GAME", true)
    new_game.pressed.connect(_open_new_game)
    var load_game := _create_button("LOAD GAME", false)
    load_game.pressed.connect(_open_load_game)
    var learn := _create_button("LEARN TO PLAY", false)
    learn.pressed.connect(_open_tutorial)
    var settings := _create_button("SETTINGS", false)
    settings.pressed.connect(_open_settings)
    buttons = [new_game, load_game, learn, settings]

func _layout() -> void:
    var view := get_viewport_rect().size
    var w := view.x
    var h := view.y
    if w <= 1.0 or h <= 1.0:
        return

    var portrait := h > w
    var compact_landscape := not portrait and h < 530.0

    # Portrait: give the title, command plaque, ship, and navigation their
    # own vertical zones. Landscape: retain the existing cinematic layout.
    var title_y: float
    var title_height: float
    var title_inset: float
    var panel_y: float
    var panel_height: float
    var panel_width: float
    if portrait:
        title_y = clampf(h * 0.035, 15.0, 42.0)
        title_height = clampf(h * 0.085, 50.0, 84.0)
        title_inset = clampf(w * 0.055, 14.0, 36.0)
        panel_height = clampf(h * 0.064, 44.0, 60.0)
        panel_width = minf(w - 2.0 * title_inset, 486.0)
        panel_y = title_y + title_height + 9.0
    else:
        title_y = 25.0 if compact_landscape else 36.0
        title_height = 72.0 if compact_landscape else 95.0
        title_inset = 26.0
        panel_height = 44.0 if compact_landscape else 60.0
        panel_width = minf(w - 40.0, 410.0 if compact_landscape else 486.0)
        panel_y = title_y + title_height + (5.0 if compact_landscape else 7.0)

    title_label.position = Vector2(title_inset, title_y)
    title_label.size = Vector2(w - 2.0 * title_inset, title_height)
    if _using_official_font:
        var font := title_label.get_theme_font("font")
        var chosen_size := 67 if not compact_landscape else 42
        if portrait:
            chosen_size = 53
        while chosen_size > 14 and font.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chosen_size).x > w - 2.0 * title_inset - 8.0:
            chosen_size -= 2
        title_label.add_theme_font_size_override("font_size", chosen_size)
    title_fallback.position = Vector2(w * (0.075 if portrait else 0.1), title_y)
    title_fallback.size = Vector2(w * (0.85 if portrait else 0.8), title_height)

    command_panel.position = Vector2((w - panel_width) * 0.5, panel_y)
    command_panel.size = Vector2(panel_width, panel_height)

    # Stack the actions in portrait and show a single row in landscape.
    # All buttons fill their cells and stay within the viewport edges.
    var nav_width: float
    var button_height: float
    var nav_height: float
    var nav_y: float
    var h_gap: int
    var v_gap: int
    if portrait:
        button_bar.columns = 1
        nav_width = minf(w - 2.0 * clampf(w * 0.075, 18.0, 36.0), 440.0)
        button_height = clampf(h * 0.068, 44.0, 60.0)
        h_gap = 0
        v_gap = int(clampf(h * 0.012, 7.0, 12.0))
        nav_height = button_height * buttons.size() + float(v_gap) * (buttons.size() - 1)
        nav_y = h - clampf(h * 0.035, 16.0, 42.0) - nav_height
    else:
        button_bar.columns = buttons.size()
        nav_width = minf(w - 40.0, 1000.0)
        button_height = 54.0 if compact_landscape else 64.0
        h_gap = 14
        v_gap = 0
        nav_height = button_height
        nav_y = h - (70.0 if compact_landscape else 94.0)

    button_bar.add_theme_constant_override("h_separation", h_gap)
    button_bar.add_theme_constant_override("v_separation", v_gap)
    button_bar.position = Vector2((w - nav_width) * 0.5, nav_y)
    button_bar.size = Vector2(nav_width, nav_height)
    var cell_width := nav_width if portrait else (nav_width - float(h_gap) * (buttons.size() - 1)) / buttons.size()
    for button in buttons:
        button.custom_minimum_size = Vector2(cell_width, button_height)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.size_flags_vertical = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 17 if portrait else (14 if w < 780.0 else 19))

    # The transparent ship texture is 1448x1086 (4:3). Fit it into the
    # space between the HUD and navigation without stretching or overlap.
    var ship_area_top := panel_y + panel_height + (12.0 if portrait else (6.0 if compact_landscape else 11.0))
    var ship_area_bottom := nav_y - (13.0 if portrait else (7.0 if compact_landscape else 14.0))
    var available_ship_height := maxf(1.0, ship_area_bottom - ship_area_top)
    var target_ship_width := w * (0.94 if portrait else 0.74)
    var ship_width := minf(target_ship_width, available_ship_height * (4.0 / 3.0))
    var ship_height := ship_width * (3.0 / 4.0)
    _ship_home = Vector2((w - ship_width) * 0.5, ship_area_top + (available_ship_height - ship_height) * 0.5)
    ship_view.size = Vector2(ship_width, ship_height)
    ship_view.position = _ship_home
    ship_view.pivot_offset = ship_view.size * 0.5
    ship_glow.position = _ship_home - Vector2(ship_width * 0.10, ship_height * 0.15)
    ship_glow.size = Vector2(ship_width * 1.2, ship_height * 1.3)

func _apply_preferences() -> void:
    var ship_path := "res://assets/ships/ship_white.png" if GameState.hull_finish == "white" else "res://assets/ships/ship_dark.png"
    ship_view.texture = load(ship_path)
    starfield.call("apply_preferences")

func _make_label(value: String, font_size: int, ink: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", ink)
    label.add_theme_color_override("font_shadow_color", Color(0.0, 0.38, 0.58, 0.55))
    label.add_theme_constant_override("shadow_offset_x", 1)
    label.add_theme_constant_override("shadow_offset_y", 2)
    return label

func _create_button(value: String, primary: bool) -> Button:
    var button := MENU_BUTTON.create(value, primary)
    button_bar.add_child(button)
    return button

func _open_settings() -> void:
    get_tree().change_scene_to_file(SETTINGS_SCENE)

func _open_new_game() -> void:
    get_tree().change_scene_to_file("res://scenes/NewGame.tscn")

func _open_load_game() -> void:
    var dialog := SAVE_SLOTS.new()
    dialog.completed.connect(_open_saved_mission)
    add_child(dialog)
    dialog.open(size.x)

func _open_saved_mission(_slot: int) -> void:
    get_tree().change_scene_to_file("res://scenes/MissionBoard.tscn")

func _open_tutorial() -> void:
    GameState.active_board = preload("res://scripts/tutorial.gd").build()
    get_tree().change_scene_to_file("res://scenes/MissionBoard.tscn")
