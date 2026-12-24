extends "res://scripts/jurassic/dino_rig.gd"
# Four-legged Ice Age animals: one skeleton, a table of proportions for each kind.
# Everything is in body heights (1 = highest point of the standing animal), nose
# toward +z, the animal's own left toward +x. The rules see the same joints as on
# the dinosaurs.

const LEGS := [["foot_r",-1.,.0],["foot_l",1.,.5],["fore_r",-1.,.25],["fore_l",1.,.75]]
const GALLOP := [.0,.12,.50,.62]

# trunk rows: along, height off the middle, half width, half height.
# neck: root, links, radii, how far it points up; head: length, half width, tilt down.
# leg: thigh, knee, shank and foot radii; hock: length of the raised hind foot.
const SPECS := {
	"wolf": {"mid":.645,"coat":Color("#6d675f"),"pale":Color("#b5ab98"),"dark":Color("#33302d"),
		"trunk":[Vector4(-.40,.035,.05,.06),Vector4(-.33,.03,.115,.135),Vector4(-.18,.015,.118,.145),Vector4(.0,.0,.132,.170),Vector4(.18,.005,.142,.200),Vector4(.30,.035,.120,.175),Vector4(.40,.07,.075,.10)],
		"neck":[Vector3(0,.08,.32),[.11,.10],[.145,.120,.092],.62],"head":[.29,.086,.10],
		"tail":[Vector3(0,.05,-.37),4,.115,.050,.034,.75],"hip":Vector3(.065,.62,-.29),"shoulder":Vector3(.072,.60,.26),
		"leg":[.095,.052,.032,.036],"hock":.18,"fur":.05},
	"smilodon": {"mid":.60,"coat":Color("#85694a"),"pale":Color("#b9a98a"),"dark":Color("#4a3828"),
		"trunk":[Vector4(-.46,.0,.045,.05),Vector4(-.38,.0,.115,.125),Vector4(-.20,.0,.120,.140),Vector4(.0,.01,.135,.160),Vector4(.20,.05,.150,.195),Vector4(.34,.08,.130,.165),Vector4(.43,.11,.08,.10)],
		"neck":[Vector3(0,.12,.36),[.11,.10],[.135,.120,.100],.42],"head":[.27,.112,.12],
		"tail":[Vector3(0,.03,-.44),3,.055,.035,.026,.9],"hip":Vector3(.085,.56,-.31),"shoulder":Vector3(.105,.60,.26),
		"leg":[.100,.062,.044,.055],"hock":.15,"fur":.0},
	"bear": {"mid":.62,"coat":Color("#573a27"),"pale":Color("#6f5138"),"dark":Color("#3c2819"),
		"trunk":[Vector4(-.42,-.02,.08,.09),Vector4(-.35,.0,.17,.19),Vector4(-.15,.01,.195,.225),Vector4(.05,.02,.200,.235),Vector4(.22,.11,.185,.255),Vector4(.34,.10,.140,.185),Vector4(.42,.09,.09,.11)],
		"neck":[Vector3(0,.10,.36),[.11,.10],[.155,.135,.110],.10],"head":[.27,.105,.22],
		"tail":[Vector3(0,.04,-.40),2,.045,.035,.030,1.2],"hip":Vector3(.115,.52,-.27),"shoulder":Vector3(.125,.54,.24),
		"leg":[.125,.085,.066,.075],"hock":.09,"fur":.05},
	"rhino": {"mid":.60,"coat":Color("#573828"),"pale":Color("#3f291d"),"dark":Color("#33251d"),
		"trunk":[Vector4(-.55,.02,.09,.10),Vector4(-.46,.03,.19,.20),Vector4(-.22,.01,.225,.245),Vector4(.0,.01,.232,.255),Vector4(.20,.09,.215,.290),Vector4(.34,.12,.175,.255),Vector4(.46,.08,.120,.150)],
		"neck":[Vector3(0,.10,.40),[.11,.10],[.190,.165,.130],-.30],"head":[.44,.100,.34],
		"tail":[Vector3(0,.10,-.53),3,.07,.026,.020,1.2],"hip":Vector3(.125,.50,-.36),"shoulder":Vector3(.13,.50,.28),
		"leg":[.120,.085,.066,.078],"hock":.09,"fur":.11},
	"elasmotherium": {"mid":.63,"coat":Color("#63564a"),"pale":Color("#40372f"),"dark":Color("#322b26"),
		"trunk":[Vector4(-.50,.02,.08,.09),Vector4(-.42,.02,.165,.18),Vector4(-.20,.01,.200,.220),Vector4(.0,.03,.208,.235),Vector4(.18,.11,.190,.262),Vector4(.31,.12,.150,.215),Vector4(.42,.09,.105,.135)],
		"neck":[Vector3(0,.11,.36),[.11,.10],[.165,.145,.115],-.02],"head":[.38,.090,.38],
		"tail":[Vector3(0,.08,-.48),4,.07,.024,.018,1.1],"hip":Vector3(.110,.54,-.33),"shoulder":Vector3(.115,.55,.25),
		"leg":[.105,.070,.052,.062],"hock":.11,"fur":.08},
	"mammoth": {"mid":.58,"coat":Color("#5e3520"),"pale":Color("#432717"),"dark":Color("#2f1d14"),
		"trunk":[Vector4(-.39,-.05,.07,.08),Vector4(-.33,-.04,.145,.165),Vector4(-.16,.0,.178,.205),Vector4(.0,.03,.185,.215),Vector4(.14,.08,.172,.225),Vector4(.25,.09,.135,.190),Vector4(.33,.10,.10,.13)],
		"neck":[Vector3(0,.13,.27),[.06,.05],[.140,.130,.120],.20],"head":[.17,.115,.05],
		"tail":[Vector3(0,.03,-.37),4,.065,.022,.014,1.25],"hip":Vector3(.095,.42,-.23),"shoulder":Vector3(.100,.45,.17),
		"leg":[.092,.068,.058,.068],"hock":.05,"fur":.13},
}

