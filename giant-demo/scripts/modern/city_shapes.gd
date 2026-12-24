extends "res://scripts/medieval/town_shapes.gd"
# Everything built in the modern city. Buildings that come in many sizes fill a unit
# box (x and z from -.5 to .5, y from 0 to 1) and are stretched where they are placed;
# landmarks and machines are in metres. Colours carry the surface in their alpha:
# GLASS curtain walls, ROOMS punched windows, SIGN glows at night; 1 is plain
# (see Metropolis.CITY_CODE).

const GLASS := .5
const ROOMS := .7
const SIGN := .85
const PALE := Color(.80,.79,.76)
const GREY := Color(.55,.56,.57)
const DARK := Color(.20,.21,.23)
const RED := Color(.78,.20,.15)
const STEEL := Color(.62,.65,.68)

static func glass(c:Color) -> Color:
	return Color(c,GLASS)

static func rooms(c:Color) -> Color:
	return Color(c,ROOMS)

static func sign_(c:Color) -> Color:
	return Color(c,SIGN)

# --- the many --------------------------------------------------------------------------------

static func block(g) -> void:
	box(g,Vector3(0,.485,0),Vector3(1,.97,1),rooms(PALE))
	for s in [-1.,1.]:
		box(g,Vector3(s*.48,.985,0),Vector3(.04,.03,1.),GREY)
		box(g,Vector3(0,.985,s*.48),Vector3(.92,.03,.04),GREY)
	box(g,Vector3(.18,1.,-.15),Vector3(.34,.07,.30),GREY)
	box(g,Vector3(-.24,.99,.2),Vector3(.16,.05,.16),STEEL)

# A slab of flats: balconies toward the sun, a stair house on the roof, a coloured edge.
static func slab(g) -> void:
	box(g,Vector3(0,.485,0),Vector3(.97,.97,.86),rooms(Color(.86,.85,.81)))
	for s in [-1.,1.]: box(g,Vector3(s*.485,.49,0),Vector3(.03,.98,1.),Color(.45,.58,.66))
	for i in 5: box(g,Vector3(-.40+.2*i,.48,.45),Vector3(.022,.96,.10),PALE)
	for i in 3: box(g,Vector3(-.3+.3*i,.995,0),Vector3(.12,.05,.5),GREY)

static func office(g) -> void:
	box(g,Vector3(0,.04,0),Vector3(1,.08,1),Color(.40,.38,.36))
	box(g,Vector3(0,.53,0),Vector3(.90,.90,.90),glass(Color(.42,.55,.62)))
	for s in [-1.,1.]:
		for t in [-1.,1.]: box(g,Vector3(s*.445,.53,t*.445),Vector3(.05,.92,.05),PALE)
	box(g,Vector3(0,.99,0),Vector3(.60,.05,.50),GREY)

static func tower_step(g) -> void:
	box(g,Vector3(0,.02,0),Vector3(1.,.04,1.),Color(.42,.40,.38))
	box(g,Vector3(0,.32,0),Vector3(.94,.60,.94),glass(Color(.36,.50,.60)))
	box(g,Vector3(0,.72,0),Vector3(.74,.24,.74),glass(Color(.40,.55,.64)))
	box(g,Vector3(0,.88,0),Vector3(.50,.10,.50),glass(Color(.45,.60,.68)))
	for y in [.62,.84,.93]: box(g,Vector3(0,y,0),Vector3(.96 if y<.7 else (.76 if y<.9 else .52),.012,.96 if y<.7 else (.76 if y<.9 else .52)),PALE)
	g.tube(Vector3(0,.93,0),Vector3(0,1.,0),.025,.004,RED,6)

static func tower_round(g) -> void:
	g.tube(Vector3.ZERO,Vector3(0,.05,0),.50,.49,Color(.40,.38,.37),16)
	g.tube(Vector3(0,.05,0),Vector3(0,.72,0),.46,.44,glass(Color(.34,.47,.52)),16)
	g.tube(Vector3(0,.72,0),Vector3(0,.93,0),.44,.31,glass(Color(.40,.54,.60)),16)
	g.tube(Vector3(0,.93,0),Vector3(0,.96,0),.33,.33,PALE,16)
	g.tube(Vector3(0,.96,0),Vector3(0,1.,0),.02,.01,RED,5)

