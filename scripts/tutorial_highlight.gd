extends Control
## Bold, animated marker circle. Screen-wide drawing avoids scroll-edge clipping.
var target: Control
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(target):
		return
	var rect := Rect2(target.global_position - global_position, target.size)
	var center := rect.get_center()
	var radius := rect.size * 0.5 + Vector2(6, 7)
	# A flattened oval wraps wide panels as well as small labels.
	var progress := 1.0 if GameState.reduce_motion else minf(1.0, elapsed / 0.8)
	var points := PackedVector2Array()
	var count := maxi(2, int(128 * progress))
	for i in range(count + 1):
		var angle := -0.6 + TAU * float(i) / 128.0
		var x := cos(angle)
		var y := sin(angle)
		var point := center + Vector2(signf(x) * pow(absf(x), 0.5) * radius.x, signf(y) * pow(absf(y), 0.5) * radius.y)
		# Light marker irregularity instead of a rigid UI rectangle.
		point += Vector2(sin(angle * 5.0), cos(angle * 7.0)) * 0.7
		points.append(point)
	draw_polyline(points, Color(0.2, 0.0, 0.02, 0.8), 8.0, true)
	draw_polyline(points, Color("#ff1639"), 4.5, true)
