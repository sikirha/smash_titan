extends RefCounted
# Everything built in the Medieval town, in metres, feet at y = 0, front toward +z.
# Colours carry the surface in their alpha: STONE blocks, PLANK boards, TILE rows
# (see Town.TOWN_CODE); 1 is plain.

const Geo := preload("res://scripts/paleo_mesh.gd")
const STONE := .5
const PLANK := .7
const TILE := .8

const WALL := Color(.66,.62,.54,STONE)
const DARK_WALL := Color(.52,.49,.44,STONE)
const WOOD := Color(.42,.30,.19,PLANK)
const LIGHT_WOOD := Color(.60,.45,.29,PLANK)
const THATCH := Color(.72,.58,.33,TILE)
const SLATE := Color(.36,.41,.47,TILE)
const HOLE := Color(.10,.09,.09)

static func box(g,mid:Vector3,size:Vector3,c:Color,top:=true) -> void:
	var h:=size*.5
	for s in [-1.,1.]:
		g.quad(mid+Vector3(s*h.x,-h.y,-h.z),mid+Vector3(s*h.x,-h.y,h.z),mid+Vector3(s*h.x,h.y,h.z),mid+Vector3(s*h.x,h.y,-h.z),c,Vector3(s,0,0))
		g.quad(mid+Vector3(-h.x,-h.y,s*h.z),mid+Vector3(h.x,-h.y,s*h.z),mid+Vector3(h.x,h.y,s*h.z),mid+Vector3(-h.x,h.y,s*h.z),c,Vector3(0,0,s))
	if top: g.quad(mid+Vector3(-h.x,h.y,-h.z),mid+Vector3(h.x,h.y,-h.z),mid+Vector3(h.x,h.y,h.z),mid+Vector3(-h.x,h.y,h.z),Color(c,1.),Vector3.UP)

# A ridge along z over a w x l plan.
static func gable(g,at:Vector3,w:float,l:float,rise:float,over:float,roof:Color,wall:Color) -> void:
	var x:=w*.5
	var z:=l*.5
	var drop:=rise*over/x
	var ridge:=at+Vector3.UP*rise
	for s in [-1.,1.]:
		g.quad(at+Vector3(s*(x+over),-drop,-z-over),at+Vector3(s*(x+over),-drop,z+over),ridge+Vector3(0,0,z+over),ridge+Vector3(0,0,-z-over),roof,Vector3(s,1,0))
		g.tri(at+Vector3(-x,0,s*z),at+Vector3(x,0,s*z),ridge+Vector3(0,0,s*z),wall,Vector3(0,0,s))

static func merlons(g,a:Vector3,b:Vector3,size:float,c:Color,deep:float) -> void:
	var n:=maxi(2,roundi(a.distance_to(b)/(size*2.)))
	var along:=(b-a).normalized()
	for i in n:
		var p:=a.lerp(b,(i+.5)/n)
		var s:=Vector3(size,size*1.1,deep) if absf(along.x)>.5 else Vector3(deep,size*1.1,size)
		box(g,p+Vector3.UP*size*.55,s,c)

# Hoops of stone with teeth on top.
static func round_tower(g,at:Vector3,r:float,h:float,c:Color,roof:Color,rise:float) -> void:
	g.tube(at,at+Vector3.UP*h*.12,r*1.12,r,c,12)
	g.tube(at+Vector3.UP*h*.12,at+Vector3.UP*h*.86,r,r*.96,c,12)
	g.tube(at+Vector3.UP*h*.86,at+Vector3.UP*h*.90,r*.96,r*1.16,c,12)
	g.tube(at+Vector3.UP*h*.90,at+Vector3.UP*h,r*1.16,r*1.16,c,12)
	for i in 8:
		var a:=TAU*i/8.
		box(g,at+Vector3(cos(a)*r*1.05,h+r*.10,sin(a)*r*1.05),Vector3(r*.34,r*.32,r*.34),c)
	for i in 6:
		var a:=TAU*i/6.+.5
		for k in 2: box(g,at+Vector3(cos(a)*r*.99,h*(.38+.26*k),sin(a)*r*.99),Vector3(.45,1.5,.45),HOLE)
	if rise>0.:
		g.tube(at+Vector3.UP*h,at+Vector3.UP*(h+rise),r*1.0,.02,roof,12)
		g.tube(at+Vector3.UP*(h+rise),at+Vector3.UP*(h+rise+2.4),.08,.05,Color(.3,.2,.12),5)
		g.tri(at+Vector3.UP*(h+rise+2.4),at+Vector3.UP*(h+rise+1.2),at+Vector3(2.2,h+rise+1.8,.3),Color(.74,.16,.14),Vector3.BACK)