# A slanting crown, two fins of light down the front.
static func tower_blade(g) -> void:
	var c:=glass(Color(.48,.52,.56))
	box(g,Vector3(0,.42,0),Vector3(.92,.84,.80),c,false)
	for s in [-1.,1.]:
		g.quad(Vector3(-.46,.84,s*.40),Vector3(.46,.84,s*.40),Vector3(.46,1.,s*.40),Vector3(-.46,.88,s*.40),c,Vector3(0,0,s))
		box(g,Vector3(s*.47,.45,0),Vector3(.03,.90,.84),PALE)
		box(g,Vector3(s*.18,.44,.405),Vector3(.03,.86,.02),sign_(Color(.95,.85,.55)))
	g.quad(Vector3(.46,.84,-.40),Vector3(.46,.84,.40),Vector3(.46,1.,.40),Vector3(.46,1.,-.40),c,Vector3.RIGHT)
	g.quad(Vector3(-.46,.88,-.40),Vector3(-.46,.88,.40),Vector3(.46,1.,.40),Vector3(.46,1.,-.40),GREY,Vector3.UP)

static func shop(g) -> void:
	box(g,Vector3(0,.47,0),Vector3(1,.94,1),rooms(Color(.74,.68,.60)))
	box(g,Vector3(0,.97,0),Vector3(1.02,.06,1.02),GREY)
	var c:=[Color(.93,.30,.26),Color(.25,.62,.90),Color(.98,.78,.25),Color(.35,.80,.48)]
	for i in 4:
		box(g,Vector3(-.36+.24*i,.24+.02*(i%2),.51),Vector3(.21,.10,.02),sign_(c[i]))
		box(g,Vector3(.51,.24+.02*(i%2),-.36+.24*i),Vector3(.02,.10,.21),sign_(c[(i+2)%4]))
	box(g,Vector3(-.44,.62,.54),Vector3(.05,.44,.10),sign_(c[0]))
	box(g,Vector3(.44,.60,.54),Vector3(.05,.40,.10),sign_(c[3]))

static func shed(g) -> void:
	box(g,Vector3(0,.36,0),Vector3(1,.72,1),Color(.60,.64,.66),false)
	gable(g,Vector3.UP*.72,1.,1.,.28,.02,Color(.36,.47,.56),Color(.60,.64,.66))
	box(g,Vector3(0,.28,.505),Vector3(.42,.52,.01),DARK)

# --- in metres -----------------------------------------------------------------------------------

# Four family houses with their gardens, 34 x 24 m.
static func homes(g) -> void:
	var roofs:=[Color(.62,.27,.20),Color(.30,.38,.46),Color(.45,.30,.22),Color(.33,.46,.40)]
	var walls:=[Color(.90,.86,.78),Color(.84,.80,.74),Color(.80,.72,.62),Color(.88,.88,.86)]
	for i in 4:
		var at:=Vector3(-8.6+17.2*(i%2),0,-6. if i<2 else 6.)
		box(g,at+Vector3(0,2.9,0),Vector3(11.,5.8,8.),rooms(walls[i]),false)
		gable(g,at+Vector3(0,5.8,0),11.,8.,3.2,.7,roofs[i],walls[i])
		g.bulb(at+Vector3(7.2,2.,2.6),Vector3(1.6,2.,1.6),Color(.27,.42,.20),6,3)

