extends "res://scripts/medieval/town_shapes.gd"
# Everything built in the Egypt of the slave giant, in metres, feet at y = 0, front
# toward +z. The alpha of a colour picks the surface, as in the Medieval town.

const MUD := Color(.74,.58,.40)
const PALE_MUD := Color(.88,.76,.57)
const LIME := Color(.84,.76,.61,STONE)
const SAND_WALL := Color(.80,.69,.51,STONE)
const RED := Color(.72,.22,.14)
const BLUE := Color(.12,.36,.58)
const GREEN := Color(.16,.48,.38)
const GOLD := Color(.95,.72,.22)
const REED := Color(.70,.62,.34,PLANK)
const GRANITE := Color(.60,.36,.29)

# A wall that leans inward: every Egyptian front does.
static func batter(g,mid:Vector3,foot:Vector2,top:Vector2,high:float,c:Color,roof:=true) -> void:
	var a:=foot*.5
	var b:=top*.5
	for s in [-1.,1.]:
		g.quad(mid+Vector3(s*a.x,0,-a.y),mid+Vector3(s*a.x,0,a.y),mid+Vector3(s*b.x,high,b.y),mid+Vector3(s*b.x,high,-b.y),c,Vector3(s,.1,0))
		g.quad(mid+Vector3(-a.x,0,s*a.y),mid+Vector3(a.x,0,s*a.y),mid+Vector3(b.x,high,s*b.y),mid+Vector3(-b.x,high,s*b.y),c,Vector3(0,.1,s))
	if roof: g.quad(mid+Vector3(-b.x,high,-b.y),mid+Vector3(b.x,high,-b.y),mid+Vector3(b.x,high,b.y),mid+Vector3(-b.x,high,b.y),Color(c,1.).lightened(.06),Vector3.UP)

# The hollow moulding along the top of a wall.
static func cornice(g,mid:Vector3,size:Vector2,high:float) -> void:
	batter(g,mid,size,size+Vector2(high,high)*1.3,high,PALE_MUD)
	box(g,mid+Vector3.UP*high*1.12,Vector3(size.x+high*1.4,high*.28,size.y+high*1.4),LIME)
	box(g,mid-Vector3.UP*high*.12,Vector3(size.x+.2,high*.26,size.y+.2),BLUE)

# Mud brick with a walled roof to sleep on. Floors get smaller upward.
static func home(g,w:float,l:float,floors:int,wall:Color,trim:Color) -> void:
	var y:=0.
	for f in floors:
		var fw:=w*(1.-.28*f)
		var fl:=l*(1.-.30*f)
		var back:=-.5*(l-fl)
		var at:=Vector3(-.5*(w-fw)*float(f%2),y,back)
		batter(g,at,Vector2(fw,fl),Vector2(fw-.35,fl-.35),3.1,wall)
		for s in [-1.,1.]:
			box(g,at+Vector3(s*(fw*.5-.30),3.32,0),Vector3(.25,.5,fl-.35),wall.lightened(.08))
			box(g,at+Vector3(0,3.32,s*(fl*.5-.30)),Vector3(fw-.35,.5,.25),wall.lightened(.08))
			for k in 2: box(g,at+Vector3(s*(fw*.5-.10),2.15,(k-.5)*fl*.45),Vector3(.14,.6,.5),HOLE)
		box(g,at+Vector3(0,2.72,fl*.5-.10),Vector3(fw-.2,.22,.16),trim)
		for k in 4: g.tube(at+Vector3((k-1.5)*fw*.22,2.95,fl*.5-.25),at+Vector3((k-1.5)*fw*.22,2.95,fl*.5+.30),.08,.08,WOOD,5)
		var door:=-fw*.2 if f==0 else fw*.15
		box(g,at+Vector3(door,1.,fl*.5-.05),Vector3(1.05,2.,.22),HOLE)
		box(g,at+Vector3(door,2.08,fl*.5+.0),Vector3(1.4,.2,.26),trim)
		if f==0: box(g,at+Vector3(fw*.25,1.9,fl*.5-.05),Vector3(.7,.6,.2),HOLE)
		y+=3.1
	# An awning of reeds on the lowest roof and a ladder up to it.
	if floors==1:
		for s in [-1.,1.]: g.tube(Vector3(s*w*.3,3.1,l*.05),Vector3(s*w*.3,4.9,l*.05),.06,.06,WOOD,5)
		g.quad(Vector3(-w*.38,4.85,l*.12),Vector3(w*.38,4.85,l*.12),Vector3(w*.38,4.5,-l*.42),Vector3(-w*.38,4.5,-l*.42),REED,Vector3.UP)
	else:
		for s in [-1.,1.]: g.tube(Vector3(w*.5+.9,0,l*.2+s*.25),Vector3(w*.5-.1,3.5,l*.2+s*.25),.05,.05,LIGHT_WOOD,4)
		for k in 7: g.tube(Vector3(w*.5+.8-.13*k,.35+.45*k,l*.2-.25),Vector3(w*.5+.8-.13*k,.35+.45*k,l*.2+.25),.04,.04,LIGHT_WOOD,4)