static func house_far(g,w:float,l:float,top:float,rise:float,plaster:Color,tiles:Color,floors:int) -> void:
	box(g,Vector3(0,top*.5,0),Vector3(w,top,l),plaster,false)
	gable(g,Vector3.UP*top,w,l,rise,1.0,Color(tiles,TILE),plaster)
	var beam:=Color(.31,.21,.13)
	for f in floors:
		var y:=f*3.12
		for s in [-1.,1.]:
			for k in 3: box(g,Vector3(s*w*.5,y+1.7,(k-1)*l*.32),Vector3(.12,1.15,1.05),HOLE)
			box(g,Vector3(0,y+1.7,s*l*.5),Vector3(1.05,1.15,.12),HOLE)
			box(g,Vector3(0,y+3.05,s*l*.5),Vector3(w+.1,.24,.16),beam)
			box(g,Vector3(s*w*.5,y+3.05,0),Vector3(.16,.24,l+.1),beam)
	for sx in [-1.,1.]:
		for sz in [-1.,1.]: box(g,Vector3(sx*w*.5,top*.5,sz*l*.5),Vector3(.26,top,.26),beam)
	box(g,Vector3(1.4,top+rise*.62,-l*.2),Vector3(.95,rise*.95,.98),DARK_WALL)

static func stall(g,cloth:Color) -> void:
	for x in [-1.35,1.35]:
		g.tube(Vector3(x,0,.75),Vector3(x,2.15,.75),.05,.05,WOOD,6)
		g.tube(Vector3(x,0,-.75),Vector3(x,2.6,-.75),.05,.05,WOOD,6)
	box(g,Vector3(0,.45,.45),Vector3(2.7,.9,.8),LIGHT_WOOD)
	box(g,Vector3(0,.40,-.65),Vector3(1.9,.8,.5),WOOD)
	for i in 8:
		var x:=-1.6+i*.4
		var c:=cloth if i%2 else Color(.94,.90,.80)
		g.quad(Vector3(x,2.05,1.15),Vector3(x+.4,2.05,1.15),Vector3(x+.4,2.72,-.95),Vector3(x,2.72,-.95),c,Vector3(0,1,.3))
		g.tri(Vector3(x,2.05,1.15),Vector3(x+.4,2.05,1.15),Vector3(x+.2,1.80,1.16),c,Vector3.BACK)

static func well(g) -> void:
	g.tube(Vector3.ZERO,Vector3.UP*.95,1.25,1.2,WALL,12)
	g.tube(Vector3.UP*.96,Vector3.UP*.965,1.0,.02,Color(.10,.17,.20),12)
	for s in [-1.,1.]: g.tube(Vector3(s*1.05,.9,0),Vector3(s*1.05,2.6,0),.08,.08,WOOD,6)
	g.tube(Vector3(-1.05,2.1,0),Vector3(1.05,2.1,0),.09,.09,LIGHT_WOOD,7)
	gable(g,Vector3.UP*2.55,1.5,2.6,.75,.25,SLATE,WOOD)

static func hay(g) -> void:
	# A round stack about a pole, combed down in courses.
	var c:=Color(.70,.61,.36)
	for i in 5:
		var y:=.34*i
		var wide:=1.18-.03*i*i
		g.tube(Vector3(0,y,0),Vector3(0,y+.40,0),wide,wide-.16-.03*i,c.darkened(.04*(i%2)).lightened(.03*i),13)
	g.tube(Vector3(0,1.68,0),Vector3(0,2.15,0),.62,.06,c.lightened(.08),11)
	g.tube(Vector3(0,2.0,0),Vector3(0,2.45,0),.05,.04,WOOD,5)

static func barrel(g) -> void:
	g.tube(Vector3.ZERO,Vector3.UP*.45,.29,.36,LIGHT_WOOD,10)
	g.tube(Vector3.UP*.45,Vector3.UP*.95,.36,.29,LIGHT_WOOD,10)
	for y in [.22,.70]: g.tube(Vector3.UP*y,Vector3.UP*(y+.06),.365,.365,Color(.25,.24,.24),10)

