extends "res://scripts/medieval/rider_rig.gd"
# A war chariot: two horses under feather plumes, the light car behind them, one man
# at the reins and one with a bow. `offset` lets the same rig draw the second horse.

const LINEN := Color("#efe7d2")
const GILT := Color("#e2ae3a")
const LAPIS := Color("#245c93")
const RED := Color("#b0382a")
const FLESH := Color("#8f5534")

var offset := .0                # sideways, in body heights
var twin = null
var cart:Node3D
var wheels := []
var archer := Node3D.new()
var rolled := 0.

func setup(name:String) -> void:
	super.setup(name)
	if name=="horse": return
	offset=-.155
	twin=get_script().new()
	twin.offset=.155
	add_child(twin)
	twin.top_level=true
	twin.setup("horse")
	_build_cart()

func _build_rider() -> void:
	trunk.add_child(rider)          # no knight here: both stay empty
	rider.add_child(lance)

func _build_trunk() -> void:
	_plain_trunk()
	var s:=Model.BodySurface.new()
	# A blanket, a girth strap and the harness pad.
	s.loft([Vector4(-.16,.030,.138,.150),Vector4(-.06,.012,.144,.166),Vector4(.05,.010,.146,.168),Vector4(.10,.014,.143,.172)],RED,RED,14)
	for z in [-.16,.10]: s.loft([Vector4(z-.012,.018,.146,.170),Vector4(z+.012,.018,.146,.172)],GILT,GILT,14)
	_mesh(trunk,s)

func _plain_trunk() -> void:
	var s:=Model.BodySurface.new()
	s.loft(_dense(spec.trunk),spec.coat,spec.pale,14)
	_mesh(trunk,s)

func _build_head() -> void:
	super._build_head()
	var s:=Model.BodySurface.new()
	for i in 7: s.limb(Vector3(0,.075,.02-.006*i),Vector3(.035*sin(i*2.),.25+.03*(i%3),-.03-.022*i),.012,.022,[LINEN,RED,LAPIS][i%3],.5,5)
	s.limb(Vector3(0,.055,.02),Vector3(0,.10,.015),.022,.016,GILT,1.,8)
	_mesh(skull,s)

func _build_cart() -> void:
	cart=Node3D.new()
	add_child(cart)
	var s:=Model.BodySurface.new()
	var wood:=Color("#7d5a36")
	# Pole and yoke between the horses.
	s.limb(Vector3(0,.30,-.62),Vector3(0,.50,-.05),.018,.016,wood,1.,7)
	s.limb(Vector3(0,.50,-.05),Vector3(0,.70,.16),.016,.013,wood,1.,7)
	s.limb(Vector3(-.21,.72,.16),Vector3(.21,.72,.16),.014,.014,GILT,1.,7)
	# Floor, rails and gilded sides, open at the back.
	s.limb(Vector3(-.36,.24,-.86),Vector3(.36,.24,-.86),.018,.018,wood,1.,7)
	for k in 6: s.limb(Vector3(-.21,.285,-1.02+.075*k),Vector3(.21,.285,-1.02+.075*k),.022,.022,wood.darkened(.08*(k%2)),.7,5)
	for i in 14:
		var a:=PI*i/13.
		var b:=PI*(i+1)/13.
		if i<13:
			var p:=Vector3(cos(a)*.225,0,-.86+sin(a)*.24)
			var q:=Vector3(cos(b)*.225,0,-.86+sin(b)*.24)
			s.limb(p+Vector3.UP*.62,q+Vector3.UP*.62,.015,.015,GILT,1.,6)
			var tone:Color=[RED,LAPIS,LINEN][i%3]
			var out:=(p+q)*.5-Vector3(0,0,-.86)
			s.triangle(p+Vector3.UP*.29,q+Vector3.UP*.29,q+Vector3.UP*.58,tone,out)
			s.triangle(p+Vector3.UP*.29,q+Vector3.UP*.58,p+Vector3.UP*.58,tone,out)
			s.triangle(p*.995+Vector3.UP*.29,q*.995+Vector3.UP*.29,q*.995+Vector3.UP*.58,wood,-out)
			s.triangle(p*.995+Vector3.UP*.29,q*.995+Vector3.UP*.58,p*.995+Vector3.UP*.58,wood,-out)
	# A quiver on the side.
	s.limb(Vector3(.25,.30,-.72),Vector3(.27,.68,-.86),.035,.045,LAPIS,1.,8)
	for i in 4: s.limb(Vector3(.27+.012*(i%2),.68,-.86+.012*i),Vector3(.275+.014*(i%2),.78,-.90+.014*i),.005,.004,LINEN,1.,4)
	_mesh(cart,s)
	for x:float in [-1.,1.]:
		var w:=_joint(cart,Vector3(x*.33,.24,-.86))
		var m:=Model.BodySurface.new()
		for i in 16:
			var a:=TAU*i/16.
			var b:=TAU*(i+1)/16.
			m.limb(Vector3(0,cos(a)*.215,sin(a)*.215),Vector3(0,cos(b)*.215,sin(b)*.215),.020,.020,wood if i%4 else GILT,1.,5)
		for i in 6: m.limb(Vector3.ZERO,Vector3(0,cos(TAU*i/6.)*.21,sin(TAU*i/6.)*.21),.013,.010,GILT,1.,5)
		m.limb(Vector3(-.03,0,0),Vector3(.03,0,0),.036,.036,GILT,1.,8)
		_mesh(w,m)
		wheels.append(w)
	_man(cart,Vector3(-.09,.30,-.80),false)
	cart.add_child(archer)
	archer.position=Vector3(.09,.30,-.94)
	_man(archer,Vector3.ZERO,true)