static func silo(g) -> void:
	g.tube(Vector3.ZERO,Vector3.UP*2.2,1.75,1.65,PALE_MUD,12)
	for i in 4:
		var a:=PI*.5*i/4.
		var b:=PI*.5*(i+1)/4.
		g.tube(Vector3.UP*(2.2+1.9*sin(a)),Vector3.UP*(2.2+1.9*sin(b)),1.65*cos(a),maxf(.02,1.65*cos(b)),PALE_MUD.lightened(.04*(i%2)),12)
	box(g,Vector3(0,1.9,1.62),Vector3(.8,.9,.2),WOOD)
	g.tube(Vector3(0,.5,0),Vector3(0,.75,0),1.76,1.75,RED,12)

static func palace(g) -> void:
	box(g,Vector3(0,.6,0),Vector3(23,1.2,17),LIME)
	batter(g,Vector3(0,1.2,-2),Vector2(20,11),Vector2(19,10),7.5,Color(PALE_MUD,1.))
	cornice(g,Vector3(0,8.7,-2),Vector2(19,10),.9)
	batter(g,Vector3(0,9.6,-3.2),Vector2(9,6),Vector2(8.4,5.4),4.,Color(PALE_MUD,1.))
	cornice(g,Vector3(0,13.6,-3.2),Vector2(8.4,5.4),.6)
	for k in 6: lotus(g,Vector3(-8.+3.2*k,1.2,5.6),.55,6.2)
	box(g,Vector3(0,8.0,5.4),Vector3(19,1.1,2.6),LIME)
	box(g,Vector3(0,7.75,6.75),Vector3(19,.5,.12),BLUE)
	box(g,Vector3(0,3.4,3.3),Vector3(3.,4.4,.3),HOLE)
	for s in [-1.,1.]:
		for k in 3: box(g,Vector3(s*(3.+2.3*k),5.2,3.32),Vector3(.8,1.6,.2),HOLE)
		g.tube(Vector3(s*10.6,0,8.),Vector3(s*10.6,11.,8.),.16,.09,WOOD,6)
		g.tri(Vector3(s*10.6,11.,8.),Vector3(s*10.6,8.8,8.),Vector3(s*10.6+2.6,9.8,8.2),RED,Vector3.BACK)
	for i in 4: box(g,Vector3(0,.15+.27*i,9.6-.35*i),Vector3(5.,.30,.7),LIME)

# A painted column that opens like a flower.
static func lotus(g,at:Vector3,r:float,h:float) -> void:
	g.tube(at,at+Vector3.UP*h*.05,r*1.5,r*1.4,LIME,10)
	g.tube(at+Vector3.UP*h*.05,at+Vector3.UP*h*.16,r*.92,r,GREEN,10)
	g.tube(at+Vector3.UP*h*.16,at+Vector3.UP*h*.74,r,r*.88,LIME,10)
	for y in [.30,.52]:
		g.tube(at+Vector3.UP*h*y,at+Vector3.UP*h*(y+.03),r*1.05,r*1.05,RED if y<.4 else BLUE,10)
	for k in 3: g.tube(at+Vector3.UP*h*(.72+.02*k),at+Vector3.UP*h*(.735+.02*k),r*.96,r*.96,[BLUE,GOLD,RED][k],10)
	g.tube(at+Vector3.UP*h*.78,at+Vector3.UP*h*.94,r*.86,r*1.75,GREEN.lightened(.12),10)
	g.tube(at+Vector3.UP*h*.94,at+Vector3.UP*h*.955,r*1.75,.02,GOLD,10)
	box(g,at+Vector3.UP*h*.977,Vector3(r*1.7,h*.045,r*1.7),LIME)

