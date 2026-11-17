extends Control
## Vector HUD plaque styled after the reference's "AWAITING CREW COMMAND".
## Decorative only; it scales with the menu viewport and needs no texture.

const LETTERING = "A W A I T I N G   C R E W   C O M M A N D"
const CYAN = Color(0.22, 0.87, 0.97, 0.96)
const BLUE_DIM = Color(0.06, 0.46, 0.59, 0.72)
const PALE = Color(0.77, 0.98, 1.0, 1.0)
var caption: Label

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption = Label.new()
    caption.text = LETTERING
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption.add_theme_color_override("font_color", PALE)
    caption.add_theme_color_override("font_shadow_color", Color(0.0, 0.67, 0.88, 0.75))
    caption.add_theme_constant_override("shadow_offset_x", 0)
    caption.add_theme_constant_override("shadow_offset_y", 1)
    add_child(caption)
    resized.connect(_resize_contents)
    _resize_contents()

func _resize_contents() -> void:
    if caption == null:
        return
    caption.position = Vector2(13.0, 2.0)
    caption.size = Vector2(maxf(size.x - 26.0, 1.0), maxf(size.y - 4.0, 1.0))
    var font := caption.get_theme_font("font")
    var fs := 17 if size.y >= 55.0 else 13
    while fs > 9 and font.get_string_size(LETTERING, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 35.0:
        fs -= 1
    caption.add_theme_font_size_override("font_size", fs)
    queue_redraw()

func _draw() -> void:
    var w := size.x
    var h := size.y
    if w <= 32.0 or h <= 24.0:
        return

    # Clipped futuristic corners, inset frame, near-black translucent glass.
    var m := 3.0
    var cut := 10.0 if h >= 55.0 else 8.0
    var outline := PackedVector2Array([
        Vector2(m + cut, m), Vector2(w - m - cut, m),
        Vector2(w - m, m + cut), Vector2(w - m, h - m - cut),
        Vector2(w - m - cut, h - m), Vector2(m + cut, h - m),
        Vector2(m, h - m - cut), Vector2(m, m + cut), Vector2(m + cut, m)
    ])
    var face := PackedVector2Array([
        Vector2(m + cut, m), Vector2(w - m - cut, m),
        Vector2(w - m, m + cut), Vector2(w - m, h - m - cut),
        Vector2(w - m - cut, h - m), Vector2(m + cut, h - m),
        Vector2(m, h - m - cut), Vector2(m, m + cut)
    ])
    draw_colored_polygon(face, Color(0.004, 0.025, 0.042, 0.86))
    # Soft faux glow, then the precise thin cyan frame.
    draw_polyline(outline, Color(0.04, 0.75, 0.92, 0.16), 6.0, true)
    draw_polyline(outline, BLUE_DIM, 2.0, true)
    draw_polyline(outline, CYAN, 0.9, true)

    # Fine inner chamfers and small circuit-like corner details.
    var inner := 9.0
    var k := 6.0
    var top_left := PackedVector2Array([
        Vector2(inner, inner + k + 7.0), Vector2(inner, inner + k),
        Vector2(inner + k, inner), Vector2(inner + 34.0, inner)
    ])
    var top_right := PackedVector2Array([
        Vector2(w - inner - 34.0, inner), Vector2(w - inner - k, inner),
        Vector2(w - inner, inner + k), Vector2(w - inner, inner + k + 7.0)
    ])
    var bottom_left := PackedVector2Array([
        Vector2(inner, h - inner - k - 7.0), Vector2(inner, h - inner - k),
        Vector2(inner + k, h - inner), Vector2(inner + 34.0, h - inner)
    ])
    var bottom_right := PackedVector2Array([
        Vector2(w - inner - 34.0, h - inner), Vector2(w - inner - k, h - inner),
        Vector2(w - inner, h - inner - k), Vector2(w - inner, h - inner - k - 7.0)
    ])
    for corner in [top_left, top_right, bottom_left, bottom_right]:
        draw_polyline(corner, Color(0.20, 0.85, 0.99, 0.63), 1.0, true)

    # Tiny illuminated midpoint pips, seen at top/bottom in the reference.
    draw_line(Vector2(w * 0.5 - 34.0, m), Vector2(w * 0.5 + 34.0, m), Color(0.33, 0.94, 1.0, 0.36), 2.0, true)
    draw_line(Vector2(w * 0.5 - 27.0, h - m), Vector2(w * 0.5 + 27.0, h - m), Color(0.33, 0.94, 1.0, 0.28), 2.0, true)
    draw_circle(Vector2(w * 0.5, m), 1.6, Color(0.76, 1.0, 1.0, 0.88))
    draw_circle(Vector2(w * 0.5, h - m), 1.4, Color(0.65, 0.96, 1.0, 0.66))