# The tallest thing in the country: a tapering needle, 555 m.
static func needle(g) -> void:
	var c:=glass(Color(.58,.68,.74))
	g.tube(Vector3.ZERO,Vector3(0,26,0),46.,44.,Color(.46,.45,.44),14)
	var at:=[[26.,36.],[150.,35.],[290.,30.],[410.,23.],[490.,15.]]
	for i in 4: g.tube(Vector3(0,at[i][0],0),Vector3(0,at[i+1][0],0),at[i][1],at[i+1][1],c,14)
	for s in [-1.,1.]:
		g.tri(Vector3(s*15.,490,-9),Vector3(s*15.,490,9),Vector3(s*5.,545,0),c,Vector3(s,0,0))
		g.tri(Vector3(s*15.,490,-9),Vector3(s*2.,490,-13),Vector3(s*5.,545,0),c,Vector3(0,0,-1))
		g.tri(Vector3(s*15.,490,9),Vector3(s*2.,490,13),Vector3(s*5.,545,0),c,Vector3(0,0,1))
	g.tube(Vector3(0,490,0),Vector3(0,500,0),13.,10.,PALE,12)
	g.tube(Vector3(0,500,0),Vector3(0,555,0),1.6,.4,RED,6)
	for y in [150.,290.,410.]: g.tube(Vector3(0,y-2.,0),Vector3(0,y+2.,0),36.4 if y<200. else (31.2 if y<300. else 24.),36.4 if y<200. else (31.2 if y<300. else 24.),sign_(Color(.75,.88,1.)),14)

# A broadcasting tower on a hill, 236 m.
static func mast(g) -> void:
	g.tube(Vector3.ZERO,Vector3(0,8,0),20.,18.,PALE,14)
	g.tube(Vector3(0,8,0),Vector3(0,128,0),7.,5.,PALE,12)
	g.tube(Vector3(0,122,0),Vector3(0,130,0),6.,17.,GREY,16)
	g.tube(Vector3(0,130,0),Vector3(0,142,0),17.,17.,glass(Color(.40,.52,.58)),16)
	g.tube(Vector3(0,142,0),Vector3(0,150,0),17.,7.,PALE,16)
	for i in 5: g.tube(Vector3(0,150+17*i,0),Vector3(0,167+17*i,0),3.2-.5*i,2.8-.5*i,RED if i%2==0 else PALE,8)

static func chimney(g) -> void:
	for i in 6: g.tube(Vector3(0,i/6.,0),Vector3(0,(i+1)/6.,0),.040-.0025*i,.0375-.0025*i,RED if i%2 else PALE,12)

static func cooling(g) -> void:
	var r:=[48.,40.,33.,29.,30.,33.]
	for i in 5: g.tube(Vector3(0,22.*i,0),Vector3(0,22.*(i+1),0),r[i],r[i+1],Color(.76,.75,.72).darkened(.03*(i%2)),20)
	g.tube(Vector3(0,109.,0),Vector3(0,109.2,0),31.,.02,DARK,18)

static func reactor(g) -> void:
	g.tube(Vector3.ZERO,Vector3(0,34,0),22.,22.,PALE,18)
	g.bulb(Vector3(0,34,0),Vector3(22,20,22),PALE.lightened(.1),16,6)
	box(g,Vector3(34,11,0),Vector3(26,22,56),rooms(Color(.66,.68,.70)))

# A round gas holder on legs; it goes up with a bang.
static func gasball(g) -> void:
	for i in 8:
		var a:=TAU*i/8.
		g.tube(Vector3(cos(a)*10.,0,sin(a)*10.),Vector3(cos(a)*10.,13.,sin(a)*10.),.7,.7,STEEL,6)
	g.bulb(Vector3(0,14,0),Vector3(12,12,12),Color(.90,.89,.85),16,8)
	g.tube(Vector3(0,13.4,0),Vector3(0,14.6,0),12.2,12.2,RED,16)