static func column(g) -> void:
	lotus(g,Vector3.ZERO,.95,10.)

# One of the two towers of a temple gate, a slab with flag poles and a painted king.
static func pylon(g) -> void:
	batter(g,Vector3.ZERO,Vector2(13,5.6),Vector2(10.6,4.),16.,SAND_WALL)
	cornice(g,Vector3(0,16.,0),Vector2(10.6,4.),1.1)
	for s in [-1.,1.]:
		g.tube(Vector3(s*3.6,0,3.3),Vector3(s*3.6,20.,3.1),.18,.10,WOOD,6)
		for k in 2: g.tri(Vector3(s*3.6,19.9-.9*k,3.1),Vector3(s*3.6,19.1-.9*k,3.1),Vector3(s*3.6+2.4,19.4-.9*k,3.5),[RED,BLUE][k],Vector3.BACK)
	var z:=2.62
	# The king strides, arm raised, over small bound enemies.
	box(g,Vector3(0,3.2,z+.18),Vector3(9.,.25,.08),RED)
	for part in [[Vector3(0,7.9,0),Vector3(1.7,2.7,.1),Color(.55,.24,.14)],[Vector3(0,6.1,0),Vector3(2.,1.4,.1),Color(.95,.93,.84)],[Vector3(-.7,4.5,.1),Vector3(.55,2.1,.1),Color(.55,.24,.14)],[Vector3(.8,4.5,.1),Vector3(.55,2.1,.1),Color(.55,.24,.14)],
		[Vector3(0,10.1,-.16),Vector3(1.,1.1,.1),Color(.55,.24,.14)],[Vector3(0,11.3,-.2),Vector3(.9,1.5,.1),Color(.93,.90,.80)],[Vector3(1.6,9.7,-.1),Vector3(.45,2.4,.1),Color(.55,.24,.14)],[Vector3(1.9,11.2,-.2),Vector3(2.3,.32,.1),GOLD],[Vector3(-1.5,8.3,0),Vector3(1.6,.42,.1),Color(.55,.24,.14)]]:
		box(g,part[0]+Vector3(0,0,z-.045*(part[0].y-4.)+.05),part[1],part[2])
	for k in 5: box(g,Vector3(-4.6+.9*k,3.9,z+.12),Vector3(.5,1.,.1),[BLUE,GREEN][k%2])
	for y in [5.,8.,11.]: 
		for s in [-1.,1.]: box(g,Vector3(s*(5.7-.075*y),y,z-.045*y+.18),Vector3(.7,.7,.1),[BLUE,RED,GREEN][int(y/3.)%3])

# The lintel and door between the two.
static func gate(g) -> void:
	for s in [-1.,1.]: box(g,Vector3(s*2.6,4.5,0),Vector3(1.4,9.,4.),LIME)
	box(g,Vector3(0,9.7,0),Vector3(6.8,1.8,4.2),LIME)
	cornice(g,Vector3(0,10.6,0),Vector2(6.8,4.2),.8)
	# The winged sun.
	g.tube(Vector3(0,9.8,2.1),Vector3(0,9.8,2.32),.55,.5,GOLD,12)
	for s in [-1.,1.]:
		for k in 5: g.quad(Vector3(s*.5,9.95-.06*k,2.18),Vector3(s*(3.1-.35*k),10.05-.22*k,2.18),Vector3(s*(3.-.35*k),9.86-.22*k,2.2),Vector3(s*.5,9.8-.08*k,2.2),[BLUE,RED,GREEN,GOLD,BLUE][k],Vector3.BACK)

