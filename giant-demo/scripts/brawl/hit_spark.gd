extends Node3D
# A short star and ring at the exact point where a blow lands. Its size follows
# the force, its long rays follow the direction of the blow.

const CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.85, 0.5);
uniform float age = 0.0;
uniform float angle = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) - angle;
	float rays = pow(abs(cos(a * 3.0)), 14.0) * 0.55 + pow(abs(cos(a)), 40.0);
	float reach = mix(0.35, 1.0, sqrt(age));
	float star = smoothstep(reach, 0.0, r) * rays * (1.0 - age);
	float core = smoothstep(0.34 * (1.0 - age), 0.0, r) * (1.0 - age);
	float ring = smoothstep(0.07, 0.0, abs(r - mix(0.15, 0.85, sqrt(age)))) * (1.0 - age) * 0.7;
	float k = clamp(star + core * 1.6 + ring, 0.0, 1.6);
	ALBEDO = mix(tint, vec3(1.0), core) * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
"""
static var shader:Shader
var pool := []
var next := 0

func _ready() -> void:
	if shader==null:
		shader=Shader.new()
		shader.code=CODE
	for i in 6:
		var m:=MeshInstance3D.new()
		var quad:=QuadMesh.new()
		quad.size=Vector2.ONE
		m.mesh=quad
		var mat:=ShaderMaterial.new()
		mat.shader=shader
		m.material_override=mat
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.hide()
		add_child(m)
		pool.append({"node":m,"mat":mat,"age":1.,"life":.2})

func burst(at:Vector3,size:float,angle:float,color:Color,life:=.2) -> void:
	var s:Dictionary=pool[next]
	next=(next+1)%pool.size()
	s.node.position=at
	s.node.scale=Vector3.ONE*size
	s.node.show()
	s.age=0.
	s.life=life
	s.mat.set_shader_parameter("angle",angle)
	s.mat.set_shader_parameter("tint",color)
	s.mat.set_shader_parameter("age",0.)

func _process(dt:float) -> void:
	for s in pool:
		if s.age>=1.: continue
		s.age=minf(1.,s.age+dt/s.life)
		s.mat.set_shader_parameter("age",s.age)
		if s.age>=1.: s.node.hide()
