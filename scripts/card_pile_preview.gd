extends AcceptDialog

const CARD = preload("res://scripts/board_card.gd")
const MENU_BUTTON = preload("res://scripts/menu_button.gd")

var cards: Array
var enemy_suit := ""
var empty_message := "No cards."
var preview_width := 320.0
var _preview: Control
var _position: Label
var _index := 0
var _pressed := false
var _swipe_start := Vector2.ZERO

func _ready() -> void:
    ok_button_text = "Close"
    confirmed.connect(queue_free)
    canceled.connect(queue_free)
    if cards.is_empty():
        dialog_text = empty_message
        return

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 8)
    add_child(content)
    _preview = CARD.new()
    _preview.custom_minimum_size = Vector2(preview_width, preview_width / CARD.CARD_SIZE.aspect())
    content.add_child(_preview)
    _preview.mouse_filter = Control.MOUSE_FILTER_STOP
    _preview.gui_input.connect(_swipe)

    var navigation := HBoxContainer.new()
    content.add_child(navigation)
    var previous := _nav_button(navigation, "‹", "Previous card", -1)
    _position = Label.new()
    _position.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _position.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _position.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    navigation.add_child(_position)
    var next := _nav_button(navigation, "›", "Next card", 1)
    previous.visible = cards.size() > 1
    next.visible = cards.size() > 1
    _browse(0)

func _nav_button(parent: Control, caption: String, hint: String, step: int) -> Button:
    var button := MENU_BUTTON.create(caption, false)
    button.tooltip_text = hint
    button.custom_minimum_size = Vector2(44, 44)
    button.pressed.connect(_browse.bind(step))
    parent.add_child(button)
    return button

func _browse(step: int) -> void:
    _index = posmod(_index + step, cards.size())
    var card: Dictionary = cards[_index]
    var jammed: bool = not enemy_suit.is_empty() and card["rank"] == "A" and card["suit"] == enemy_suit
    _preview.face_down = jammed
    _preview.card = card
    _position.text = "%d / %d" % [_index + 1, cards.size()]
    if jammed:
        _position.text += " · Jammed Tag"

func _swipe(event: InputEvent) -> void:
    if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
        return
    if event.pressed:
        _pressed = true
        _swipe_start = event.position
    elif _pressed:
        _pressed = false
        var drag: Vector2 = event.position - _swipe_start
        if absf(drag.x) >= 28.0 and absf(drag.x) > absf(drag.y) * 1.25:
            _browse(-1 if drag.x > 0.0 else 1)
