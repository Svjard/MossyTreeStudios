extends Control
## Mobile-friendly difficulty selector. Swipe, mouse drag or tap the side badges.
## Uses one selected emblem with the neighboring difficulty previews.

signal selection_changed(difficulty: String)

const OPTIONS = ["Cadet", "Veteran", "Admiral"]
const BADGES = [
    preload("res://assets/ui/difficulty/cadet.png"),
    preload("res://assets/ui/difficulty/veteran.png"),
    preload("res://assets/ui/difficulty/admiral.png"),
]
const INKS = [Color("#53e9f4"), Color("#eac16f"), Color("#ff758a")]

var selected_index := 1
var _touch_start := -1.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_mode = Control.FOCUS_ALL
    custom_minimum_size.y = 144.0
    resized.connect(queue_redraw)

func set_difficulty(difficulty: String) -> void:
    var i := OPTIONS.find(difficulty)
    if i >= 0:
        selected_index = i
        queue_redraw()

func get_difficulty() -> String:
    return OPTIONS[selected_index]

func move_selection(direction: int) -> void:
    selected_index = posmod(selected_index + direction, OPTIONS.size())
    selection_changed.emit(OPTIONS[selected_index])
    queue_redraw()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_start = event.position.x
            accept_event()
        elif _touch_start >= 0.0:
            _end_gesture(event.position.x)
            accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _touch_start = event.position.x
            accept_event()
        elif _touch_start >= 0.0:
            _end_gesture(event.position.x)
            accept_event()
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_LEFT:
            move_selection(-1)
            accept_event()
        elif event.keycode == KEY_RIGHT:
            move_selection(1)
            accept_event()

func _end_gesture(end_x: float) -> void:
    var diff := end_x - _touch_start
    _touch_start = -1.0
    if absf(diff) >= 28.0:
        move_selection(-1 if diff > 0.0 else 1)
    elif end_x < size.x * 0.30:
        move_selection(-1)
    elif end_x > size.x * 0.70:
        move_selection(1)

func _draw() -> void:
    if size.x <= 0.0 or size.y <= 0.0:
        return
    var w := size.x
    var h := size.y
    var center_w := minf(w * 0.46, 160.0)
    var center_h := minf(h - 16.0, 138.0)
    var side_w := minf(w * 0.27, 106.0)
    var side_h := center_h * 0.78
    var center := Rect2((w - center_w) * 0.5, (h - center_h) * 0.5 - 2.0, center_w, center_h)
    var left := Rect2(maxf(3.0, center.position.x - side_w + 13.0), (h - side_h) * 0.5 - 2.0, side_w, side_h)
    var right := Rect2(minf(w - side_w - 3.0, center.end.x - 13.0), (h - side_h) * 0.5 - 2.0, side_w, side_h)

    # Side panels behind selected card, faint to create carousel depth.
    _draw_card(left, posmod(selected_index - 1, OPTIONS.size()), false)
    _draw_card(right, posmod(selected_index + 1, OPTIONS.size()), false)
    _draw_card(center, selected_index, true)

    # Arrow chevrons on the far edges, with large touch targets from _gui_input.
    var arrow := Color(0.36, 0.82, 0.93, 0.82)
    var ay := h * 0.5 - 7.0
    draw_polyline(PackedVector2Array([Vector2(14, ay - 8), Vector2(6, ay), Vector2(14, ay + 8)]), arrow, 2.5, true)
    draw_polyline(PackedVector2Array([Vector2(w - 14, ay - 8), Vector2(w - 6, ay), Vector2(w - 14, ay + 8)]), arrow, 2.5, true)

func _draw_card(rect: Rect2, index: int, active: bool) -> void:
    var ink: Color = INKS[index]
    var panel := StyleBoxFlat.new()
    panel.bg_color = Color(0.012, 0.060, 0.094, 0.97) if active else Color(0.010, 0.035, 0.058, 0.75)
    panel.border_color = ink if active else Color(ink.r, ink.g, ink.b, 0.32)
    panel.set_border_width_all(2 if active else 1)
    panel.set_corner_radius_all(9)
    draw_style_box(panel, rect)
    if active:
        draw_rect(Rect2(rect.position.x + 13.0, rect.position.y + 3.0, rect.size.x - 26.0, 2.0), ink * Color(1, 1, 1, 0.65))

    var image_h := rect.size.y * (0.70 if active else 0.77)
    var image_size := minf(rect.size.x - 14.0, image_h)
    var image_y := rect.position.y + (7.0 if active else 3.0)
    draw_texture_rect(BADGES[index], Rect2(rect.position.x + (rect.size.x - image_size) * 0.5, image_y, image_size, image_size), false,
        Color(1.0, 1.0, 1.0, 1.0 if active else 0.52))
    if active:
        var font := get_theme_default_font()
        var font_size := 17 if rect.size.x > 125.0 else 13
        draw_string(font, Vector2(rect.position.x + 5.0, rect.end.y - 11.0), OPTIONS[index].to_upper(),
            HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 10.0, font_size, ink)
