extends RefCounted

const OFFWHITE = Color(0.88, 0.95, 0.98, 1.0)
const CYAN = Color(0.29, 0.81, 0.99, 1.0)

static func create(value: String, primary: bool) -> Button:
    var button := Button.new()
    button.text = value
    apply_style(button, primary)
    return button

static func apply_style(button: Button, primary: bool) -> void:
    button.focus_mode = Control.FOCUS_ALL
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.add_theme_color_override("font_color", OFFWHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color(0.05, 0.14, 0.22))
    button.add_theme_font_size_override("font_size", 19)
    button.add_theme_stylebox_override("normal", button_style(primary, false))
    button.add_theme_stylebox_override("hover", button_style(primary, true))
    button.add_theme_stylebox_override("pressed", button_style(true, true))
    button.add_theme_stylebox_override("focus", _focus_style())

static func button_style(primary: bool, hover: bool) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.08, 0.37, 0.54, 0.90) if primary else Color(0.015, 0.07, 0.12, 0.93)
    if hover:
        style.bg_color = Color(0.28, 0.75, 0.91, 0.95)
    style.border_color = CYAN if primary or hover else Color(0.22, 0.56, 0.73, 0.84)
    style.set_border_width_all(2 if primary or hover else 1)
    style.set_corner_radius_all(8)
    style.content_margin_left = 10
    style.content_margin_right = 10
    return style

static func _focus_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color.TRANSPARENT
    style.border_color = Color(0.84, 0.96, 1.0, 1.0)
    style.set_border_width_all(2)
    style.set_corner_radius_all(8)
    return style