static func stadium(g) -> void:
	var n:=28
	for i in n:
		var a:=TAU*i/n
		var b:=TAU*(i+1)/n
		var u:=Vector3(cos(a)*1.25,0,sin(a))
		var v:=Vector3(cos(b)*1.25,0,sin(b))
		var hi:=34.+5.*cos(a*2.)
		var hj:=34.+5.*cos(b*2.)
		var up_a:=Vector3.UP*hi
		var up_b:=Vector3.UP*hj
		g.quad(u*92.,v*92.,v*98.+up_b,u*98.+up_a,PALE if i%2 else Color(.70,.72,.74),u+v)
		g.quad(u*98.+up_a,v*98.+up_b,v*62.+up_b*.98,u*62.+up_a*.98,Color(.72,.73,.73),Vector3.UP)
		g.quad(u*52.+Vector3.UP*2,v*52.+Vector3.UP*2,v*90.+Vector3.UP*28,u*90.+Vector3.UP*28,[Color(.75,.25,.22),Color(.24,.40,.66),Color(.86,.72,.30)][i/4%3],Vector3.UP)
	g.quad(Vector3(-62,1,-48),Vector3(62,1,-48),Vector3(62,1,48),Vector3(-62,1,48),Color(.30,.52,.24),Vector3.UP)
	for i in 6: g.quad(Vector3(-52+20*i,1.2,-34),Vector3(-42+20*i,1.2,-34),Vector3(-42+20*i,1.2,34),Vector3(-52+20*i,1.2,34),Color(.36,.60,.28),Vector3.UP)

static func wheel(g) -> void:
	for s in [-1.,1.]:
		g.tube(Vector3(-26,0,s*9),Vector3(0,62,s*3),1.6,1.2,PALE,7)
		g.tube(Vector3(26,0,s*9),Vector3(0,62,s*3),1.6,1.2,PALE,7)
	g.tube(Vector3(0,62,-5),Vector3(0,62,5),3.,3.,GREY,10)
	var c:=[Color(.90,.35,.30),Color(.95,.75,.28),Color(.35,.68,.85),Color(.50,.78,.45)]
	for i in 20:
		var a:=TAU*i/20.
		var b:=TAU*(i+1)/20.
		var p:=Vector3(cos(a)*52.,62.+sin(a)*52.,0)
		var q:=Vector3(cos(b)*52.,62.+sin(b)*52.,0)
		for s in [-1.,1.]: g.tube(p+Vector3(0,0,s*2.4),q+Vector3(0,0,s*2.4),.7,.7,sign_(Color(.95,.95,1.)),5)
		g.tube(Vector3(0,62,0),p,.35,.35,STEEL,4)
		box(g,p*1.+Vector3(cos(a)*3.6,sin(a)*3.6,0),Vector3(4.2,4.6,4.4),c[i%4])

# A cable-stayed bridge over the river, along x.
static func bridge(g) -> void:
	box(g,Vector3(0,15,0),Vector3(268,3.4,25),GREY)
	for s in [-1.,1.]:
		box(g,Vector3(0,17.4,s*12.),Vector3(268,1.4,.5),PALE)
		for t in [-1.,1.]:
			g.tube(Vector3(s*62,0,t*13),Vector3(s*62,58,t*13),3.4,2.6,PALE,8)
			g.tube(Vector3(s*62,58,t*13),Vector3(s*62,104,0),2.6,2.,PALE,8)
			for i in 6:
				g.tube(Vector3(s*62,96-5*i,t*(1.+1.4*i)),Vector3(s*(62+11*(i+1)),17,t*12),.35,.35,Color(.93,.91,.85),4)
				g.tube(Vector3(s*62,96-5*i,t*(1.+1.4*i)),Vector3(s*(62-9.6*(i+1)),17,t*12),.35,.35,Color(.93,.91,.85),4)
	for i in 6: box(g,Vector3(-125+50*i,7,0),Vector3(5,14,20),PALE)

# Along z, 50 m, for the elevated railway.
static func rail(g) -> void:
	box(g,Vector3(0,11.,0),Vector3(9.,1.6,50.),Color(.70,.70,.68))
	for s in [-1.,1.]:
		box(g,Vector3(s*4.3,12.4,0),Vector3(.4,1.4,50.),PALE)
		box(g,Vector3(s*1.5,11.95,0),Vector3(.3,.3,50.),DARK)
	box(g,Vector3(0,5.2,0),Vector3(3.2,10.4,3.2),GREY)

# Six carriages standing on end (+y), so that a hand can take them like a club.
static func train(g) -> void:
	for i in 6:
		var y:=10.+20.6*i
		box(g,Vector3(0,y,0),Vector3(3.2,19.4,3.6),Color(.88,.89,.90))
		for s in [-1.,1.]:
			box(g,Vector3(s*1.63,y,.5),Vector3(.08,18.4,1.1),sign_(Color(.95,.88,.62)))
			box(g,Vector3(s*1.63,y,-.7),Vector3(.08,19.4,.5),Color(.20,.48,.78))
		g.tube(Vector3(0,y+9.6,0),Vector3(0,y+11.,0),1.,1.,DARK,6)