var kind := "wolf"
var spec := {}
var trunk := Node3D.new()
var neck := []
var skull := Node3D.new()
var jawbone := Node3D.new()
var tail := []
var legs := []                  # {thigh, shin, foot, upper, lower, root}
var nose := []                  # the mammoth's trunk
var horn := [Vector3.ZERO,Vector3(0,0,.2)]    # base and tip on the skull
var hide_mat := StandardMaterial3D.new()
var gaze := Vector2.ZERO
var bow := 0.                   # head down for a charge or a shove
var rush := 0.                  # share of the gallop
var hug := 0.                   # clinging to somebody

func setup(name:String) -> void:
	kind=name
	spec=SPECS[name]
	unit=1.
	phase=randf()*TAU
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=1.
	add_child(trunk)
	_build_trunk()
	_build_neck()
	_build_head()
	_build_tail()
	_build_legs()

func skin() -> StandardMaterial3D:
	return hide_mat

func _mesh(host:Node3D,s) -> void:
	var piece:=MeshInstance3D.new()
	piece.mesh=s.surface.commit()
	piece.material_override=hide_mat
	piece.extra_cull_margin=.5
	host.add_child(piece)

func _joint(host:Node3D,at:Vector3) -> Node3D:
	var n:=Node3D.new()
	host.add_child(n)
	n.position=at
	return n

# --- body --------------------------------------------------------------------------------

func _build_trunk() -> void:
	var s:=Model.BodySurface.new()
	var smooth:=_dense(spec.trunk)
	s.loft(smooth,spec.coat,spec.pale,14)
	if spec.fur>0.: _coat(s,smooth)
	if kind=="smilodon":
		for i in 22:
			# Faint spots along the back.
			var r:Vector4=smooth[2+i%(smooth.size()-4)]
			var a:=.5+.9*fposmod(i*.37,1.)
			var x:=1. if i%2 else -1.
			s.lentil(Vector3(x*sin(a)*r.z*.985,r.y+cos(a)*r.w*.985,r.x+.02*(i%3)),Vector3(.012,.012,.020),spec.coat.darkened(.30))
	if kind=="wolf":
		for i in smooth.size()-2:
			var r:Vector4=smooth[i+1]
			s.limb(Vector3(0,r.y+r.w*.80,r.x),Vector3(0,r.y+r.w*1.10,r.x-.05),.030,.004,spec.dark,1.6,5)
	_mesh(trunk,s)

# Rows between the given ones, on a curve, so flanks are round.
func _dense(rows:Array) -> Array:
	var out:=[]
	for i in rows.size()-1:
		var a:Vector4=rows[maxi(0,i-1)]
		var b:Vector4=rows[i]
		var c:Vector4=rows[i+1]
		var d:Vector4=rows[mini(rows.size()-1,i+2)]
		out.append(b)
		var mid:=(b+c)*.5+(b+c-a-d)*.0625
		out.append(mid)
	out.append(rows[-1])
	return out

# Hanging hair: rows of locks along the flank and under the belly.
func _coat(s,rows:Array) -> void:
	var long:float=spec.fur
	for i in range(1,rows.size()-1):
		var r:Vector4=rows[i]
		for x:float in [-1.,1.]:
			for k in 3:
				var a:float=[1.20,1.75,2.35][k]+.12*(i%2)
				if k==0 and kind!="mammoth": continue
				var p:=Vector3(x*sin(a)*r.z,r.y+cos(a)*r.w,r.x)
				var out:=Vector3(x*sin(a),cos(a)*.3-1.1,-.15+.1*((i+k)%2)).normalized()
				var tone:Color=spec.coat.lerp(spec.pale,[.0,.35,.75][k]).darkened(.05*((i*3+k)%3))
				s.limb(p-Vector3(x*sin(a),cos(a),0)*.012+Vector3.UP*long*.4,p+out*long*(.75+.3*k),long*.50+.014,.004,tone,.45,6)

func _build_neck() -> void:
	var n:Array=spec.neck
	var host:Node3D=trunk
	var at:Vector3=n[0]
	for i in n[1].size():
		var link:=_joint(host,at)
		neck.append(link)
		var r0:float=n[2][i]
		var r1:float=n[2][i+1]
		var l:float=n[1][i]
		var s:=Model.BodySurface.new()
		s.loft([Vector4(-.05,0,r0*.85,r0*.95),Vector4(.0,0,r0,r0*1.08),Vector4(l*.6,0,lerpf(r0,r1,.6),lerpf(r0,r1,.6)*1.08),Vector4(l+.03,0,r1,r1*1.05)],spec.coat,spec.pale,12)
		if spec.fur>.03 or kind=="wolf":
			# A mane.
			for k in 7:
				var a:=-1.9+k*.633
				var p:=Vector3(sin(a)*r0*.95,cos(a)*r0,l*.5)
				s.limb(p,p+Vector3(sin(a)*.4,cos(a)*.4-.55,-.75).normalized()*(.07+spec.fur*.8),.045,.003,(spec.dark if kind in ["elasmotherium","wolf"] and absf(a)<.8 else spec.coat).darkened(.06*(k%2)),.7,5)
		_mesh(link,s)
		host=link
		at=Vector3(0,0,l)
	host.add_child(skull)
	skull.position=at

