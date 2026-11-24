extends Control
## Last Hegemon's dedicated, responsive Settings scene.
## Sliders are 0..100; changes are committed only when SAVE is tapped.

const MENU_SCENE = "res://scenes/MainMenu.tscn"
const STARFIELD_SCENE = preload("res://scenes/Starfield.tscn")
const OFFWHITE = Color(0.90, 0.96, 1.0)
const CYAN = Color(0.30, 0.85, 0.99)

var starfield: ColorRect
var title_label: Label
var title_fallback: TextureRect
var ship_view: TextureRect
var ship_glow: ColorRect
var options_panel: PanelContainer
var options_stack: VBoxContainer
var slider_sfx: HSlider
var slider_music: HSlider
var allow_chat_checkbox: CheckBox
var save_button: Button
var status_label: Label
var _ship_home := Vector2.ZERO
var _clock := 0.0
var _using_official_font := false

func _ready() -> void:
    GameState.set_menu_music_enabled(true)
    _build_background()
    _build_title()
    _build_ship()
    _build_options()
    _build_save()
    resized.connect(_layout)
    get_viewport().size_changed.connect(_layout)
    _layout()

func _process(delta: float) -> void:
    if ship_view == null:
        return
    if GameState.reduce_motion:
        ship_view.position = _ship_home
        ship_view.rotation_degrees = 0.0
    else:
        _clock += delta
        ship_view.position = _ship_home + Vector2(0.0, sin(_clock * 0.89) * 5.5)
        ship_view.rotation_degrees = sin(_clock * 0.61) * 0.5

func _build_background() -> void:
    # The exact same Starfield.tscn and shader used by MainMenu.
    starfield = STARFIELD_SCENE.instantiate() as ColorRect
    add_child(starfield)

func _build_title() -> void:
    title_label = _label("LAST HEGEMON", 62, OFFWHITE)
    title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    if ResourceLoader.exists("res://assets/fonts/Sixtyfour.ttf"):
        var official_font := load("res://assets/fonts/Sixtyfour.ttf") as Font
        if official_font != null:
            title_label.add_theme_font_override("font", official_font)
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
    # Intentionally NO Awaiting Crew Command panel on Settings.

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
    var ship_path := "res://assets/ships/ship_white.png" if GameState.hull_finish == "white" else "res://assets/ships/ship_dark.png"
    ship_view.texture = load(ship_path)
    add_child(ship_view)

func _build_options() -> void:
    options_panel = PanelContainer.new()
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.012, 0.038, 0.068, 0.90)
    panel_style.border_color = Color(0.14, 0.57, 0.70, 0.72)
    panel_style.set_border_width_all(1)
    panel_style.set_corner_radius_all(10)
    options_panel.add_theme_stylebox_override("panel", panel_style)
    add_child(options_panel)

    var panel_margin := MarginContainer.new()
    panel_margin.add_theme_constant_override("margin_left", 15)
    panel_margin.add_theme_constant_override("margin_right", 15)
    panel_margin.add_theme_constant_override("margin_top", 11)
    panel_margin.add_theme_constant_override("margin_bottom", 11)
    options_panel.add_child(panel_margin)

    options_stack = VBoxContainer.new()
    panel_margin.add_child(options_stack)

    slider_sfx = _make_slider_row("SOUND EFFECTS", GameState.sound_effects_volume)
    slider_music = _make_slider_row("MUSIC", GameState.music_volume)

    var communication := HBoxContainer.new()
    communication.add_theme_constant_override("separation", 11)
    options_stack.add_child(communication)

    var caption := _label("Communication", 15, OFFWHITE)
    caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption.custom_minimum_size.x = 130.0
    communication.add_child(caption)

    allow_chat_checkbox = CheckBox.new()
    allow_chat_checkbox.text = "Allow chat"
    allow_chat_checkbox.button_pressed = GameState.allow_chat
    allow_chat_checkbox.custom_minimum_size.y = 44.0
    allow_chat_checkbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    allow_chat_checkbox.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    allow_chat_checkbox.add_theme_font_size_override("font_size", 15)
    allow_chat_checkbox.add_theme_color_override("font_color", OFFWHITE)
    allow_chat_checkbox.add_theme_icon_override("unchecked", _chat_checkbox_icon(false))
    allow_chat_checkbox.add_theme_icon_override("checked", _chat_checkbox_icon(true))
    allow_chat_checkbox.add_theme_constant_override("h_separation", 8)
    communication.add_child(allow_chat_checkbox)