static func containers(g) -> void:
	var c:=[Color(.75,.27,.20),Color(.22,.42,.62),Color(.86,.62,.20),Color(.30,.52,.38),Color(.72,.72,.70),Color(.50,.30,.45)]
	for x in 4:
		for z in 2:
			for y in 4-(x*3+z*5)%3: box(g,Vector3(-7.8+5.2*x,1.5+2.9*y,-6.4+12.8*z),Vector3(4.6,2.8,12.2),c[(x*2+z*3+y*5)%6])

static func gantry(g) -> void:
	var c:=Color(.86,.33,.18)
	for x in [-9.,9.]:
		for z in [-10.,10.]: box(g,Vector3(x,24,z),Vector3(2.2,48,2.2),c)
		box(g,Vector3(x,48,0),Vector3(2.4,2.6,24),c)
		box(g,Vector3(x,18,0),Vector3(1.8,2.,20),c)
	for z in [-3.,3.]: box(g,Vector3(0,50.5,16+z*0.),Vector3(3.,3.,92),c)
	box(g,Vector3(0,55,-14),Vector3(9,8,12),PALE)
	g.tube(Vector3(0,48,0),Vector3(0,72,0),1.6,.8,c,6)
	g.tube(Vector3(0,72,0),Vector3(0,52,58),.5,.5,c,4)
	g.tube(Vector3(0,72,0),Vector3(0,52,-28),.5,.5,c,4)
	box(g,Vector3(0,40,40),Vector3(5,3,12),Color(.22,.42,.62))

# A building crane, a mast with one long arm.
static func jib(g) -> void:
	var c:=Color(.95,.72,.18)
	g.tube(Vector3.ZERO,Vector3(0,92,0),1.7,1.5,c,4)
	box(g,Vector3(0,.8,0),Vector3(8,1.6,8),GREY)
	box(g,Vector3(0,90,20),Vector3(2.2,2.6,70),c)
	box(g,Vector3(0,88,-17),Vector3(4,6,5),GREY)
	box(g,Vector3(1.8,86,0),Vector3(3,3.4,3),PALE)
	g.tube(Vector3(0,104,0),Vector3(0,91,50),.3,.3,c,4)
	g.tube(Vector3(0,104,0),Vector3(0,91,-15),.3,.3,c,4)
	g.tube(Vector3(0,90,0),Vector3(0,104,0),1.3,.3,c,4)

# Afloat along z: 190 m of container ship.
static func ship(g) -> void:
	var hull:=Color(.25,.33,.45)
	for s in [-1.,1.]:
		g.quad(Vector3(s*13,-6,-88),Vector3(s*13,-6,62),Vector3(s*15,11,66),Vector3(s*15,11,-92),hull,Vector3(s,0,0))
		g.quad(Vector3(s*13,-6,62),Vector3(0,-6,88),Vector3(0,14,100),Vector3(s*15,11,66),hull,Vector3(s,0,.7))
		g.quad(Vector3(s*13.6,-1,-90),Vector3(s*13.6,-1,64),Vector3(s*13.9,1.6,65),Vector3(s*13.9,1.6,-91),RED,Vector3(s,0,0))
		g.tri(Vector3(s*15,11,66),Vector3(0,14,100),Vector3(0,11,66),GREY,Vector3.UP)
	g.quad(Vector3(-13,-6,-88),Vector3(13,-6,-88),Vector3(15,11,-92),Vector3(-15,11,-92),hull,Vector3.FORWARD)
	g.quad(Vector3(-15,11,-92),Vector3(15,11,-92),Vector3(15,11,66),Vector3(-15,11,66),GREY,Vector3.UP)
	var c:=[Color(.75,.27,.20),Color(.86,.62,.20),Color(.30,.52,.38),Color(.24,.45,.66),Color(.74,.74,.72)]
	for i in 9:
		for x in 3: 
			var n:=2+(i*7+x*3)%3
			box(g,Vector3(-9+9*x,11+1.6*n,-48+12.6*i),Vector3(8.4,3.2*n,11.8),c[(i*3+x*2)%5])
	box(g,Vector3(0,25,-74),Vector3(27,28,16),rooms(PALE))
	box(g,Vector3(0,40,-72),Vector3(31,4,10),glass(Color(.3,.4,.45)))
	g.tube(Vector3(0,36,-84),Vector3(0,50,-84),4,3.4,RED,8)