func _eyes(s,x:float,y:float,z:float,r:float,iris:Color) -> void:
	for e:float in [-1.,1.]:
		s.lentil(Vector3(e*x,y,z),Vector3(r*.6,r,r*1.2),spec.dark.darkened(.4))
		s.lentil(Vector3(e*(x+r*.30),y,z+r*.15),Vector3(r*.40,r*.62,r*.70),iris)
		s.lentil(Vector3(e*(x+r*.55),y,z+r*.25),Vector3(r*.25,r*.42,r*.34),Color("#14110d"))

func _ears(s,x:float,y:float,z:float,size:float,out:float) -> void:
	for e:float in [-1.,1.]:
		var root:=Vector3(e*x,y,z)
		s.fin(root+Vector3(-e*size*.3,0,.0),root+Vector3(e*size*.45,-size*.1,0),root+Vector3(e*size*out,size,-size*.15),size*.16,spec.coat.darkened(.12))

func _build_head() -> void:
	var l:float=spec.head[0]
	var w:float=spec.head[1]
	var s:=Model.BodySurface.new()
	var j:=Model.BodySurface.new()
	skull.add_child(jawbone)
	match kind:
		"wolf":
			s.loft([Vector4(-.05,.0,w*.8,w*.9),Vector4(.03,.012,w,w),Vector4(.09,.008,w*.86,w*.80),Vector4(.13,-.012,w*.52,w*.46),Vector4(.22,-.020,w*.42,w*.36),Vector4(l,-.022,w*.26,w*.24)],spec.coat,spec.pale,12)
			s.lentil(Vector3(0,-.010,l),Vector3(.018,.015,.016),Color("#191512"))
			_eyes(s,w*.66,.030,.092,.014,Color("#e0b040"))
			_ears(s,w*.55,.055,.015,.085,.35)
			for e:float in [-1.,1.]: s.limb(Vector3(e*.018,-.030,l-.02),Vector3(e*.018,-.062,l-.018),.007,.001,Color("#f6efdc"),1.,5)
			j.loft([Vector4(-.02,0,w*.5,.022),Vector4(.08,-.004,w*.38,.020),Vector4(l-.075,-.002,w*.22,.012)],spec.pale,spec.pale,8)
			jawbone.position=Vector3(0,-.045,.05)
		"smilodon":
			s.loft([Vector4(-.05,.0,w*.85,w*.95),Vector4(.03,.015,w,w*1.02),Vector4(.10,.008,w*.90,w*.86),Vector4(.16,-.012,w*.66,w*.62),Vector4(l-.02,-.024,w*.56,w*.46),Vector4(l,-.026,w*.34,w*.28)],spec.coat,spec.pale,12)
			s.lentil(Vector3(0,-.002,l-.004),Vector3(.022,.015,.016),Color("#5a3026"))
			_eyes(s,w*.70,.036,.118,.017,Color("#d9a531"))
			_ears(s,w*.72,.075,.02,.060,.45)
			for e:float in [-1.,1.]:
				# The sabres, in two pieces so that they curve back.
				s.limb(Vector3(e*.036,-.040,l-.045),Vector3(e*.037,-.115,l-.046),.015,.011,Color("#f8f1dc"),1.4,7)
				s.limb(Vector3(e*.037,-.115,l-.046),Vector3(e*.036,-.185,l-.068),.011,.001,Color("#f8f1dc"),1.4,7)
			j.loft([Vector4(-.02,0,w*.55,.030),Vector4(.08,-.006,w*.44,.028),Vector4(l-.09,-.002,w*.34,.020)],spec.pale,spec.pale,8)
			jawbone.position=Vector3(0,-.062,.06)
		"bear":
			s.loft([Vector4(-.05,.0,w*.9,w*.95),Vector4(.03,.015,w,w),Vector4(.10,.005,w*.82,w*.80),Vector4(.15,-.018,w*.50,w*.48),Vector4(l-.02,-.022,w*.40,w*.38),Vector4(l,-.022,w*.24,w*.22)],spec.coat,spec.pale,12)
			s.lentil(Vector3(0,.000,l),Vector3(.024,.018,.018),Color("#191512"))
			_eyes(s,w*.62,.036,.120,.013,Color("#4a2f16"))
			for e:float in [-1.,1.]: s.lentil(Vector3(e*w*.78,.085,.0),Vector3(.034,.036,.016),spec.coat.darkened(.15))
			j.loft([Vector4(-.02,0,w*.5,.026),Vector4(.08,-.004,w*.36,.024),Vector4(l-.08,-.002,w*.24,.014)],spec.pale,spec.pale,8)
			jawbone.position=Vector3(0,-.058,.06)
		"rhino","elasmotherium":
			var big:bool=kind=="elasmotherium"
			s.loft([Vector4(-.06,.0,w*1.05,w*1.15),Vector4(.03,.012,w*1.05,w*1.12),Vector4(l*.36,.004,w*.88,w*.88),Vector4(l*.66,-.010,w*.72,w*.72),Vector4(l*.88,-.020,w*.76,w*.66),Vector4(l,-.028,w*.52,w*.42)],spec.coat,spec.pale,12)
			_eyes(s,w*.80,.026,l*.36,.014,Color("#3a2414"))
			_ears(s,w*.72,.085,.0,.075,.55)
			for e:float in [-1.,1.]: s.lentil(Vector3(e*w*.50,-.004,l*.93),Vector3(.010,.014,.014),spec.dark.darkened(.3))
			var bone:=Color("#c9b48c")
			var tip_:=Color("#6f5c42")
			if big:
				# One horn on a domed forehead, as long as a man is tall.
				s.lentil(Vector3(0,.075,l*.40),Vector3(.075,.060,.090),spec.dark)
				horn=[Vector3(0,.09,l*.42),Vector3(0,.60,l*.98)]
				s.limb(horn[0],Vector3(0,.34,l*.62),.062,.040,bone.darkened(.15),1.,9)
				s.limb(Vector3(0,.34,l*.62),horn[1],.040,.003,bone,1.,9)
			else:
				horn=[Vector3(0,.050,l*.84),Vector3(0,.50,l*1.16)]
				s.limb(horn[0],Vector3(0,.27,l*1.06),.030,.022,tip_,2.3,8)
				s.limb(Vector3(0,.27,l*1.06),horn[1],.022,.002,bone,2.3,8)
				s.limb(Vector3(0,.075,l*.50),Vector3(0,.215,l*.54),.026,.002,tip_,1.8,7)
			j.loft([Vector4(-.02,0,w*.62,.036),Vector4(l*.4,-.004,w*.52,.032),Vector4(l*.78,.004,w*.50,.022)],spec.pale,spec.pale,8)
			jawbone.position=Vector3(0,-.082,.06)
		"mammoth":
			s.loft([Vector4(-.08,.0,w*.9,.13),Vector4(-.02,.030,w*1.08,.165),Vector4(.05,.030,w*1.08,.165),Vector4(.11,-.005,w*.90,.130),Vector4(l,-.045,w*.55,.080)],spec.coat,spec.pale,14)
			# Domed crown with a tuft.
			s.lentil(Vector3(0,.160,.02),Vector3(.085,.075,.090),spec.coat.darkened(.08))
			for k in 9: s.limb(Vector3(.05*sin(k*2.1),.20,.02+.05*cos(k*2.1)),Vector3(.10*sin(k*2.1),.215+.02*(k%2),-.03+.09*cos(k*2.1)),.024,.002,spec.dark.lightened(.1),1.,4)
			_eyes(s,w*.90,.000,.095,.012,Color("#5a3a1c"))
			for e:float in [-1.,1.]:
				s.lentil(Vector3(e*(w+.025),.010,-.025),Vector3(.018,.070,.052),spec.coat.darkened(.2))
				# Tusks: out, down, then round and up in front.
				var last:=Vector3(e*.055,-.075,.12)
				var path:=[Vector3(e*.105,-.190,.20),Vector3(e*.150,-.275,.32),Vector3(e*.165,-.290,.45),Vector3(e*.140,-.230,.55),Vector3(e*.095,-.135,.60)]
				for k in path.size():
					s.limb(last,path[k],lerpf(.027,.004,k/5.),lerpf(.027,.004,(k+1)/5.),Color("#efe2c2").darkened(.05*(k%2)),1.,8)
					last=path[k]
			horn=[Vector3(0,-.20,.20),Vector3(0,-.22,.56)]
			j.loft([Vector4(-.02,0,.055,.030),Vector4(.05,-.012,.045,.030),Vector4(.10,-.010,.024,.016)],spec.pale,spec.pale,8)
			jawbone.position=Vector3(0,-.115,.03)
			var host:Node3D=skull
			var at:=Vector3(0,-.065,l-.02)
			for i in 6:
				var link:=_joint(host,at)
				nose.append(link)
				var r0:=lerpf(.052,.018,i/6.)
				var r1:=lerpf(.052,.018,(i+1)/6.)
				var n:=Model.BodySurface.new()
				n.loft([Vector4(-.012,0,r0*.95,r0*.95),Vector4(.0,0,r0,r0),Vector4(.045,0,(r0+r1)*.5,(r0+r1)*.5),Vector4(.092,0,r1,r1)],spec.coat.lightened(.04*(i%2)),spec.pale,9)
				_mesh(link,n)
				host=link
				at=Vector3(0,0,.085)
	_mesh(skull,s)
	_mesh(jawbone,j)

