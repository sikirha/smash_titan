extends MeshInstance3D
# The balance ring at a fighter's feet: a gradient toward the side it is about to
# fall to, pale when steady and red at the tipping point.

var mat:ShaderMaterial
static var code:Shader

func _init() -> void:
	var quad:=PlaneMesh.new()
	quad.size=Vector2(2,2)
	mesh=quad
	if code==null:
		code=Shader.new()
		code.code="""
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
uniform vec2 lean = vec2(0.0);
uniform vec3 base : source_color = vec3(0.6, 0.95, 0.85);
uniform float strength = 1.0;
uniform float struggle = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float m = clamp(length(lean), 0.0, 1.0);
	float toward = m > 0.02 ? dot(normalize(p + 1e-5), normalize(lean)) : 0.0;
	float arc = smoothstep(mix(0.9, -0.1, m), 1.0, toward) * smoothstep(0.04, 0.25, m);
	float inner = mix(0.86, 0.60, arc * m);
	float band = smoothstep(inner - 0.02, inner, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float wash = arc * smoothstep(0.15, 1.0, r) * (1.0 - smoothstep(0.97, 1.0, r)) * m * 0.7;
	vec3 hot = mix(vec3(1.0, 0.82, 0.25), vec3(1.0, 0.16, 0.08), smoothstep(0.35, 0.85, m));
	hot *= 1.0 + 0.5 * struggle * sin(TIME * 22.0);
	ALBEDO = mix(base, hot, arc);
	ALPHA = clamp(band * mix(0.40, 1.0, arc) + wash, 0.0, 1.0) * strength;
}
"""
	mat=ShaderMaterial.new()
	mat.shader=code
	material_override=mat
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func tint(c:Color) -> void:
	mat.set_shader_parameter("base",c)

func show_for(f) -> void:
	visible=f.alive() and not (f.state in ["held","climb","down","ko","win","thrown"])
	var r:float=.42*f.h
	global_transform=Transform3D(Basis().scaled(Vector3(r,1,r)),Vector3(f.position.x,f.position.y-f.lift+minf(.009*f.h+.04,.02*f.h),f.position.z))
	mat.set_shader_parameter("lean",f.tilt if f.state!="fall" else f.fall_dir)
	mat.set_shader_parameter("struggle",1. if f.state=="teeter" else 0.)