static func lab(g) -> void:
	g.tube(Vector3.ZERO,Vector3(0,9,0),16,16,PALE,16)
	g.bulb(Vector3(0,9,0),Vector3(16,11,16),Color(.93,.95,.97),14,5)
	box(g,Vector3(24,6,0),Vector3(20,12,18),rooms(Color(.82,.86,.88)))
	g.tube(Vector3(26,12,4),Vector3(26,22,4),.5,.4,STEEL,5)
	g.bulb(Vector3(26,23,5),Vector3(4.6,4.6,1.4),PALE,10,4)

static func hangar(g) -> void:
	for i in 8:
		var a:=PI*i/8.
		var b:=PI*(i+1)/8.
		g.quad(Vector3(cos(a)*30,sin(a)*22,-34),Vector3(cos(b)*30,sin(b)*22,-34),Vector3(cos(b)*30,sin(b)*22,34),Vector3(cos(a)*30,sin(a)*22,34),Color(.50,.56,.52).lightened(.04*(i%2)),Vector3(cos(a),sin(a)+.1,0))
		for s in [-1.,1.]: g.tri(Vector3(cos(a)*30,sin(a)*22,s*34),Vector3(cos(b)*30,sin(b)*22,s*34),Vector3(0,0,s*34),DARK if s>0. else GREY,Vector3(0,0,s))

# The yard where they have been building something: 640 m of scaffold on two sides.
static func scaffold(g) -> void:
	var c:=Color(.80,.42,.20)
	for s in [-1.,1.]:
		for z in [-60.,60.]: box(g,Vector3(s*170,310,z),Vector3(16,620,16),c)
		for k in 7: box(g,Vector3(s*170,60+90*k,0),Vector3(12,10,120),c.darkened(.15))
		for k in 6: g.tube(Vector3(s*170,65+90*k,-60),Vector3(s*170,150+90*k,60),4,4,c.darkened(.1),4)
	box(g,Vector3(0,612,-60),Vector3(356,16,16),c)
	box(g,Vector3(0,8,-20),Vector3(420,16,260),GREY)

static func grove(g) -> void:
	for i in 9:
		var a:=i*2.4
		var at:=Vector3(cos(a),0,sin(a))*(4.+2.6*sqrt(i*3.))
		var tall:=6.5+3.*((i*7)%5)/5.
		g.tube(at,at+Vector3.UP*tall*.5,.5,.35,Color(.34,.26,.18),5)
		g.bulb(at+Vector3.UP*tall*.72,Vector3(4.2,tall*.42,4.2),Color(.22,.38,.17).lightened(.05*(i%3)),7,4,i)

static func debris(g) -> void:
	# Fills a unit box: slabs at all angles with rods sticking out.
	for i in 11:
		var a:=i*2.4
		var at:=Vector3(cos(a),0,sin(a))*.13*sqrt(i*1.)
		var c:=[Color(.52,.51,.49),Color(.44,.43,.42),Color(.60,.57,.53)][i%3] as Color
		var b:=Basis.from_euler(Vector3(.5*sin(i*3.),a,.5*cos(i*5.)))
		var x:=b.x*(.10+.03*(i%3))
		var z:=b.z*(.09+.03*((i+1)%3))
		var top:=at+Vector3.UP*(.75-.055*i)
		g.quad(top-x-z,top+x-z,top+x+z,top-x+z,c,Vector3.UP)
		for s in [-1.,1.]:
			g.quad(top+s*x-z,top+s*x+z,Vector3(top.x,0,top.z)+s*x*1.4+z,Vector3(top.x,0,top.z)+s*x*1.4-z,c.darkened(.18),x*s)
			g.quad(top+s*z-x,top+s*z+x,Vector3(top.x,0,top.z)+s*z*1.4+x,Vector3(top.x,0,top.z)+s*z*1.4-x,c.darkened(.1),z*s)