static func fruit_tree(g) -> void:
	g.tube(Vector3.ZERO,Vector3(.05,1.7,0),.16,.11,Color(.38,.28,.19),7)
	g.tube(Vector3(.05,1.5,0),Vector3(.7,2.4,.2),.08,.05,Color(.38,.28,.19),5)
	g.tube(Vector3(.05,1.5,0),Vector3(-.6,2.5,-.3),.08,.05,Color(.38,.28,.19),5)
	for i in 6: g.bulb(Vector3(cos(i*1.05)*.95*float(i<5),2.75+.35*(i%2)+.5*float(i==5),sin(i*1.05)*.95*float(i<5)),Vector3(1.0,.85,1.0),Color(.33,.52,.22).lightened(.05*(i%3)),8,4,i)
	for i in 22:
		var a:=i*2.4
		g.bulb(Vector3(cos(a)*(1.3+.4*(i%3)*.5),2.2+.09*(i%14),sin(a)*(1.3+.4*(i%3)*.5)),Vector3.ONE*.12,Color(.83,.16,.12) if i%4 else Color(.93,.67,.18),6,3)

static func oak(g) -> void:
	g.tube(Vector3.ZERO,Vector3(0,3.4,0),.42,.28,Color(.34,.26,.18),8)
	for i in 3: g.tube(Vector3(0,3.,0),Vector3(cos(i*2.1)*1.8,5.2,sin(i*2.1)*1.8),.2,.1,Color(.34,.26,.18),6)
	for i in 8:
		var a:=i*.9
		var out:=2.1*float(i<7)
		g.bulb(Vector3(cos(a)*out,5.6+.7*(i%3)+1.6*float(i==7),sin(a)*out),Vector3(1.9,1.5,1.9),Color(.24,.40,.17).lightened(.05*(i%4)),9,5,i)

static func pine(g) -> void:
	g.tube(Vector3.ZERO,Vector3(0,3.,0),.30,.2,Color(.33,.24,.17),7)
	for i in 5: g.tube(Vector3(0,1.7+i*1.75,0),Vector3(0,4.6+i*1.85,0),2.3-.38*i,.02,Color(.15,.30,.18).lightened(.04*(i%2)),9)

static func barn(g) -> void:
	box(g,Vector3(0,2.2,0),Vector3(9,4.4,13),Color(.55,.28,.19,PLANK),false)
	gable(g,Vector3.UP*4.4,9,13,3.6,.7,THATCH,Color(.55,.28,.19,PLANK))
	box(g,Vector3(0,1.7,6.5),Vector3(3.6,3.4,.2),Color(.33,.18,.12,PLANK))
	for s in [-1.,1.]: g.tube(Vector3(s*1.6,.2,6.65),Vector3(-s*1.6,3.2,6.65),.09,.09,Color(.85,.80,.68),5)

static func windmill(g) -> void:
	g.tube(Vector3.ZERO,Vector3.UP*1.4,4.0,3.7,DARK_WALL,12)
	g.tube(Vector3.UP*1.4,Vector3.UP*12.,3.6,2.5,Color(.90,.86,.76),12)
	g.tube(Vector3.UP*12.,Vector3.UP*15.4,2.9,.1,SLATE,12)
	box(g,Vector3(0,1.4,3.6),Vector3(1.5,2.7,.4),WOOD)
	for i in 5: box(g,Vector3(sin(i*2.)*3.,4.+i*1.5,cos(i*2.)*3.),Vector3(.7,.9,.7),HOLE)

static func sails(g) -> void:
	for i in 4:
		var u:=Vector3.UP.rotated(Vector3.BACK,i*PI*.5+.2)
		var v:=Vector3.RIGHT.rotated(Vector3.BACK,i*PI*.5+.2)
		g.tube(Vector3.ZERO,u*8.6,.16,.10,WOOD,5)
		g.quad(u*1.8+v*.1,u*8.4+v*.1,u*8.4+v*1.7,u*1.8+v*1.7,Color(.93,.89,.78),Vector3.BACK)
		for k in 4: g.tube(u*(2.2+k*1.9),u*(2.2+k*1.9)+v*1.7,.05,.05,WOOD,4)
	g.bulb(Vector3.ZERO,Vector3.ONE*.5,WOOD,8,4)