static func shrine(g) -> void:
	box(g,Vector3(0,.6,0),Vector3(26,1.2,20),LIME)
	batter(g,Vector3(0,1.2,-1),Vector2(23,16),Vector2(21.6,14.6),10.5,SAND_WALL)
	cornice(g,Vector3(0,11.7,-1),Vector2(21.6,14.6),1.2)
	box(g,Vector3(0,4.4,6.8),Vector3(4.2,6.4,.8),HOLE)
	box(g,Vector3(0,8.2,7.),Vector3(6.,1.2,1.),GOLD)
	for s in [-1.,1.]:
		for k in 3: lotus(g,Vector3(s*(4.6+3.*k),1.2,8.2),.6,8.4)
	box(g,Vector3(0,9.9,8.),Vector3(23,1.1,2.4),LIME)
	box(g,Vector3(0,9.6,9.25),Vector3(23,.4,.12),RED)

static func rampart_mud(g,l:float) -> void:
	batter(g,Vector3.ZERO,Vector2(l,2.8),Vector2(l,2.),6.4,Color(MUD,STONE))
	for k in 6: g.tube(Vector3((k-2.5)*l/6.,6.4,0),Vector3((k-2.5)*l/6.,7.1,0),.7,.35,PALE_MUD,7)
	box(g,Vector3(0,5.9,1.12),Vector3(l,.3,.12),RED)

static func obelisk(g) -> void:
	box(g,Vector3(0,.35,0),Vector3(2.2,.7,2.2),LIME)
	batter(g,Vector3(0,.7,0),Vector2(1.45,1.45),Vector2(.95,.95),10.4,GRANITE,false)
	batter(g,Vector3(0,11.1,0),Vector2(.95,.95),Vector2(.02,.02),1.3,GOLD)
	for s in [-1.,1.]:
		for k in 8:
			var y:=2.+1.05*k
			var out:=.73-.024*(y-.7)+.02
			var c:=GOLD.darkened(.12)
			for t in [[-.18,.34,.22],[.16,.18,.42],[-.02,.52,.10]]:
				var at:=Vector3(t[0],y+.22*float(t[2]<.2),s*out)
				box(g,at,Vector3(t[1]*.5,t[2],.05),c,false)
				box(g,Vector3(s*out,at.y,t[0]),Vector3(.05,t[2],t[1]*.5),c,false)

# A ram lying on a plinth: one of the avenue.
static func ram(g) -> void:
	box(g,Vector3(0,.5,0),Vector3(1.7,1.,3.8),LIME)
	var c:=Color(.87,.74,.52)
	g.bulb(Vector3(0,1.55,-.5),Vector3(.62,.62,1.35),c,10,5)
	g.bulb(Vector3(0,1.9,.7),Vector3(.50,.75,.55),c,9,5)
	for s in [-1.,1.]:
		g.tube(Vector3(s*.42,1.12,.5),Vector3(s*.42,1.12,1.75),.17,.15,c.darkened(.05),7)
		g.bulb(Vector3(s*.55,1.3,-1.2),Vector3(.3,.42,.55),c.darkened(.04),8,4)
		for k in 5:
			var a:=k*1.1
			var b:=(k+1)*1.1
			g.tube(Vector3(s*(.33+.03*k),2.55+.27*cos(a),.85-.27*sin(a)),Vector3(s*(.36+.03*k),2.55+.27*cos(b),.85-.27*sin(b)),.12-.015*k,.105-.015*k,GOLD.darkened(.1),6)
	g.bulb(Vector3(0,2.5,1.),Vector3(.30,.33,.50),c.lightened(.05),9,5)