# --- on wheels, tracks and wings: +z is ahead ----------------------------------------------------------

static func car(g) -> void:
	box(g,Vector3(0,.72,0),Vector3(1.85,.75,4.5),Color(1,1,1))
	box(g,Vector3(0,1.32,-.2),Vector3(1.6,.55,2.4),Color(.12,.15,.18))
	box(g,Vector3(0,.75,2.27),Vector3(1.6,.22,.06),sign_(Color(1,.95,.8)))
	box(g,Vector3(0,.75,-2.27),Vector3(1.6,.22,.06),sign_(Color(.95,.15,.1)))

static func bus(g) -> void:
	box(g,Vector3(0,1.75,0),Vector3(2.5,2.6,11.),Color(1,1,1))
	for s in [-1.,1.]: box(g,Vector3(s*1.27,2.2,0),Vector3(.04,.9,10.),Color(.12,.15,.18))
	box(g,Vector3(0,2.1,5.52),Vector3(2.2,1.2,.05),Color(.12,.15,.18))
	box(g,Vector3(0,.8,5.52),Vector3(2.,.25,.08),sign_(Color(1,.95,.8)))

const OLIVE := Color(.36,.39,.27)

static func tank_hull(g) -> void:
	for s in [-1.,1.]:
		box(g,Vector3(s*2.3,.95,0),Vector3(1.1,1.5,9.6),Color(.15,.15,.14))
		box(g,Vector3(s*2.3,1.8,0),Vector3(1.3,.25,9.9),OLIVE.darkened(.1))
	box(g,Vector3(0,1.35,0),Vector3(3.6,1.3,9.),OLIVE)
	g.quad(Vector3(-1.8,.8,5.2),Vector3(1.8,.8,5.2),Vector3(1.8,2.,3.6),Vector3(-1.8,2.,3.6),OLIVE.lightened(.08),Vector3(0,1,1))

static func tank_turret(g) -> void:
	box(g,Vector3(0,.55,-.3),Vector3(3.3,1.1,4.6),OLIVE.lightened(.06))
	g.quad(Vector3(-1.65,0,2.),Vector3(1.65,0,2.),Vector3(1.2,1.05,1.1),Vector3(-1.2,1.05,1.1),OLIVE.lightened(.12),Vector3(0,1,1))
	g.tube(Vector3(0,.6,1.8),Vector3(0,.75,8.4),.28,.22,OLIVE.darkened(.15),8)
	g.tube(Vector3(0,.74,8.),Vector3(0,.76,8.9),.34,.34,DARK,8)
	box(g,Vector3(.8,1.3,-.6),Vector3(.9,.45,.9),OLIVE.darkened(.1))

static func heli_body(g) -> void:
	var c:=Color(.27,.33,.27)
	g.bulb(Vector3(0,0,2.6),Vector3(1.25,1.45,3.4),c,10,6)
	g.bulb(Vector3(0,.35,4.2),Vector3(.95,.95,1.6),Color(.16,.24,.30),9,5)
	g.tube(Vector3(0,.3,0),Vector3(0,.9,-8.6),.85,.25,c,8)
	box(g,Vector3(0,1.8,-8.4),Vector3(.2,2.6,1.3),c.lightened(.06))
	box(g,Vector3(0,1.2,1.4),Vector3(1.4,1.,3.2),c.darkened(.1))
	for s in [-1.,1.]:
		box(g,Vector3(s*1.9,-.1,1.6),Vector3(2.2,.2,1.1),c.darkened(.1))
		g.tube(Vector3(s*2.6,-.5,.4),Vector3(s*2.6,-.5,3.),.42,.42,DARK,8)
		g.tube(Vector3(s*1.1,-1.9,-.6),Vector3(s*1.1,-1.9,4.4),.12,.12,DARK,5)
	g.tube(Vector3(0,1.6,1.4),Vector3(0,2.4,1.4),.25,.2,DARK,6)