static func nave(g) -> void:
	box(g,Vector3(0,4.5,0),Vector3(12,9,24),WALL,false)
	gable(g,Vector3.UP*9.,12,24,6.,.6,SLATE,WALL)
	for s in [-1.,1.]:
		for k in 5:
			var z:=(k-2)*4.6
			box(g,Vector3(s*6.05,4.6,z),Vector3(.2,4.4,1.5),Color(.22,.36,.55) if k%2 else Color(.62,.27,.24))
			box(g,Vector3(s*6.5,3.2,z+2.3),Vector3(1.2,6.4,.9),DARK_WALL)
	box(g,Vector3(0,2.2,12.05),Vector3(3.2,4.4,.3),WOOD)
	g.bulb(Vector3(0,9.6,12.1),Vector3(1.7,1.7,.15),Color(.36,.48,.70),12,6)

static func belfry(g) -> void:
	box(g,Vector3(0,9.5,0),Vector3(6.4,19,6.4),WALL)
	for s in [-1.,1.]:
		for d in [Vector3(s*2.3,21.2,2.3),Vector3(s*2.3,21.2,-2.3)]: box(g,d,Vector3(1.4,4.4,1.4),WALL)
	box(g,Vector3(0,23.7,0),Vector3(6.8,.7,6.8),DARK_WALL)
	g.tube(Vector3(0,20.6,0),Vector3(0,22.3,0),1.15,.45,Color(.80,.62,.24),10)
	g.tube(Vector3(0,24.,0),Vector3(0,31.5,0),4.4,.05,SLATE,4)
	g.tube(Vector3(0,31.2,0),Vector3(0,33.4,0),.10,.10,Color(.86,.72,.30),5)
	box(g,Vector3(0,32.7,0),Vector3(1.2,.18,.18),Color(.86,.72,.30))
	for s in [-1.,1.]: box(g,Vector3(0,11.+s*3.,3.25),Vector3(.8,2.,.2),HOLE)

static func rampart(g,l:float) -> void:
	box(g,Vector3(0,4.6,0),Vector3(l,9.2,2.6),WALL)
	box(g,Vector3(0,.7,0),Vector3(l,1.4,3.2),DARK_WALL)
	merlons(g,Vector3(-l*.5,9.2,1.05),Vector3(l*.5,9.2,1.05),.85,WALL,.5)
	merlons(g,Vector3(-l*.5,9.2,-1.05),Vector3(l*.5,9.2,-1.05),.85,WALL,.5)

static func gatehouse(g) -> void:
	for s in [-1.,1.]: round_tower(g,Vector3(s*5.6,0,0),3.4,15.,WALL,Color(.55,.18,.15,TILE),6.)
	box(g,Vector3(0,9.4,0),Vector3(8,6.8,6),WALL)
	merlons(g,Vector3(-4,12.8,2.7),Vector3(4,12.8,2.7),.9,WALL,.6)
	box(g,Vector3(0,3.,-1.),Vector3(5.6,6.,.4),Color(.25,.17,.11,PLANK))
	for i in 5: box(g,Vector3(-2.2+i*1.1,3.,.4),Vector3(.14,6.,.14),Color(.17,.17,.18))
	for i in 4: box(g,Vector3(0,.9+i*1.5,.4),Vector3(5.4,.14,.14),Color(.17,.17,.18))
	for s in [-1.,1.]: g.quad(Vector3(s*2.6-.8,12.2,3.12),Vector3(s*2.6+.8,12.2,3.12),Vector3(s*2.6+.8,7.4,3.12),Vector3(s*2.6-.8,7.4,3.12),Color(.72,.15,.14),Vector3.BACK)

