extends Control

const CARD_SIZE := Vector2(300, 200)
const FACES := {
    "A": preload("res://assets/cards/Ace.png"),
    "2": preload("res://assets/cards/Two.png"),
    "3": preload("res://assets/cards/Three.png"),
    "4": preload("res://assets/cards/Four.png"),
    "5": preload("res://assets/cards/Five.png"),
    "6": preload("res://assets/cards/Six.png"),
    "7": preload("res://assets/cards/Seven.png"),
    "8": preload("res://assets/cards/Eight.png"),
    "9": preload("res://assets/cards/Nine.png"),
    "10": preload("res://assets/cards/Ten.png"),
    "J": preload("res://assets/cards/Jack.png"),
    "Q": preload("res://assets/cards/Queen.png"),
    "K": preload("res://assets/cards/King.png"),
    "EMP": preload("res://assets/cards/EMP.png"),
}
# The supplied sheets read diamonds, spades, hearts, clubs in row order.
const SHEET_SLOTS := {"♦": Vector2(0, 0), "♠": Vector2(1, 0), "♥": Vector2(0, 1), "♣": Vector2(1, 1)}

var card: Dictionary:
    set(value):
        card = value
        queue_redraw()
var face_down := false
var hand_card := false
var selected := false
var _lift := 0.0
var _lift_tween: Tween

func update_selection(value: bool, animate: bool) -> void:
    if animate and value == selected:
        return
    selected = value
    if _lift_tween != null:
        _lift_tween.kill()
    var target := 1.0 if selected else 0.0
    if animate and not GameState.reduce_motion:
        _lift_tween = create_tween()
        _lift_tween.tween_method(_set_lift, _lift, target, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    else:
        _set_lift(target)

func _set_lift(amount: float) -> void:
    _lift = amount
    queue_redraw()

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)

func _draw() -> void:
    var lift_space := minf(20.0, size.y * 0.19) if hand_card else 0.0
    var resting_area := size - Vector2(0, lift_space)
    var scale_factor := minf(resting_area.x / CARD_SIZE.x, resting_area.y / CARD_SIZE.y)
    if scale_factor <= 0.0:
        return
    var extent := CARD_SIZE * scale_factor
    var resting_position := (resting_area - extent) * 0.5 + Vector2(0, lift_space)
    var bounds := Rect2(resting_position - Vector2(0, lift_space * _lift), extent)
    if face_down:
        _draw_back(bounds)
        return

    var rank := str(card.get("rank", ""))
    var face: Texture2D = FACES.get(rank)
    if face == null:
        return
    var suit := str(card.get("suit", ""))
    if rank == "EMP":
        # The two gameplay copies use red and black art without gaining a suit.
        suit = "♠" if int(card.get("copy", 1)) == 2 else "♦"
    if SHEET_SLOTS.has(suit):
        if _lift > 0.0:
            draw_rect(Rect2(resting_position, extent), Color(0.0, 0.0, 0.0, 0.38 * _lift))
        draw_texture_rect_region(face, bounds, _face_region(face, suit))
        if selected:
            draw_rect(bounds.grow(-2), Color("#61e7ff"), false, 4.0)

func _face_region(face: Texture2D, suit: String) -> Rect2:
    var sheet_size := face.get_size()
    var split := (sheet_size * 0.5).ceil()
    var slot: Vector2 = SHEET_SLOTS[suit]
    var first := split * slot
    var last := Vector2(split.x if slot.x == 0 else sheet_size.x,
        split.y if slot.y == 0 else sheet_size.y)
    return Rect2(first, last - first)

func _draw_back(bounds: Rect2) -> void:
    var outline := StyleBoxFlat.new()
    outline.bg_color = Color("#163349")
    outline.border_color = Color("#ba9a63")
    outline.set_border_width_all(1)
    outline.set_corner_radius_all(3)
    draw_style_box(outline, bounds)
    var center := bounds.get_center()
    var radius := bounds.size.y * 0.22
    draw_polyline(PackedVector2Array([
        center + Vector2(-radius, 0), center + Vector2(0, -radius),
        center + Vector2(radius, 0), center + Vector2(0, radius),
        center + Vector2(-radius, 0),
    ]), outline.border_color, 1.0, true)