static func heli_rotor(g) -> void:
	for i in 2: 
		var u:=Vector3(1,0,0) if i==0 else Vector3(0,0,1)
		var v:=Vector3(0,0,1) if i==0 else Vector3(1,0,0)
		g.quad(-u*8.2-v*.35,u*8.2-v*.35,u*8.2+v*.35,-u*8.2+v*.35,Color(.12,.12,.12),Vector3.UP)
	g.tube(Vector3(0,-.2,0),Vector3(0,.25,0),.5,.4,DARK,8)

static func jet(g) -> void:
	var c:=Color(.52,.56,.60)
	g.tube(Vector3(0,0,-8),Vector3(0,.1,2),1.25,1.15,c,10)
	g.tube(Vector3(0,.1,2),Vector3(0,-.1,10.5),1.15,.05,c.lightened(.05),10)
	g.bulb(Vector3(0,.9,3.6),Vector3(.62,.62,2.1),Color(.15,.22,.28),8,5)
	for s in [-1.,1.]:
		g.tri(Vector3(s*.8,0,2.8),Vector3(s*7.2,0,-4.6),Vector3(s*.8,0,-6.),c.darkened(.08),Vector3.UP)
		g.tri(Vector3(s*7.2,0,-4.6),Vector3(s*6.8,0,-6.2),Vector3(s*.8,0,-6.),c.darkened(.08),Vector3.UP)
		g.tri(Vector3(s*.6,0,-6.),Vector3(s*3.8,0,-9.),Vector3(s*.6,0,-8.6),c.darkened(.12),Vector3.UP)
		g.quad(Vector3(s*.9,.5,-4.8),Vector3(s*.9,.5,-8.2),Vector3(s*1.7,3.6,-9.),Vector3(s*1.7,3.6,-7.6),c.darkened(.04),Vector3(s,0,0))
		g.tube(Vector3(s*.6,0,-9.2),Vector3(s*.6,0,-8.),.5,.62,sign_(Color(1.,.62,.25)),8)
		g.tube(Vector3(s*4.6,-.4,-4.5),Vector3(s*4.6,-.4,-.8),.22,.16,PALE,6)

static func launcher_hull(g) -> void:
	box(g,Vector3(0,1.4,0),Vector3(3.2,1.,13.),OLIVE)
	box(g,Vector3(0,2.7,5.2),Vector3(3.1,2.4,2.6),OLIVE.lightened(.06))
	box(g,Vector3(0,3.1,6.52),Vector3(2.7,1.,.05),Color(.14,.18,.2))
	for s in [-1.,1.]:
		for z in [-5.,-3.4,-1.8,3.2,5.]: g.tube(Vector3(s*1.3,.75,z),Vector3(s*1.8,.75,z),.75,.75,Color(.12,.12,.12),10)

static func launcher_rack(g) -> void:
	for x in [-1.,1.]:
		for y in [0.,1.7]:
			g.tube(Vector3(x*.85,y,-4.),Vector3(x*.85,y,4.4),.78,.78,OLIVE.darkened(.12),9)
			g.tube(Vector3(x*.85,y,4.2),Vector3(x*.85,y,5.3),.5,.02,Color(.85,.84,.80),8)

static func missile(g) -> void:
	g.tube(Vector3(0,0,-2.6),Vector3(0,0,1.8),.36,.36,PALE,8)
	g.tube(Vector3(0,0,1.8),Vector3(0,0,2.9),.36,.02,RED,8)
	for i in 4:
		var u:=Vector3.UP.rotated(Vector3.BACK,PI*.5*i+.78)
		g.tri(Vector3(0,0,-1.4)+u*.3,Vector3(0,0,-2.6)+u*.3,Vector3(0,0,-2.8)+u*1.2,GREY,u.cross(Vector3.BACK))
	g.bulb(Vector3(0,0,-3.2),Vector3(.4,.4,1.),sign_(Color(1.,.7,.25)),7,4)