func _chat_checkbox_icon(checked: bool) -> ImageTexture:
    var icon := Image.create_empty(22, 22, false, Image.FORMAT_RGBA8)
    icon.fill(CYAN)
    icon.fill_rect(Rect2i(2, 2, 18, 18), Color("#15536a") if checked else Color("#0a2033"))
    if checked:
        for step in range(5):
            icon.fill_rect(Rect2i(5 + step, 10 + step, 2, 3), OFFWHITE)
        for step in range(8):
            icon.fill_rect(Rect2i(9 + step, 14 - step, 2, 3), OFFWHITE)
    return ImageTexture.create_from_image(icon)

func _make_slider_row(caption: String, value: int) -> HSlider:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 11)
    row.custom_minimum_size.y = 42.0
    options_stack.add_child(row)

    var caption_label := _label(caption, 15, OFFWHITE)
    caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption_label.custom_minimum_size.x = 130.0
    row.add_child(caption_label)

    var slider := HSlider.new()
    slider.min_value = 0.0
    slider.max_value = 100.0
    slider.step = 1.0
    slider.value = value
    slider.custom_minimum_size.y = 40.0
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.tick_count = 0
    slider.focus_mode = Control.FOCUS_ALL
    var track := StyleBoxFlat.new()
    track.bg_color = Color(0.015, 0.075, 0.125, 0.98)
    track.border_color = Color(0.18, 0.52, 0.67, 0.80)
    track.set_border_width_all(1)
    track.set_corner_radius_all(4)
    track.content_margin_top = 5
    track.content_margin_bottom = 5
    var filled := StyleBoxFlat.new()
    filled.bg_color = Color(0.10, 0.62, 0.78, 1.0)
    filled.set_corner_radius_all(4)
    slider.add_theme_stylebox_override("slider", track)
    slider.add_theme_stylebox_override("grabber_area", filled)
    slider.add_theme_stylebox_override("grabber_area_highlight", filled)
    row.add_child(slider)

    var number := _label("%d%%" % value, 15, CYAN)
    number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    number.custom_minimum_size.x = 49.0
    slider.value_changed.connect(func(new_value: float) -> void:
        number.text = "%d%%" % roundi(new_value)
    )
    row.add_child(number)
    return slider

func _build_save() -> void:
    save_button = Button.new()
    save_button.text = "SAVE SETTINGS"
    save_button.focus_mode = Control.FOCUS_ALL
    save_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    save_button.add_theme_color_override("font_color", OFFWHITE)
    save_button.add_theme_color_override("font_hover_color", Color.WHITE)
    save_button.add_theme_font_size_override("font_size", 18)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.06, 0.34, 0.48, 0.95)
    normal.border_color = CYAN
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(7)
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.15, 0.52, 0.68, 1.0)
    save_button.add_theme_stylebox_override("normal", normal)
    save_button.add_theme_stylebox_override("hover", hover)
    save_button.add_theme_stylebox_override("pressed", hover)
    save_button.pressed.connect(_save)
    add_child(save_button)

    status_label = _label("", 13, Color("#ffb28a"))
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    add_child(status_label)

func _save() -> void:
    GameState.sound_effects_volume = roundi(slider_sfx.value)
    GameState.music_volume = roundi(slider_music.value)
    GameState.allow_chat = allow_chat_checkbox.button_pressed
    if GameState.save_preferences():
        GameState.apply_audio_settings()
        get_tree().change_scene_to_file(MENU_SCENE)
    else:
        status_label.text = "UNABLE TO SAVE SETTINGS"