func _build_tail() -> void:
	var t:Array=spec.tail
	var host:Node3D=trunk
	var at:Vector3=t[0]
	for i in t[1]:
		var link:=_joint(host,at)
		tail.append(link)
		var bushy:=1.55*sin(PI*(i+.8)/(t[1]+.6)) if kind=="wolf" else 1.
		var r0:float=lerpf(t[3],t[4],float(i)/t[1])*maxf(.8,bushy)
		var r1:float=lerpf(t[3],t[4],float(i+1)/t[1])*maxf(.8,bushy)
		var s:=Model.BodySurface.new()
		s.loft([Vector4(-t[2]-.01,0,r1*.8,r1*.8),Vector4(-t[2]*.5,0,(r0+r1)*.5,(r0+r1)*.5),Vector4(.01,0,r0,r0)],spec.coat if i<t[1]-1 else spec.dark,spec.pale if kind=="wolf" else spec.coat,8)
		if i==t[1]-1 and kind in ["mammoth","elasmotherium","rhino"]:
			for k in 5: s.limb(Vector3(0,0,-t[2]),Vector3(.02*cos(k*1.3),.02*sin(k*1.3),-t[2]-.09),.012,.001,spec.dark,1.,4)
		_mesh(link,s)
		host=link
		at=Vector3(0,0,-t[2])