# A king on his throne, four times the size of life.
static func colossus(g) -> void:
	var c:=Color(.84,.70,.48)
	box(g,Vector3(0,.5,.3),Vector3(3.6,1.,5.),LIME)
	box(g,Vector3(0,2.6,-1.),Vector3(3.,3.2,2.2),SAND_WALL)
	box(g,Vector3(0,5.6,-1.9),Vector3(2.4,3.2,.6),SAND_WALL)
	for s in [-1.,1.]:
		g.tube(Vector3(s*.65,1.,1.5),Vector3(s*.65,3.7,1.4),.42,.46,c,9)
		g.tube(Vector3(s*.65,3.95,1.5),Vector3(s*.6,4.2,-.8),.50,.6,Color(.95,.93,.84),9)
		g.bulb(Vector3(s*.65,1.12,2.),Vector3(.4,.22,.7),c,8,4)
		g.tube(Vector3(s*1.25,6.6,-.9),Vector3(s*1.3,4.9,-.4),.34,.28,c,8)
		g.tube(Vector3(s*1.3,4.9,-.4),Vector3(s*.75,4.55,1.1),.28,.24,c,8)
		g.quad(Vector3(s*.35,8.9,-.6),Vector3(s*.95,8.,-.7),Vector3(s*.85,6.7,.0),Vector3(s*.45,6.9,.15),BLUE,Vector3(s,0,1))
	g.tube(Vector3(0,4.2,-.9),Vector3(0,6.8,-.9),.85,1.15,c,10)
	g.tube(Vector3(0,6.6,-.9),Vector3(0,7.1,-.85),1.2,.6,GOLD,12)
	g.bulb(Vector3(0,8.,-.5),Vector3(.62,.78,.66),c.lightened(.05),11,6)
	g.bulb(Vector3(0,8.35,-.75),Vector3(.85,.72,.70),BLUE,11,5)
	g.tube(Vector3(0,8.55,-.7),Vector3(0,8.72,-.7),.80,.78,GOLD,12)
	g.tube(Vector3(0,7.25,.1),Vector3(0,6.5,.25),.16,.12,GOLD.darkened(.3),6)
	g.tube(Vector3(0,8.9,-.75),Vector3(0,10.3,-.95),.6,.30,Color(.95,.93,.86),10)
	g.bulb(Vector3(0,10.35,-.95),Vector3(.30,.30,.30),Color(.95,.93,.86),8,4)
	for s in [-1.,1.]: g.bulb(Vector3(s*.23,8.08,.1),Vector3(.12,.06,.06),Color(.08,.07,.07),6,3)

# One stone of the pyramid, 4 m wide and 3 m high.
static func block(g) -> void:
	var c:=Color(.80,.71,.56)
	box(g,Vector3(0,1.48,0),Vector3(3.95,2.94,3.95),c)
	for s in [-1.,1.]:
		g.quad(Vector3(-1.98,.04,s*1.985),Vector3(1.98,.04,s*1.985),Vector3(1.98,.35,s*1.985),Vector3(-1.98,.35,s*1.985),c.darkened(.13),Vector3(0,0,s))
		g.quad(Vector3(s*1.985,.04,-1.98),Vector3(s*1.985,.04,1.98),Vector3(s*1.985,.35,1.98),Vector3(s*1.985,.35,-1.98),c.darkened(.13),Vector3(s,0,0))

static func ramp(g) -> void:
	# Packed earth up to the third course.
	var c:=Color(.72,.55,.36)
	var a:=[Vector3(-3.6,0,14),Vector3(3.6,0,14),Vector3(-2.6,8.8,-14),Vector3(2.6,8.8,-14),Vector3(-6.2,0,-14),Vector3(6.2,0,-14)]
	g.quad(a[0],a[1],a[3],a[2],c.lightened(.12),Vector3.UP)
	g.tri(a[0],a[4],a[2],c,Vector3(-1,.3,0))
	g.tri(a[1],a[5],a[3],c,Vector3(1,.3,0))
	g.quad(a[4],a[5],a[3],a[2],c.darkened(.1),Vector3.FORWARD)
	for k in 9: box(g,Vector3(0,.25+.95*k,12.5-3.*k),Vector3(6.6-.2*k,.18,.35),WOOD)