static func keep(g) -> void:
	box(g,Vector3(0,13.,0),Vector3(22,26,22),WALL)
	box(g,Vector3(0,1.2,0),Vector3(24,2.4,24),DARK_WALL)
	box(g,Vector3(0,20.,0),Vector3(23,1.,23),DARK_WALL)
	for s in [-1.,1.]:
		merlons(g,Vector3(-11,26,s*10.6),Vector3(11,26,s*10.6),1.3,WALL,.8)
		merlons(g,Vector3(s*10.6,26,-11),Vector3(s*10.6,26,11),1.3,WALL,.8)
		for t in [-1.,1.]: round_tower(g,Vector3(s*11,0,t*11),3.2,30.,WALL,Color(.55,.18,.15,TILE),7.)
		for k in 9: box(g,Vector3(-7.+7.*(k%3),7.+6.*(k/3),s*11.05),Vector3(1.1,2.4,.2),HOLE)
		for k in 9: box(g,Vector3(s*11.05,7.+6.*(k/3),-7.+7.*(k%3)),Vector3(.2,2.4,1.1),HOLE)
	box(g,Vector3(0,3.,11.1),Vector3(4.,6.,.4),Color(.25,.17,.11,PLANK))
	g.quad(Vector3(-2.4,24.5,11.2),Vector3(2.4,24.5,11.2),Vector3(2.4,12.5,11.2),Vector3(-2.4,12.5,11.2),Color(.72,.15,.14),Vector3.BACK)
	g.quad(Vector3(-.5,23.,11.25),Vector3(.5,23.,11.25),Vector3(.5,14.,11.25),Vector3(-.5,14.,11.25),Color(.90,.75,.32),Vector3.BACK)
	g.quad(Vector3(-1.8,20.8,11.25),Vector3(1.8,20.8,11.25),Vector3(1.8,19.6,11.25),Vector3(-1.8,19.6,11.25),Color(.90,.75,.32),Vector3.BACK)

static func trebuchet(g) -> void:
	for s in [-1.,1.]:
		box(g,Vector3(s*1.4,.25,0),Vector3(.4,.5,7.),WOOD)
		g.tube(Vector3(s*1.4,.4,2.4),Vector3(s*.9,5.6,0),.17,.14,LIGHT_WOOD,6)
		g.tube(Vector3(s*1.4,.4,-2.4),Vector3(s*.9,5.6,0),.17,.14,LIGHT_WOOD,6)
	for z in [-3.,0.,3.]: box(g,Vector3(0,.25,z),Vector3(3.,.35,.4),WOOD)
	g.tube(Vector3(-1.1,5.6,0),Vector3(1.1,5.6,0),.16,.16,Color(.28,.27,.27),7)
	for s in [-1.,1.]:
		for z in [-2.6,2.6]: g.tube(Vector3(s*1.55,.6,z),Vector3(s*1.8,.6,z),.6,.6,WOOD,10)

# The throwing arm, pivot at the origin, long end toward -z.
static func treb_arm(g) -> void:
	g.tube(Vector3(0,0,1.9),Vector3(0,0,-5.4),.24,.12,LIGHT_WOOD,6)
	box(g,Vector3(0,-.9,1.8),Vector3(1.4,1.5,1.3),WOOD)
	g.tube(Vector3(0,0,-5.4),Vector3(0,-.9,-5.0),.03,.03,Color(.7,.62,.46),4)

static func ballista(g) -> void:
	for s in [-1.,1.]:
		g.tube(Vector3(s*.8,0,.8),Vector3(0,1.4,0),.09,.09,WOOD,5)
		g.tube(Vector3(0,1.75,.9),Vector3(s*1.5,1.75,.45),.08,.04,LIGHT_WOOD,6)
		g.tube(Vector3(s*1.5,1.75,.45),Vector3(0,1.75,-.7),.012,.012,Color(.9,.86,.74),4)
	g.tube(Vector3(0,0,-1.1),Vector3(0,1.4,0),.09,.09,WOOD,5)
	box(g,Vector3(0,1.6,0),Vector3(.26,.24,2.6),WOOD)
	g.tube(Vector3(0,1.78,-.8),Vector3(0,1.78,1.6),.035,.03,LIGHT_WOOD,5)

# What a building leaves: a heap one metre across and as high as it is deep.
static func rubble(g) -> void:
	for i in 26:
		var a:=i*2.4
		var out:=.10+.42*fposmod(i*.618,1.)
		var y:=.16*(1.-out*1.6)
		var c:Color=[Color(.62,.57,.48),Color(.55,.30,.22),Color(.36,.26,.17),Color(.72,.66,.55)][i%4]
		var s:=Vector3(.05+.05*(i%3),.03+.02*(i%2),.06+.04*((i*7)%3))
		var mid:=Vector3(cos(a)*out,maxf(.012,y),sin(a)*out)
		if i%4==2: g.tube(mid,mid+Vector3(cos(a*1.7)*.24,.10*fposmod(i*.37,1.),sin(a*1.7)*.24),.014,.012,c,5)
		else: g.bulb(mid,s,c,5,3,a)
	g.bulb(Vector3(0,.02,0),Vector3(.46,.10,.44),Color(.46,.41,.34),10,4)