func _build_legs() -> void:
	var r:Array=spec.leg
	for i in 4:
		var fore:=i>1
		var root:Vector3=spec.shoulder if fore else spec.hip
		root.x*=LEGS[i][1]
		var lift_:float=.045 if fore else spec.hock
		var way:float=root.y-lift_
		var upper:=way*(.52 if fore else .54)
		var lower:=way*(.56 if fore else .56)
		var set_:={"root":root,"upper":upper,"lower":lower}
		var thick:float=1.08 if fore and kind=="smilodon" else 1.
		for part in [["thigh",r[0]*thick,r[1]*thick,spec.coat],["shin",r[1]*thick,r[2]*thick,spec.coat.darkened(.08)]]:
			var node:=_joint(trunk,Vector3.ZERO)
			var m:=Model.BodySurface.new()
			m.limb(Vector3.UP*.06,Vector3.DOWN*.38,part[1]*.9,part[1],part[3],1.25 if part[0]=="thigh" else 1.05,10)
			m.limb(Vector3.DOWN*.38,Vector3.DOWN*1.02,part[1],part[2],part[3],1.1,10)
			# Round shoulders, haunches and knees instead of cut ends.
			var long:float=upper if part[0]=="thigh" else lower
			m.lentil(Vector3(0,.02,0),Vector3(part[1]*(1.12 if part[0]=="thigh" else .98),part[1]*(1.5 if part[0]=="thigh" else 1.05)/long,part[1]*(1.40 if part[0]=="thigh" else 1.05)),part[3])
			if spec.fur>.05 and part[0]=="thigh":
				for k in 7: m.limb(Vector3(cos(k*.9)*part[2]*.9,-.55,sin(k*.9)*part[2]*.9),Vector3(cos(k*.9)*part[2]*1.45,-1.15,sin(k*.9)*part[2]*1.45),.034,.002,spec.coat.lerp(spec.pale,.4).darkened(.05*(k%2)),.8,4)
			_mesh(node,m)
			set_[part[0]]=node
		var foot:=_joint(trunk,Vector3.ZERO)
		var m:=Model.BodySurface.new()
		if not fore and spec.hock>.10: m.limb(Vector3(0,spec.hock,-spec.hock*.30),Vector3(0,.030,.0),r[2]*.95,r[2]*.85,spec.coat.darkened(.12),1.1,8)
		else: m.limb(Vector3(0,.055,-.006),Vector3(0,.012,.0),r[2],r[3]*.9,spec.coat.darkened(.12),1.1,9)
		if kind in ["wolf","smilodon","bear"]:
			m.lentil(Vector3(0,.018,r[3]*.45),Vector3(r[3],.022,r[3]*1.45),spec.coat.darkened(.05))
			for t in 3: m.limb(Vector3((t-1)*r[3]*.6,.016,r[3]*1.6),Vector3((t-1)*r[3]*.65,.006,r[3]*(2.0 if kind!="bear" else 2.3)),.008,.001,Color("#26201a"),1.,4)
		else:
			m.limb(Vector3(0,.030,.006),Vector3(0,.0,.010),r[3]*.95,r[3],spec.dark,1.1,10)
			for t in 3: m.lentil(Vector3((t-1)*r[3]*.55,.014,r[3]*.95),Vector3(r[3]*.30,.016,r[3]*.22),Color("#b9a98c"))
		_mesh(foot,m)
		set_.foot=foot
		legs.append(set_)

# --- joints for the rules --------------------------------------------------------------

func _leg_index(name:String) -> int:
	for i in LEGS.size():
		if LEGS[i][0]==name: return i
	return 0

func point(name:String) -> Vector3:
	match name:
		"head": return skull.to_global(Vector3(0,spec.head[1]*.6,.03))
		"jaw": return skull.to_global(Vector3(0,-.02,spec.head[0]*.95)) if kind!="mammoth" else skull.to_global(Vector3(0,-.12,.14))
		"horn": return skull.to_global(horn[1])
		"neck": return neck[1].global_position
		"chest": return trunk.to_global(Vector3(0,.04,.24))
		"hips": return trunk.to_global(Vector3(0,.0,-.28))
		"tail": return tail[-1].global_position
		"tail_grip": return tail[-1].to_global(Vector3(0,0,-spec.tail[2]*.4))
		"foot_l","foot_r","fore_l","fore_r": return legs[_leg_index(name)].foot.global_position
		"knee_l": return legs[1].shin.global_position
		"knee_r": return legs[0].shin.global_position
		"hand_l": return legs[3].shin.global_position
		"hand_r": return legs[2].shin.global_position
		"elbow_l": return legs[3].thigh.global_position
		"elbow_r": return legs[2].thigh.global_position
	return trunk.global_position

func routes() -> Array:
	return [-1.,1.,-2.,2.,TAIL_WAY]

func _girth(k:int) -> float:
	return (spec.trunk[k].z+spec.trunk[k].w)*.5

func shapes() -> Array:
	var r:Array=spec.leg
	var out:=[["belly",trunk.to_global(Vector3(0,0,-.28)),trunk.to_global(Vector3(0,.01,.04)),_girth(2)*who_h],
		["chest",trunk.to_global(Vector3(0,.01,.04)),trunk.to_global(Vector3(0,.05,.30)),_girth(4)*who_h],
		["chest",neck[0].global_position,skull.global_position,spec.neck[2][1]*who_h],
		["head",skull.global_position,skull.to_global(Vector3(0,-.01,spec.head[0]*.8)),spec.head[1]*.9*who_h]]
	for i in tail.size()-1: out.append(["tail",tail[i].global_position,tail[i+1].global_position,spec.tail[3]*who_h])
	for i in 4:
		var side:="leg_l" if LEGS[i][1]>0. else "leg_r"
		out.append([side,legs[i].thigh.global_position,legs[i].shin.global_position,r[1]*1.2*who_h])
		out.append([side,legs[i].shin.global_position,legs[i].foot.global_position,r[2]*1.1*who_h])
	return out

func limb(name:String) -> Array:
	match name:
		"tail": return [tail[0].global_position,tail[-1].to_global(Vector3(0,0,-spec.tail[2])),spec.tail[3]*who_h]
		"ram": return [point("chest"),skull.to_global(Vector3(0,0,spec.head[0]*.95)) if kind!="mammoth" else skull.to_global(horn[1]),spec.head[1]*1.25*who_h]
		"horn": return [skull.to_global(horn[0]),skull.to_global(horn[1]),.075*who_h]
		"paw":
			if kind=="mammoth": return [nose[1].global_position,nose[-1].to_global(Vector3(0,0,.09)),.055*who_h]
			var i:=2 if paw>0. else 3
			return [legs[i].shin.global_position,legs[i].foot.global_position,.085*who_h]
	return [skull.global_position,point("jaw"),spec.head[1]*who_h]

