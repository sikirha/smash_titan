extends "res://scripts/brawl/giant_rig.gd"
# The giant of the castle: the common giant's body with plates riveted on. A plate
# that has taken enough comes off (ArmourGiant decides) and shows what is under it.

const Geo := preload("res://scripts/paleo_mesh.gd")
const STEEL := Color("#8f969d")
const EDGE := Color("#c79a3f")
const RUST := Color("#6b5d50")

var plates := {}                # part -> meshes on the bones
var plate_mat:ShaderMaterial
var skin_tint := Color("#b0a593")
const PLATE_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform float fade = 1.0;
uniform float flash = 0.0;
varying vec3 o;
float bayer(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5); }
void vertex() { o = VERTEX; }
void fragment() {
	if (fade < 0.99 && bayer(FRAGCOORD.xy) >= fade) discard;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	// Centuries of rain and moss.
	float n = hash(floor(o * 34.0)) * 0.5 + hash(floor(o * 90.0)) * 0.5;
	ALBEDO = c * (0.72 + 0.45 * n);
	METALLIC = 0.35;
	ROUGHNESS = 0.45 + 0.25 * n;
	SPECULAR = 0.5;
	EMISSION = vec3(1.0, 0.45, 0.3) * flash * 0.4;
}
"""

func setup(_kind,_glow:=Color("#ff7a3a"),_hair:="Hair_Long",_hair_color:=Color("#4a4640")) -> void:
	super.setup(skin_tint,_glow,_hair,_hair_color)
	dress()

func dress() -> void:
	plate_mat=ShaderMaterial.new()
	plate_mat.shader=Shader.new()
	plate_mat.shader.code=PLATE_CODE
	_plate("head","Head",func(g):
		g.bulb(Vector3(0,.10,.015),Vector3(.128,.165,.145),STEEL,14,7)
		g.tube(Vector3(0,-.055,.015),Vector3(0,.03,.02),.105,.125,STEEL.darkened(.1),14)
		g.tube(Vector3(-.075,.095,.155),Vector3(.075,.095,.155),.012,.012,Color("#ff8a3a"),5)
		for i in 5: g.tube(Vector3(-.05+.025*i,.045,.148),Vector3(-.05+.025*i,.0,.140),.006,.006,Color("#1c1c1e"),4)
		g.tube(Vector3(0,.25,.05),Vector3(0,.27,-.13),.018,.012,EDGE,6)
		for s in [-1.,1.]:
			g.tube(Vector3(s*.11,.16,0),Vector3(s*.22,.24,.0),.034,.026,Color("#d9ccb0"),7)
			g.tube(Vector3(s*.22,.24,0),Vector3(s*.27,.40,.03),.026,.003,Color("#d9ccb0"),7))
	_plate("chest","spine_03",func(g):
		g.bulb(Vector3(0,.05,.045),Vector3(.225,.215,.165),STEEL,16,8)
		g.bulb(Vector3(0,.05,-.045),Vector3(.215,.205,.130),STEEL.darkened(.12),14,7)
		g.tube(Vector3(0,.22,.02),Vector3(0,.255,.02),.135,.115,EDGE,14)
		g.tube(Vector3(0,.18,.200),Vector3(0,-.10,.200),.018,.012,EDGE,5)
		g.tube(Vector3(-.10,.06,.196),Vector3(.10,.06,.196),.014,.014,EDGE,5))
	_plate("belly","pelvis",func(g):
		g.tube(Vector3(0,.10,.0),Vector3(0,.03,.0),.185,.200,EDGE.darkened(.3),16)
		for i in 9:
			var a:=TAU*i/9.
			g.tube(Vector3(sin(a)*.150,.05,cos(a)*.125),Vector3(sin(a)*.225,-.20,cos(a)*.185),.075,.085,STEEL.darkened(.07*(i%2)),7))
	for s in ["l","r"]:
		_plate("arms","upperarm_"+s,func(g):
			g.bulb(Vector3(0,.02,0),Vector3(.125,.115,.125),STEEL,12,6)
			g.bulb(Vector3(0,.09,0),Vector3(.108,.10,.108),STEEL.darkened(.1),12,5)
			for i in 3: g.tube(Vector3(-.05+.05*i,-.05,0),Vector3(-.07+.07*i,-.16,0),.018,.002,EDGE,5))
		_plate("arms","lowerarm_"+s,func(g):
			g.tube(Vector3(0,.0,0),Vector3(0,.20,0),.070,.054,STEEL,10)
			g.tube(Vector3(0,.18,0),Vector3(0,.215,0),.060,.064,EDGE,10))
		_plate("legs","thigh_"+s,func(g): g.tube(Vector3(0,.12,0),Vector3(0,.36,0),.112,.088,STEEL.darkened(.06),12))
		_plate("legs","calf_"+s,func(g):
			g.bulb(Vector3(0,.01,.02),Vector3(.082,.075,.088),EDGE.darkened(.15),10,5)
			g.tube(Vector3(0,.05,0),Vector3(0,.36,0),.086,.062,STEEL,12))

# f draws it in metres of the rest body around the joint, limbs running along +y.
func _plate(part:String,joint:String,f:Callable) -> void:
	if not bone.has(joint): return
	var g:=Geo.new()
	f.call(g)
	var hold:=BoneAttachment3D.new()
	skel.add_child(hold)
	hold.bone_name=joint
	hold.bone_idx=bone[joint]
	var m:=MeshInstance3D.new()
	m.mesh=g.finish()
	m.material_override=plate_mat
	m.extra_cull_margin=1.
	hold.add_child(m)
	# Trunk joints turn with the bone's own rest frame: undo it, so that up is up.
	if part in ["head","chest","belly"]: m.transform.basis=skel.get_bone_global_rest(bone[joint]).basis.orthonormalized().inverse()
	if not plates.has(part): plates[part]=[]
	plates[part].append(m)

func shed(part:String) -> Array:
	var out:=[]
	for m in plates.get(part,[]):
		out.append(m.global_position)
		m.hide()
	return out

func sync(f,dt:float) -> void:
	super.sync(f,dt)
	if plate_mat!=null:
		plate_mat.set_shader_parameter("fade",fade)
		plate_mat.set_shader_parameter("flash",f.flash)