# Stone on a sledge with ropes in front (+z).
static func sled(g) -> void:
	for s in [-1.,1.]:
		g.tube(Vector3(s*.8,.18,-1.7),Vector3(s*.8,.18,1.7),.16,.16,WOOD,6)
		g.tube(Vector3(s*.8,.18,1.7),Vector3(s*.8,.6,2.2),.16,.10,WOOD,6)
		g.tube(Vector3(s*.5,.5,2.),Vector3(s*.9,.95,11.),.018,.018,Color(.80,.68,.44),4)
	for z in [-1.2,0.,1.2]: box(g,Vector3(0,.36,z),Vector3(1.9,.14,.3),WOOD)
	box(g,Vector3(0,1.25,0),Vector3(1.9,1.6,2.8),Color(.80,.71,.56))
	for z in [-.7,.7]: box(g,Vector3(0,1.26,z),Vector3(1.96,1.66,.12),Color(.80,.68,.44))

# A leaning frame that lifts blocks.
static func crane(g) -> void:
	for s in [-1.,1.]:
		g.tube(Vector3(s*2.,0,1.4),Vector3(s*.3,7.,0),.17,.13,WOOD,6)
		g.tube(Vector3(s*2.,0,-1.8),Vector3(s*.3,7.,0),.17,.13,WOOD,6)
		box(g,Vector3(s*2.,.2,-.2),Vector3(.35,.4,4.4),WOOD)
	g.tube(Vector3(0,6.7,-3.4),Vector3(0,7.6,3.8),.18,.12,LIGHT_WOOD,6)
	g.tube(Vector3(0,7.5,3.6),Vector3(0,3.2,3.6),.04,.04,Color(.80,.68,.44),4)
	box(g,Vector3(0,2.6,3.6),Vector3(1.5,1.1,1.5),Color(.80,.71,.56))
	box(g,Vector3(0,6.2,-3.2),Vector3(1.1,1.1,1.1),MUD)

static func basket(g) -> void:
	var c:=Color(.72,.54,.28)
	g.tube(Vector3.ZERO,Vector3.UP*.42,.36,.50,c,11)
	g.tube(Vector3.UP*.36,Vector3.UP*.46,.53,.53,c.darkened(.25),11)
	g.tube(Vector3.UP*.18,Vector3.UP*.23,.46,.47,RED,11)
	g.tube(Vector3.UP*.40,Vector3.UP*.41,.48,.02,c.darkened(.35),11)

static func jar(g) -> void:
	var c:=Color(.72,.40,.24)
	g.tube(Vector3.ZERO,Vector3.UP*.45,.16,.36,c,10)
	g.tube(Vector3.UP*.45,Vector3.UP*.85,.36,.18,c,10)
	g.tube(Vector3.UP*.85,Vector3.UP*1.05,.16,.22,c.lightened(.1),10)
	g.tube(Vector3.UP*.52,Vector3.UP*.60,.365,.35,BLUE,10)

static func palm(g) -> void:
	var bark:=Color(.50,.37,.23)
	var last:=Vector3.ZERO
	for i in 7:
		var p:=Vector3(.10*i*i*.16,1.05*(i+1),.05*i)
		g.tube(last,p,.27-.018*i,.21-.018*i,bark.darkened(.08*(i%2)),8)
		last=p
	for i in 11:
		var a:=TAU*i/11.
		var d:=Vector3(cos(a),0,sin(a))
		var up:=.75 if i%2 else .15
		var c:=Color(.32,.50,.20) if i%2 else Color(.42,.58,.24)
		g.leaf(last,last+d*1.7+Vector3.UP*up,.30,.35,c)
		g.leaf(last+d*1.45+Vector3.UP*(up+.05),last+d*3.2+Vector3.UP*(up-1.35),.34,.25,c.darkened(.05))
	for i in 5: g.bulb(last+Vector3(cos(i*1.25)*.34,-.3,sin(i*1.25)*.34),Vector3(.17,.26,.17),Color(.56,.27,.12),6,3)

