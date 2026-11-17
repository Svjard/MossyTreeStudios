extends ColorRect
## Shared full-viewport GPU starfield used by MainMenu and Settings.
## Own ShaderMaterial per instance so runtime preferences cannot leak between scenes.

const STAR_SHADER: Shader = preload("res://shaders/starfield.gdshader")

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var star_material := ShaderMaterial.new()
    star_material.shader = STAR_SHADER
    material = star_material
    apply_preferences()

func apply_preferences() -> void:
    if material is ShaderMaterial:
        (material as ShaderMaterial).set_shader_parameter(
            "motion_factor", 0.0 if GameState.reduce_motion else 1.0
        )