func stops(leg:float) -> Array:
	if leg==TAIL_WAY:
		var t:Array=tail
		var r:float=spec.tail[3]
		return [[0.,t[-1].global_position,r],[.20,t[t.size()/2].global_position,r],[.42,t[0].global_position,r*1.6]]+_ridge(0.)
	var front:=absf(leg)>1.5
	var i:=(2 if front else 0)+(1 if leg<0. else 0)
	var l:Dictionary=legs[i]
	var r:Array=spec.leg
	return [[0.,l.foot.global_position,r[3]],[.20,l.shin.global_position,r[1]*1.1],[.40,l.thigh.global_position,r[0]*1.1],
		[.47,trunk.to_global(Vector3(0,.02,.20 if front else -.26)),_girth(4 if front else 1)]]+_ridge(0.)

func _ridge(_g:float) -> Array:
	return [[.50,trunk.to_global(Vector3(0,.0,-.24)),spec.trunk[2].w],[.70,trunk.to_global(Vector3(0,.04,.20)),spec.trunk[4].w],
		[.82,neck[0].global_position,spec.neck[2][0]],[.92,neck[1].global_position,spec.neck[2][1]],[1.,skull.to_global(Vector3(0,0,.02)),spec.head[1]*1.05]]

func climb_point(leg:float,s:float,phi:float) -> Dictionary:
	var here:=_route(leg,s)
	var up:Vector3=(_route(leg,minf(1.,s+.04))[0]-_route(leg,maxf(0.,s-.04))[0]).normalized()
	var b:Basis=trunk.global_transform.basis.orthonormalized()
	var ridge:=(-b.z).lerp(b.y,smoothstep(.36,.47,s)).normalized() if leg!=TAIL_WAY else b.y
	var normal:=ridge*cos(phi)-b.x*sin(phi)
	normal=(normal-up*normal.dot(up)).normalized()
	return {"pos":here[0]+normal*here[1]*who_h,"normal":normal,"up":up}

# Where hands hold the head in a contest: horn (or tusk) and jaw.
func grip(right:bool) -> Vector3:
	if right: return skull.to_global(horn[0].lerp(horn[1],.22))
	return skull.to_global(Vector3(-.02,-.05,spec.head[0]*.80))

# --- pose --------------------------------------------------------------------------------

var paw := 1.                   # which forepaw swings

func _place(f) -> void:
	hug=move_toward(hug,1. if f.state=="climb" else 0.,.12)
	if f.state=="climb" and f.climb_on!=null:
		# Spread along the body it hangs on, claws in, head up.
		var spot:Dictionary=f.climb_spot()
		var out:Vector3=spot.normal
		var up:Vector3=(Vector3.UP-out*out.y).normalized()
		global_transform=Transform3D(Basis(out.cross(up).normalized(),out,up).scaled(Vector3.ONE*f.h),f.position-up*.18*f.h-out*(.10*f.h)+out*.02*f.h*sin(clock*9.))
		return
	super._place(f)