func _layout() -> void:
    var v := get_viewport_rect().size
    if v.x < 1.0 or v.y < 1.0:
        return
    var w := v.x
    var h := v.y
    var portrait := h > w
    var compact_landscape := not portrait and h < 520.0
    var title_y := clampf(h * 0.025, 9.0, 31.0)
    var title_h := clampf(h * (0.085 if portrait else 0.10), 41.0, 84.0)
    var title_inset := clampf(w * 0.045, 14.0, 36.0)
    title_label.position = Vector2(title_inset, title_y)
    title_label.size = Vector2(w - 2.0 * title_inset, title_h)
    if _using_official_font:
        var chosen_size := 53 if portrait else (39 if compact_landscape else 66)
        var font := title_label.get_theme_font("font")
        while chosen_size > 14 and font.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chosen_size).x > w - 2.0 * title_inset - 8.0:
            chosen_size -= 2
        title_label.add_theme_font_size_override("font_size", chosen_size)
    title_fallback.position = Vector2(w * (0.07 if portrait else 0.13), title_y)
    title_fallback.size = Vector2(w * (0.86 if portrait else 0.74), title_h)

    var save_h := clampf(h * 0.067, 43.0, 57.0)
    var save_y := h - clampf(h * 0.029, 15.0, 33.0) - save_h
    var save_w := minf(w - 40.0, 380.0)
    save_button.position = Vector2((w - save_w) * 0.5, save_y)
    save_button.size = Vector2(save_w, save_h)
    status_label.position = Vector2(0, save_y - 20.0)
    status_label.size = Vector2(w, 19.0)

    options_stack.add_theme_constant_override("separation", 5 if compact_landscape else 10)
    var panel_h := options_panel.get_combined_minimum_size().y
    var ship_rect: Rect2
    if portrait:
        # Portrait: title, a large ship, settings controls, and save stacked.
        var panel_w := minf(w - 30.0, 530.0)
        var panel_y := save_y - panel_h - 12.0
        options_panel.position = Vector2((w - panel_w) * 0.5, panel_y)
        options_panel.size = Vector2(panel_w, panel_h)

        var ship_top := title_y + title_h + 10.0
        var ship_available_h := maxf(72.0, panel_y - ship_top - 12.0)
        var ship_w := minf(w * 0.92, ship_available_h * 4.0 / 3.0)
        var ship_h := ship_w * 3.0 / 4.0
        ship_rect = Rect2(Vector2((w - ship_w) * 0.5, ship_top + (ship_available_h - ship_h) * 0.5), Vector2(ship_w, ship_h))
    else:
        # Landscape: ship left and controls right, save centered at bottom.
        var side_margin := clampf(w * 0.027, 13.0, 36.0)
        var panel_w := minf(w * 0.48, 550.0)
        var panel_x := w - panel_w - side_margin
        var region_top := title_y + title_h + 8.0
        var region_h := maxf(116.0, save_y - region_top - 13.0)
        var panel_y := region_top + (region_h - panel_h) * 0.5
        options_panel.position = Vector2(panel_x, panel_y)
        options_panel.size = Vector2(panel_w, panel_h)

        var left_w := panel_x - 2.0 * side_margin
        var left_top := region_top + 5.0
        var left_h := maxf(90.0, save_y - left_top - 12.0)
        var ship_w := minf(left_w * 0.96, left_h * 4.0 / 3.0)
        var ship_h := ship_w * 3.0 / 4.0
        ship_rect = Rect2(Vector2(side_margin + (left_w - ship_w) * 0.5, left_top + (left_h - ship_h) * 0.5), Vector2(ship_w, ship_h))

    ship_view.position = ship_rect.position
    _ship_home = ship_rect.position
    ship_view.size = ship_rect.size
    ship_view.pivot_offset = ship_rect.size * 0.5
    ship_glow.position = ship_rect.position - Vector2(ship_rect.size.x * 0.12, ship_rect.size.y * 0.14)
    ship_glow.size = ship_rect.size * Vector2(1.24, 1.28)

    save_button.add_theme_font_size_override("font_size", 15 if compact_landscape else 19)

func _label(text: String, size_px: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", size_px)
    label.add_theme_color_override("font_color", color)
    return label

func _unhandled_key_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        # Leaving without SAVE abandons local changes.
        get_tree().change_scene_to_file(MENU_SCENE)
        get_viewport().set_input_as_handled()