static func boat(g) -> void:
	# Bundled reeds, turned up at both ends, with a sail.
	var c:=REED
	for s in [-1.,0.,1.]:
		g.tube(Vector3(s*.55,.42,-3.),Vector3(s*.55,.42,3.),.42,.42,Color(c,1.),8)
		for e in [-1.,1.]:
			g.tube(Vector3(s*.55,.42,e*3.),Vector3(s*.30,.95,e*4.3),.42,.28,Color(c,1.),8)
			g.tube(Vector3(s*.30,.95,e*4.3),Vector3(s*.06,2.1,e*4.9),.28,.10,Color(c,1.),7)
	for z in [-2.6,-1.,1.,2.6]: box(g,Vector3(0,.55,z),Vector3(2.1,.72,.14),RED)
	g.tube(Vector3(0,.7,.3),Vector3(0,6.2,.3),.10,.06,WOOD,6)
	g.tube(Vector3(-1.9,5.8,.35),Vector3(1.9,5.8,.35),.05,.05,WOOD,5)
	g.quad(Vector3(-1.8,5.7,.38),Vector3(1.8,5.7,.38),Vector3(1.5,2.,.9),Vector3(-1.5,2.,.9),Color(.93,.88,.76),Vector3.BACK)
	g.quad(Vector3(-1.72,4.6,.56),Vector3(1.72,4.6,.56),Vector3(1.64,3.9,.66),Vector3(-1.64,3.9,.66),RED,Vector3.BACK)
	box(g,Vector3(0,1.35,-1.6),Vector3(1.5,1.2,1.7),REED)

static func mastaba(g) -> void:
	batter(g,Vector3.ZERO,Vector2(8,12),Vector2(6.6,10.6),3.6,SAND_WALL)
	box(g,Vector3(1.4,1.1,5.75),Vector3(1.3,2.2,.5),HOLE)
	box(g,Vector3(1.4,2.35,5.75),Vector3(1.9,.3,.6),RED)

static func coffin(g) -> void:
	box(g,Vector3(0,.45,0),Vector3(2.4,.9,4.6),GRANITE)
	g.tube(Vector3(0,1.05,-1.7),Vector3(0,1.1,1.2),.55,.72,GOLD,10)
	g.bulb(Vector3(0,1.25,1.5),Vector3(.55,.55,.62),GOLD.lightened(.1),10,5)
	for k in 5: g.tube(Vector3(0,1.08,-1.4+.5*k),Vector3(0,1.08,-1.25+.5*k),.62+.03*k,.63+.03*k,BLUE if k%2 else RED,10)
	for s in [-1.,1.]: g.bulb(Vector3(s*.20,1.62,1.75),Vector3(.10,.10,.10),Color(.08,.07,.07),6,3)

static func hoard(g) -> void:
	for i in 26:
		var a:=i*2.4
		var out:=.95*sqrt(fposmod(i*.618,1.))
		g.bulb(Vector3(cos(a)*out,.55*(1.-out)+.08,sin(a)*out),Vector3(.20,.10,.20),GOLD.lightened(.08*(i%3)),7,3)
	for k in 3: g.tube(Vector3(cos(k*2.1)*.5,.3,sin(k*2.1)*.5),Vector3(cos(k*2.1)*.6,.95,sin(k*2.1)*.6),.12,.22,GOLD,8)

static func rock(g) -> void:
	for i in 4: g.bulb(Vector3(cos(i*1.7)*.35,.35+.12*(i%2),sin(i*1.7)*.35),Vector3(.62,.60-.08*i,.55),Color(.70,.48,.32).darkened(.05*(i%3)),8,4,i)

# A shattered column, for the ruins the cobra lives in.
static func stump(g) -> void:
	g.tube(Vector3.ZERO,Vector3.UP*.4,1.4,1.3,LIME,10)
	g.tube(Vector3.UP*.4,Vector3(.1,3.6,0),.95,.92,LIME,10)
	g.tube(Vector3(.1,3.6,0),Vector3(.5,4.2,.1),.92,.3,LIME,10)
	g.tube(Vector3.UP*1.6,Vector3.UP*1.9,1.,1.,BLUE,10)

# One of the great pyramids on the horizon, one metre high.
static func far_pyramid(g) -> void:
	var c:=Color(.74,.60,.40)
	batter(g,Vector3.ZERO,Vector2(1.57,1.57),Vector2(.20,.20),.87,c)
	batter(g,Vector3(0,.87,0),Vector2(.20,.20),Vector2(.001,.001),.13,GOLD)