# About .75 of the chariot's height; arms are part of the figure.
func _man(host:Node3D,at:Vector3,shooter:bool) -> void:
	var s:=Model.BodySurface.new()
	for x:float in [-1.,1.]: s.limb(at+Vector3(x*.035,.02,0),at+Vector3(x*.030,.34,0),.026,.038,FLESH,1.,8)
	s.limb(at+Vector3(0,.38,0),at+Vector3(0,.22,0),.062,.085,LINEN,.85,12)
	s.limb(at+Vector3(0,.60,0),at+Vector3(0,.38,0),.078,.058,FLESH,.78,12)
	s.limb(at+Vector3(0,.625,0),at+Vector3(0,.565,0),.040,.084,GILT if shooter else LAPIS,.86,12)
	s.lentil(at+Vector3(0,.69,.008),Vector3(.040,.052,.045),FLESH.lightened(.05))
	s.lentil(at+Vector3(0,.712,-.008),Vector3(.051,.046,.052),LAPIS if shooter else LINEN)
	for x:float in [-1.,1.]:
		s.limb(at+Vector3(x*.045,.70,-.004),at+Vector3(x*.052,.61,.0),.020,.022,LAPIS if shooter else LINEN,1.2,6)
		s.lentil(at+Vector3(x*.017,.70,.047),Vector3(.009,.006,.005),Color("#17120e"))
	if shooter:
		s.limb(at+Vector3(-.08,.575,.0),at+Vector3(-.03,.575,.13),.024,.020,FLESH,1.,7)
		s.limb(at+Vector3(-.03,.575,.13),at+Vector3(.0,.58,.26),.020,.016,FLESH,1.,7)
		s.limb(at+Vector3(.08,.575,.0),at+Vector3(.10,.56,-.09),.024,.020,FLESH,1.,7)
		s.limb(at+Vector3(.10,.56,-.09),at+Vector3(.02,.58,.05),.020,.016,FLESH,1.,7)
		for e:float in [-1.,1.]:
			s.limb(at+Vector3(.0,.58,.27),at+Vector3(0,.58+e*.13,.245),.010,.008,Color("#6b4526"),1.,6)
			s.limb(at+Vector3(0,.58+e*.13,.245),at+Vector3(0,.58+e*.23,.17),.008,.004,Color("#6b4526"),1.,6)
			s.limb(at+Vector3(0,.58+e*.23,.17),at+Vector3(.01,.58,.06),.002,.002,LINEN,1.,4)
		s.limb(at+Vector3(.01,.58,.05),at+Vector3(0,.58,.36),.004,.003,LINEN,1.,4)
	else:
		for x:float in [-1.,1.]:
			s.limb(at+Vector3(x*.08,.57,.0),at+Vector3(x*.09,.44,.07),.024,.020,FLESH,1.,7)
			s.limb(at+Vector3(x*.09,.44,.07),at+Vector3(x*.05,.46,.20),.020,.016,FLESH,1.,7)
			s.limb(at+Vector3(x*.05,.46,.20),Vector3(x*.15,.78,.20),.004,.004,Color("#4a2c1a"),1.,4)
	_mesh(host,s)

func set_outline(band:int) -> void:
	super.set_outline(band)
	if twin!=null: twin.set_outline(band)

func limb(name:String) -> Array:
	if name=="ram": return [point("chest"),skull.to_global(Vector3(0,0,spec.head[0]*.95)),.20*who_h]
	return super.limb(name)

func shapes() -> Array:
	var out:=super.shapes()
	if cart!=null: out.append(["belly",cart.to_global(Vector3(0,.35,-1.0)),cart.to_global(Vector3(0,.8,-.75)),.24*who_h])
	return out

func _place(f) -> void:
	super._place(f)
	global_position+=global_transform.basis.x*offset

func sync(f,dt:float) -> void:
	super.sync(f,dt)
	if twin!=null:
		twin.far=far
		twin.sync(f,dt)

func _pose(f,own:float,pace:float) -> void:
	couched=0.
	_beast_pose(f,own,pace)
	if cart==null: return
	rolled+=pace*own/.215
	for w in wheels: w.rotation.x=rolled
	cart.position=Vector3(.155,.012*absf(sin(clock*17.))*walk+.10*down,0)
	cart.rotation=Vector3(0,-.10*yaw_rate*(1.-down),side*1.25*down)
	var goal:Vector3=to_local(f.intent.aim) if f.intent.aim!=Vector3.ZERO else Vector3.BACK
	archer.rotation.y=lerp_angle(archer.rotation.y,atan2(goal.x-.24,goal.z+.94) if f.hunting and down<.1 else 0.,1.-exp(-6.*maxf(own,.0001)))

# The four-legged pose without the knight on top.
func _beast_pose(f,own:float,pace:float) -> void:
	lance.rotation=Vector3.ZERO
	super._pose(f,own,pace)
