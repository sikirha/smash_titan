extends Node

# One depth-tested mask for all articulated fighters. The arena and other bodies
# still write depth here, so covered limbs cannot draw a warning through a wall.
const MASK_LAYER := 1 << 18
# An outlined surface already supplies its own depth via its tagged twin.
const COLOR_ONLY_LAYER := 1 << 17
const MASK_COLORS := [Vector3(1,0,1), Vector3(0,1,1), Vector3(0,0,1)]
var mask_view := SubViewport.new()
var mask_camera := Camera3D.new()
var surface_shader := Shader.new()

func _ready() -> void:
	process_priority = 80
	mask_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mask_view.gui_disable_input = true
	mask_view.positional_shadow_atlas_size = 0
	mask_view.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	add_child(mask_view)
	mask_view.world_3d = get_viewport().world_3d
	mask_view.add_child(mask_camera)
	mask_camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	mask_camera.environment = env
	surface_shader.code = """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform vec3 tag;
void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.z += 0.008;
	POSITION = PROJECTION_MATRIX * view;
}
void fragment() { ALBEDO = tag; }
"""
	var overlay := CanvasLayer.new()
	overlay.layer = 0
	add_child(overlay)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D tags : filter_nearest, repeat_disable;
int band(vec3 c) {
	if (c.b < .96) { return -1; }
	if (c.r > .96 && c.g < .04) { return 0; }
	if (c.g > .96 && c.r < .04) { return 1; }
	if (c.r < .04 && c.g < .04) { return 2; }
	return -1;
}
void fragment() {
	int center = band(texture(tags, UV).rgb);
	vec2 texel = 1.0 / vec2(textureSize(tags, 0));
	int neighbor = -1;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			neighbor = max(neighbor, band(texture(tags, UV + vec2(float(x), float(y)) * texel).rgb));
		}
	}
	vec3 ink = neighbor == 0 ? vec3(.24,1.0,.43) : (neighbor == 1 ? vec3(1.0,.83,.15) : vec3(1.0,.22,.22));
	COLOR = vec4(ink, center < 0 && neighbor >= 0 ? .97 : 0.0);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tags",mask_view.get_texture())
	rect.material = material
	_process(0)

func _process(_dt: float) -> void:
	var view := get_viewport()
	var source := view.get_camera_3d()
	if source == null: return
	source.cull_mask &= ~MASK_LAYER
	mask_camera.cull_mask = (source.cull_mask & ~COLOR_ONLY_LAYER) | MASK_LAYER
	var pixel_size := Vector2i(view.get_texture().get_size())
	var mask_size := Vector2i(maxi(1,pixel_size.x/2),maxi(1,pixel_size.y/2))
	if mask_view.size != mask_size: mask_view.size = mask_size
	mask_camera.projection = source.projection
	mask_camera.keep_aspect = source.keep_aspect
	mask_camera.size = source.size
	mask_camera.fov = source.fov
	mask_camera.near = source.near
	mask_camera.far = source.far
	mask_camera.global_transform = source.global_transform

static func show_surface_tag(mask: MeshInstance3D, enabled: bool) -> void:
	var surface := mask.get_parent() as MeshInstance3D
	# All other surfaces, including untagged fighters, still occlude the tag.
	surface.layers = COLOR_ONLY_LAYER if enabled else 1
	mask.visible = enabled