func _pose(f,own:float,pace:float) -> void:
	var beside:=Vector2(f.facing.y,-f.facing.x)
	var tip_side:=lean.dot(beside)*(1.-down)
	var tip_ahead:=lean.dot(f.facing)*(1.-down)
	rush=lerpf(rush,smoothstep(1.,1.9,pace),1.-exp(-6.*own))
	var run:=clampf(pace/2.,0.,1.)*walk
	var crouch:=0.
	var pitch:=0.                    # nose down
	var lunge:=0.
	var jaw:=.05+.02*sin(clock*2.1)
	var twist:=0.
	var neck_low:=0.
	var neck_side:=0.
	var lift_paw:=0.
	var reach_paw:=0.
	var curl:=0.
	var rear:=0.
	var scrape:=0.
	var low:=0.
	match f.state:
		"windup":
			var k:=smoothstep(0.,.25,f.t)
			match f.planned:
				"charge":
					low=k
					scrape=k
					pitch=.06*k
				"pounce":
					crouch=k
					neck_low=.25*k
				_:
					crouch=.3*k
			jaw+=.10*k
		"charge": low=1.
		"lock":
			low=.8
			crouch=.35
			neck_side=.16*sin(clock*6.)
			lunge=.04*sin(clock*9.)
		"dive":
			pitch=-.12
			jaw+=.6
			reach_paw=.9
		"climb":
			jaw+=.35*float(f.move_name!="")
			neck_low=.3+(.35 if f.move_name!="" and f.t<.15 else 0.)
		"cast": jaw+=.6*(1.-smoothstep(.2,.5,f.t))
		"held","thrown": jaw+=.3+.1*sin(clock*17.)
		"teeter": jaw+=.25
		"hurt": neck_low=-.25*(1.-smoothstep(0.,.35,f.t))
		"slam": rear=smoothstep(0.,.30,f.t)*(1.-smoothstep(.36,.44,f.t))
		"stomp": rear=.5*smoothstep(0.,.26,f.t)*(1.-smoothstep(.36,.46,f.t))
		"shake": jaw+=.2
	if f.state=="punch":
		var d:Dictionary=f.data()
		var wind:=smoothstep(0.,d.hit*.7,f.t)*(1.-smoothstep(d.hit*.75,d.hit,f.t))
		var go:=smoothstep(d.hit*.7,d.hit,f.t)*(1.-smoothstep(d.until,d.end,f.t))
		match f.move_name:
			"swipe":
				lift_paw=maxf(wind,go*.6)
				if kind=="mammoth": curl=wind-go*1.4
				else:
					reach_paw=go
					twist=(-.30*wind+.42*go)*paw
					rear=.30*wind+.15*go
			"toss":
				# Head down under it, then up with the whole neck.
				low=wind*1.1
				neck_low=-go*.95
				lunge=go*.14
				rear=go*.18
			"tail": twist=(-.4*wind+.9*go)*f.tail_side
			_:
				lunge=go*.20-wind*.08
				jaw+=.75*smoothstep(0.,d.hit*.6,f.t)*(1.-smoothstep(d.hit*.9,d.hit+.05,f.t))
				neck_low=go*.25*f.bite_low-wind*.15
	bow=lerpf(bow,low,1.-exp(-11.*maxf(own,.0001)))
	if down>.5 and f.state=="ko": jaw=.3
	var breath:=sin(clock*1.7)*.006
	var shake_:=sin(clock*21.)*shiver
	var bound:=sin(phase)*rush*walk
	var mid:float=spec.mid
	var side_r:float=spec.trunk[3].z
	trunk.position=Vector3(tip_side*.06-side*down*.02,lerpf(mid-crouch*.15-bow*.03+breath+.012*cos(phase*2.)*walk*(1.-rush)+.045*maxf(-.4,cos(phase))*rush*walk+rear*.10-struggle*.02,side_r*.98,down),lunge-rear*.05)
	trunk.rotation=Vector3(tip_ahead*.5+pitch-rear*.55+.13*bound+bow*.05+flinch.y*.30,shake_*.10+twist*(1.-down)+flinch.x*.20,-tip_side*.55+side*down*1.40+.03*sin(phase)*walk*(1.-rush)+shake_*.16-yaw_rate*.07*run-flinch.x*.40)
	trunk.position+=Vector3(flinch.x*.06,-absf(flinch.y)*.04,flinch.y*.08)
	# The head follows whatever it is after.
	var goal:=Vector2.ZERO
	if f.hunting and f.intent.aim!=Vector3.ZERO and down<.1 and f.state!="climb":
		var to:Vector3=global_transform.affine_inverse()*f.intent.aim
		goal=Vector2(clampf(atan2(to.x,to.z),-.9,.9),clampf(.6-to.y,-.5,.8))
	gaze=gaze.lerp(goal,1.-exp(-4.*maxf(own,.0001)))
	var graze:=(.5+.5*sin(clock*.23+phase*.0+float(get_instance_id()%7)))*(0. if f.hunting else 1.)*(1.-walk)
	var up:float=spec.neck[3]
	var n:=neck.size()
	for i in n:
		var first:=float(i==0)
		neck[i].rotation=Vector3((-up if i==0 else 0.)+(bow*[.45,.25][i] if kind!="mammoth" else bow*.22)+neck_low*.45+gaze.y*.22+graze*(.42 if kind!="mammoth" else .06)-tip_ahead*.25-.10*bound+neck_flinch.y*.25-absf(neck_flinch.x)*.05+.02*sin(clock*1.1-i),
			gaze.x*.34+neck_side+tip_side*.25+shake_*.25-yaw_rate*.05-twist*.4+neck_flinch.x*.55*first,-neck_flinch.x*.2)
	skull.rotation=Vector3(spec.head[2]+up*.85-bow*.10-neck_low*.25-gaze.y*.15+rear*.35+.03*cos(phase*2.)*walk-neck_flinch.y*.2,gaze.x*.20+neck_side*.8-shake_*.3+neck_flinch.x*.3,-side*down*.25)
	jawbone.rotation.x=jaw
	if f.state=="punch" and not f.move_name in ["tail","swipe","toss"] and lunge>0.: _aim_jaws(f,clampf(lunge/.20,0.,1.))
	for i in tail.size():
		var k:float=1./(1.+.3*i)
		var droop:float=spec.tail[5] if i==0 else .05
		var fly:=run*.8 if kind in ["wolf","smilodon"] else run*.6
		tail[i].rotation=Vector3(-droop*(1.-fly)*(1.-down*.7)-rear*.1,.09*sin(clock*1.9-i*.7)+.08*sin(phase-i*.5)*walk-tail_flinch*.3-tail_aim*(.5 if i==0 else .22)+tip_side*.3*k+shake_*.4+twist*.4,0)
	_swing_nose(f,curl)
	for i in 4: _step_leg(i,f,pace,rear,scrape,lift_paw,reach_paw)
	if f.state=="held": tail_off=(point("tail_grip")-global_position).rotated(Vector3.UP,-atan2(f.facing.x,f.facing.y))/f.h

func _aim_jaws(f,out:float) -> void:
	for pass_ in 2:
		var goal:=to_local(f.bite_at)
		var tip:=to_local(point("jaw"))
		var base:Vector3=to_local(neck[0].global_position)
		trunk.position.z+=clampf(goal.z-tip.z+.03,-.12,.16)*out*.6
		neck[0].rotation.y+=clampf(atan2(goal.x-base.x,maxf(.15,goal.z-base.z))-atan2(tip.x-base.x,maxf(.15,tip.z-base.z)),-.6,.6)*out*.6
		neck[0].rotation.x+=clampf((tip.y-goal.y)/(tip.distance_to(base)+.1),-.6,.7)*out*.6

# A mammoth's trunk: hangs, swings across in a swipe, curls up to trumpet.
func _swing_nose(f,curl:float) -> void:
	if nose.is_empty(): return
	var call_:=1. if f.state in ["windup","slam"] else 0.
	for i in nose.size():
		var hang:float=1.22 if i==0 else -.05-.06*i
		var out:float=absf(curl)
		nose[i].rotation=Vector3(lerpf(hang+.05*sin(clock*1.2-i*.6),(.45 if i==0 else -.08),out)-call_*(1.15 if i==0 else .30)*(1.-bow*.3),
			(curl*(.95 if i==0 else .17))*-paw+.06*sin(clock*.9-i*.7),0)

