extends RefCounted

# Only the visible skin surrounding the sampled contact point receives tint.
# The base material, including team colors and hit feedback, stays on the mesh.
static var skin_shader: Shader
var skin: ShaderMaterial
var painted: Array[MeshInstance3D] = []
var selected: Dictionary = {}
var in_reach := false

func place(anchors: Array, pieces: Array[MeshInstance3D], id: String, reachable: bool) -> void:
	if id != selected.get("id", ""):
		for piece in painted:
			piece.material_overlay = null
		painted.clear()
		selected = {}
		for anchor in anchors:
			if anchor.id == id:
				selected = anchor
				break
		if selected.is_empty(): return
		if skin == null: _make_skin()
		var bone: Node3D = selected.joint
		var rear_foot := id.ends_with("_ankle") or id.ends_with("_heel") or id.ends_with("_achilles")
		for piece in pieces:
			if piece.get_parent() == bone or (rear_foot and piece.get_parent() == bone.get_parent()) or (id.ends_with("_hand") and bone.is_ancestor_of(piece)):
				piece.material_overlay = skin
				painted.append(piece)
		in_reach = not reachable
	if selected.is_empty(): return
	if reachable != in_reach:
		in_reach = reachable
		skin.set_shader_parameter("tint", Color("#50e9d1") if reachable else Color("#ffb159"))
	update_pose()

func update_pose() -> void:
	if selected.is_empty(): return
	var bone: Node3D = selected.joint
	skin.set_shader_parameter("center", bone.to_global(selected.offset))
	skin.set_shader_parameter("radius", float(selected.radius) * 1.24 * bone.global_basis.get_scale().y)

func _make_skin() -> void:
	if skin_shader == null:
		skin_shader = Shader.new()
		skin_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color;
uniform vec3 center;
uniform float radius;
varying vec3 world_position;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float d = distance(world_position, center) / max(radius, 0.0001);
	if (d >= 1.0) { discard; }
	ALBEDO = tint.rgb;
	EMISSION = tint.rgb * 0.34;
	ROUGHNESS = 0.84;
	ALPHA = 1.0 - smoothstep(0.68, 1.0, d);
}
"""
	skin = ShaderMaterial.new()
	skin.shader = skin_shader
