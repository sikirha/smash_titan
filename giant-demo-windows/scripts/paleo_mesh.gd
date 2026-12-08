extends RefCounted

# A single vertex-coloured mesh holds the static valley. Separate meshes use the
# same palette and lighting for objects that can be struck or picked out.
var surface := SurfaceTool.new()
var material := StandardMaterial3D.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=1.0
	material.cull_mode=BaseMaterial3D.CULL_DISABLED

func finish() -> Mesh:
	surface.set_material(material)
	return surface.commit()

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,out:Vector3) -> void:
	var norm:Vector3=(c-a).cross(b-a)
	if norm.length_squared()<.0000000001: return
	norm=norm.normalized()
	if norm.dot(out)<0:
		var exchange:=b
		b=c
		c=exchange
		norm=-norm
	for vertex in [a,b,c]:
		surface.set_normal(norm)
		surface.set_color(tint)
		surface.add_vertex(vertex)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,out:Vector3) -> void:
	tri(a,b,c,tint,out)
	tri(a,c,d,tint,out)

func tube(a:Vector3,b:Vector3,rad_a:float,rad_b:float,tint:Color,sides:=7) -> void:
	var axis:Vector3=(b-a).normalized()
	var tangent:Vector3=axis.cross(Vector3.BACK if absf(axis.z)<.84 else Vector3.RIGHT).normalized()
	var right:Vector3=axis.cross(tangent)
	for i in sides:
		var angle:=TAU*float(i)/sides
		var next:=angle+TAU/sides
		var u:=tangent*cos(angle)+right*sin(angle)
		var v:=tangent*cos(next)+right*sin(next)
		quad(a+u*rad_a,a+v*rad_a,b+v*rad_b,b+u*rad_b,tint.lightened(.035 if i%3==0 else 0.0),u+v)
		if rad_b>0.015: tri(b,b+v*rad_b,b+u*rad_b,tint.lightened(.04),axis)

func bulb(center:Vector3,extent:Vector3,tint:Color,slices:=8,rings:=4,twist:=0.0) -> void:
	for tier in rings:
		var lo:float=-PI*.5+PI*float(tier)/rings
		var hi:float=lo+PI/rings
		for i in slices:
			var angle:float=TAU*float(i)/slices+twist
			var step:float=TAU/slices
			var skew:float=.14*sin(tier*1.3)
			var skew_next:float=.14*sin((tier+1)*1.3)
			var a:=Vector3(cos(angle+skew)*cos(lo),sin(lo),sin(angle+skew)*cos(lo))
			var b:=Vector3(cos(angle+step+skew)*cos(lo),sin(lo),sin(angle+step+skew)*cos(lo))
			var c:=Vector3(cos(angle+step+skew_next)*cos(hi),sin(hi),sin(angle+step+skew_next)*cos(hi))
			var d:=Vector3(cos(angle+skew_next)*cos(hi),sin(hi),sin(angle+skew_next)*cos(hi))
			quad(center+extent*a,center+extent*b,center+extent*c,center+extent*d,tint.lightened(.045 if (i+tier)%4==0 else 0.0),a+b+c+d)

func leaf(base:Vector3,tip:Vector3,width:float,arch:float,tint:Color) -> void:
	var forward:=Vector3(tip.x-base.x,0,tip.z-base.z).normalized()
	var side:=Vector3(-forward.z,0,forward.x)*width
	var mid:=base.lerp(tip,.44)+Vector3.UP*arch
	var fold:=mid+Vector3.UP*width*.28
	tri(base,mid+side,fold,tint,Vector3.UP)
	tri(fold,mid+side,tip,tint,Vector3.UP)
	tri(base,fold,mid-side,tint.darkened(.16),Vector3.UP)
	tri(mid-side,fold,tip,tint.darkened(.16),Vector3.UP)