func _step_leg(i:int,f,pace:float,rear:float,scrape:float,lift_paw:float,reach_paw:float) -> void:
	var l:Dictionary=legs[i]
	var x:float=LEGS[i][1]
	var fore:=i>1
	var root:Vector3=l.root
	var duty:=lerpf(.66,.42,rush)
	var offset:float=lerpf(LEGS[i][2],GALLOP[i],rush)
	var stride:=fposmod(phase/TAU+offset,1.)
	var swing:=clampf((stride-duty)/(1.-duty),0.,1.)
	var travel:=walk*STRIDE*lerpf(.26,.46,rush)*minf(1.,root.y/.5)
	var along:=lerpf(1.,-1.,stride/duty) if stride<duty else lerpf(-1.,1.,smoothstep(0.,1.,swing))
	var local:=Vector3(root.x,.0+(.09+.05*rush)*sin(swing*PI)*walk,root.z+.01+along*travel)
	var tip:=Vector2(lean.dot(Vector2(f.facing.y,-f.facing.x)),lean.dot(f.facing))
	if struggle>.05: local+=Vector3(tip.x,0,tip.y)*.20*struggle+Vector3.UP*.06*struggle*maxf(0.,sin(clock*8.+i*1.7))
	if fore: local+=Vector3(0,.42*rear,.06*rear)
	if scrape>0. and i==2:
		# Hoof dragging back through the snow, again and again.
		var k:=fposmod(f.t*3.2,1.)
		local+=Vector3(0,.10*sin(PI*clampf(k*2.2,0.,1.)),lerpf(.12,-.16,smoothstep(.35,1.,k)))*scrape
	if f.state=="dive" or f.lift>.02*f.h: local+=Vector3(0,.22,.34 if fore else -.22)
	if f.state in ["held","thrown"]: local+=Vector3(0,.18+.10*sin(clock*13.+i*1.7),.12*cos(clock*13.+i*1.7))
	if hug>.05: local=local.lerp(Vector3(x*.16,.06,.58 if fore else -.18+.05*sin(clock*7.+i)),hug)
	if fore and i==(2 if paw>0. else 3) and f.state=="punch" and f.move_name=="swipe" and kind!="mammoth":
		var goal_:=to_local(f.bite_at)
		local=local.lerp(Vector3(x*.28,.62,root.z+.10),lift_paw).lerp(Vector3(goal_.x-x*.10,maxf(.2,goal_.y),goal_.z),reach_paw)
	var goal:Vector3=global_transform*local
	if f.state=="stomp" and f.pinning==null and i==(2 if f.stomp_at.distance_to(point("fore_r"))<f.stomp_at.distance_to(point("fore_l")) else 3):
		var up_:=smoothstep(0.,.26,f.t)*(1.-smoothstep(.36,.46,f.t))
		var k:=smoothstep(.0,.30,f.t)*(1.-smoothstep(.62,.86,f.t))
		goal=goal.lerp(f.stomp_at,k)+Vector3.UP*.22*up_*f.h
	var stand:bool=walk>.12 and swing<=0. and f.on_feet() and f.lift<=0. and struggle<.3 and not (f.state in ["stomp","slam","dive"]) and scrape<=0.
	if stand:
		if not foot_down.get(i,false) or foot_at[i].distance_to(goal)>.5*f.h: foot_at[i]=goal
		goal=Vector3(foot_at[i].x,goal.y,foot_at[i].z)
	elif walk>.12 and swing>0. and foot_at.has(i) and foot_at[i].distance_to(goal)<.5*f.h:
		var k:=smoothstep(0.,1.,swing)
		goal=Vector3(lerpf(foot_at[i].x,goal.x,k),goal.y,lerpf(foot_at[i].z,goal.z,k))
	foot_down[i]=stand
	var a:=Vector3(root.x,root.y-spec.mid,root.z)
	var foot:=trunk.to_local(goal)
	var kick:=float(f.state!="ko")
	foot=foot.lerp(Vector3(root.x*.9+side*.03,-spec.mid*.80+.05*sin(clock*9.+i)*kick,root.z+(.10 if fore else -.04)+.06*x+.06*cos(clock*9.+i*2.)*kick),down)
	var heel:float=.045 if fore else spec.hock
	var turn:Quaternion=trunk.quaternion.inverse().slerp(Quaternion.IDENTITY,down)
	if not fore: turn=turn*Quaternion(Vector3.RIGHT,.55*sin(swing*PI)*walk)
	else: turn=turn*Quaternion(Vector3.RIGHT,.75*sin(swing*PI)*walk)
	var ankle:=foot+turn*Vector3(0,heel,-heel*(.30 if not fore and spec.hock>.10 else .1))
	var reach:=ankle-a
	var up_len:float=l.upper
	var low_len:float=l.lower
	var length:=clampf(reach.length(),absf(up_len-low_len)+.01,(up_len+low_len)*.999)
	var axis:=reach.normalized()
	var k2:=clampf((up_len*up_len-low_len*low_len+length*length)/(2.*length),-up_len,up_len)
	var fold:=Vector3.FORWARD if fore else Vector3.BACK
	var bend:=(fold-axis*axis.dot(fold)).normalized()
	var knee:=a+axis*k2+bend*sqrt(maxf(0.,up_len*up_len-k2*k2))
	v_link(l.thigh,a,knee)
	v_link(l.shin,knee,a+axis*length)
	l.foot.position=a+axis*length-(ankle-foot)
	l.foot.quaternion=turn

func v_link(node:Node3D,a:Vector3,b:Vector3) -> void:
	var segment:=a-b
	var y:=segment.normalized()
	var x:=(Vector3.RIGHT-y*y.x).normalized()
	node.transform=Transform3D(Basis(x,segment,x.cross(y)),a)
