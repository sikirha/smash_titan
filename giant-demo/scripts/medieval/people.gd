extends Node3D
# The townspeople: a few hundred who stroll, stare, scream, run, cower, throw stones
# and seek refuge in the castle, and the garrison among them with spears and bows.
# Light data drawn through crowd_look.gd; whoever is close to the giant also gets a
# Captive, a prop like any fruit, so hands, feet and thrown bodies treat people by
# the same rules as everything else.

const Look := preload("res://scripts/crowd_look.gd")
const Captive := preload("res://scripts/medieval/captive.gd")
const FOLK := 300
const GARRISON := 46
const THINK := 6                # one sixth of the people decide in each tick
const CLOTH := [Color("#7a5a3a"),Color("#5b6b4a"),Color("#8a4b3a"),Color("#4f5e78"),Color("#a08a5a"),Color("#6d4c5e"),Color("#b0a488"),Color("#53463a")]
const STARS := [0.,7.,26.,62.,120.,200.]    # alarm that lights each star

class Person:
	var i := 0
	var at := Vector2.ZERO
	var y := 0.
	var vel := Vector2.ZERO
	var rise := 0.
	var yaw := 0.
	var mood := "calm"           # calm alert flee cower fight fly down out held gone refuge
	var goal := Vector2.ZERO
	var home := Vector2.ZERO
	var t := 0.
	var wait := 0.
	var speed := 0.
	var h := 1.7
	var pace := 1.              # how fast this one walks and runs
	var brave := 0.
	var cloth := Color.WHITE
	var skin := .5
	var hair := .5
	var phase := 0.
	var job := "folk"            # folk, spear, bow
	var prop = null
	var fell_far := false
	var act := 0.                # seconds left of an attack being shown

var stage
var look := Look.new()
var list := []
var rng := RandomNumberGenerator.new()
var turn := 0
var heat := 0.
var stars := 0
var quiet := 0.                 # seconds since the last misdeed
var evacuating := false
var eaten := 0
var trodden := 0
var fallen_guards := 0
var flying := 0
var shown := true
var scream_left := 0.
var ready_ := false
var span := 410.                # nobody runs further out than this

func build() -> void:
	rng.seed=1066
	add_child(look)
	ready_=look.load_assets()
	var variants:=PackedInt32Array()
	for i in FOLK+GARRISON:
		var p:=Person.new()
		p.i=i
		if i>=FOLK: p.job="spear" if i%2 else "bow"
		variants.append(rng.randi()%3 if p.job=="folk" else 3+rng.randi()%2)
		p.h=rng.randf_range(1.56,1.84) if p.job=="folk" else rng.randf_range(1.72,1.9)
		p.pace=rng.randf_range(.85,1.18)
		p.brave=rng.randf()
		p.cloth=_cloth_for(p)
		p.skin=rng.randf()
		p.hair=rng.randf()
		p.phase=rng.randf()
		list.append(p)
	if ready_:
		look.assign(variants)
		look.bake_sprites()

func restart() -> void:
	heat=0.
	stars=0
	quiet=99.
	evacuating=false
	eaten=0
	trodden=0
	fallen_guards=0
	flying=0
	for p in list:
		p.prop=null
		p.mood="calm"
		p.y=0.
		p.vel=Vector2.ZERO
		p.act=0.
		p.speed=0.
		p.fell_far=false
		p.wait=rng.randf_range(0.,6.)
		p.home=_home_for(p)
		p.at=_clear(p.home)
		p.home=p.at
		p.goal=p.at
		p.yaw=rng.randf()*TAU

# Where somebody belongs on a quiet day.
func _home_for(p) -> Vector2:
	var k:=rng.randf()
	if p.job!="folk":
		var post:Vector2=[Vector2(0,-104),Vector2(0,-150),Vector2(-60,0),Vector2(60,0),Vector2(0,66)][p.i%5]
		return post+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(3.,14.)
	if k<.34: return stage.world.ring_point(5.,17.)
	if k<.86: return stage.world.ring_point(20.,84.)
	return [Vector2(0,262),Vector2(128,70),Vector2(-128,48),Vector2(-118,-70),Vector2(150,-60)][p.i%5]+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(6.,20.)

# Something other than strolling keeps this one busy (hauling teams in Egypt).
func _at_work(_p,_dt:float) -> bool:
	return false

func _cloth_for(p) -> Color:
	return CLOTH[rng.randi()%CLOTH.size()] if p.job=="folk" else (Color("#9c2f28") if p.job=="spear" else Color("#3d5a37"))

func _clear(at:Vector2) -> Vector2:
	for t in stage.world.near(at,.6):
		if t.down or t.fall>=0. or t.soft: continue
		var off:Vector2=stage.world.offset(t,at)
		if off.length()<t.r+.45: at+=off.normalized()*(t.r+.45-off.length())
	return at

func alive_count() -> int:
	var n:=0
	for p in list:
		if p.job=="folk" and not p.mood in ["out","gone"]: n+=1
	return n

func up(p) -> bool:
	return p.mood in ["calm","alert","flee","cower","fight"]

# --- alarm ---------------------------------------------------------------------------------

# weight: a stolen apple 1, somebody hurt 3, a house 8.
func misdeed(at:Vector2,weight:float) -> void:
	heat=minf(heat+weight,260.)
	quiet=0.
	scare(at,9.+weight*2.5)

func scare(at:Vector2,reach:float) -> void:
	for p in list:
		if p.mood in ["calm","alert"] and p.at.distance_to(at)<reach: _startle(p,at)
	if scream_left<=0.:
		scream_left=rng.randf_range(1.6,3.2)
		stage.sound.play("scream",Vector3(at.x,1.5,at.y),rng.randf_range(.7,1.2),.7)

func _startle(p,at:Vector2) -> void:
	var tall:float=stage.hero.h
	if p.job!="folk":
		p.mood="fight"
	elif tall<2.7 and p.brave>.72: p.mood="fight"
	elif p.brave<.10: p.mood="cower"
	else: p.mood="flee"
	p.t=0.
	p.wait=rng.randf_range(0.,.35)
	_run_from(p,at)

func _run_from(p,at:Vector2) -> void:
	if evacuating:
		p.goal=_refuge_way(p)
		return
	var away:Vector2=(p.at-at).normalized()
	if away.length()<.1: away=Vector2.from_angle(rng.randf()*TAU)
	p.goal=(p.at+away.rotated(rng.randf_range(-.7,.7))*rng.randf_range(22.,40.)).limit_length(span)

func _refuge_way(p) -> Vector2:
	var gate:Vector2=stage.world.gate_at
	if stage.castle_broken(): return p.at+(p.at-stage.hero.at()).normalized().rotated(rng.randf_range(-.4,.4))*60.
	# Down the road and in, not through the walls.
	if p.at.y>gate.y+6. and absf(p.at.x-gate.x)>7.: return Vector2(gate.x+rng.randf_range(-4.,4.),maxf(gate.y+10.,minf(p.at.y-14.,gate.y+57.)))
	return gate+Vector2(rng.randf_range(-3.,3.),6. if p.at.y>gate.y+9. else -12.)

func evacuate() -> void:
	if evacuating: return
	evacuating=true
	for p in list:
		if p.job=="folk" and up(p):
			p.mood="flee"
			p.wait=rng.randf_range(0.,2.5)
			p.goal=_refuge_way(p)

# The castle is open: whoever hid there comes running out.
func break_out() -> void:
	for p in list:
		if p.mood!="refuge": continue
		p.mood="flee"
		p.at=stage.world.refuge+Vector2(rng.randf_range(-24.,24.),rng.randf_range(4.,26.))
		p.y=0.
		p.goal=p.at+(p.at-stage.hero.at()).normalized().rotated(rng.randf_range(-1.,1.))*70.
		p.wait=rng.randf_range(0.,1.5)

func _step_alarm(dt:float) -> void:
	quiet+=dt
	scream_left-=dt
	if quiet>14.: heat=maxf(0.,heat-dt*(1.2 if stage.hero.h<4. else .5))
	var h:float=stage.hero.h
	var most:=5 if h>12. else (4 if h>6. else (3 if h>3. else 2))
	var least:int=stage.least_alarm()
	var now:=0
	for i in STARS.size():
		if heat>=STARS[i]: now=i
	now=clampi(now,least,maxi(least,most))
	if now>stars: stage.alarm(now)
	stars=now
	if h>=9. and not evacuating and not stage.castle_broken():
		evacuate()
		stage.evacuation()

# The giant is down: they think it is over, and lower their weapons for a while.
func stand_down() -> void:
	heat*=.4
	for p in list: if p.job!="folk": p.wait=20.

# --- being hit ------------------------------------------------------------------------------

# A blow, a stamp, a thrown body or a stone lands at `at`. True when it met somebody.
func struck(at:Vector3,r:float,power:float,dir:Vector2,who) -> bool:
	var flat:=Vector2(at.x,at.z)
	var any:=false
	var mine:bool=who!=null and who==stage.hero
	if who!=null and not mine and who.has_method("person"): return false
	var size:float=who.h if who!=null else maxf(2.,r*3.)
	for p in list:
		if p.mood in ["out","gone","held","fly","refuge"]: continue
		var off:Vector2=p.at-flat
		if absf(off.x)>r+.4 or absf(off.y)>r+.4 or off.length()>r+.4 or at.y-r>p.h: continue
		any=true
		var way:Vector2=(off.normalized()+dir*1.2).normalized() if off.length()>.05 else dir
		if way.length()<.1: way=Vector2.from_angle(rng.randf()*TAU)
		knock(p,way,size,mine,clampf(power,.3,2.))
	return any

# Small giants only shove; from 2.5 m on people fly.
func knock(p,way:Vector2,size:float,mine:bool,force:=1.) -> void:
	if not (up(p) or p.mood=="down"): return
	var lift:=clampf((size-1.4)/1.6,.35,1.)
	p.mood="fly"
	p.t=0.
	p.vel=way*(2.6+1.25*pow(size,.72))*lerpf(.7,1.2,force*.5)*lift
	p.rise=(1.8+.85*pow(size,.72))*lift
	p.fell_far=size>2.4 or p.fell_far
	if mine:
		misdeed(p.at,3. if p.job=="folk" else 5.)
		if p.fell_far: _count(p)
		stage.sound.play("smack",Vector3(p.at.x,1.,p.at.y),.7,.6)

func _count(p) -> void:
	flying+=1
	if p.job!="folk": fallen_guards+=1

# --- each tick ---------------------------------------------------------------------------------

func step(dt:float) -> void:
	if not visible: return
	_step_alarm(dt)
	turn=(turn+1)%THINK
	var hero=stage.hero
	var here:Vector2=hero.at()
	var h:float=hero.h
	_under_foot(hero)
	for p in list:
		match p.mood:
			"gone","out","refuge","held": 
				p.t+=dt
				continue
			"fly":
				_fly(p,dt)
				continue
			"down":
				p.t+=dt
				if p.fell_far:
					if p.t>1.: p.mood="out"
				elif p.t>2.4:
					p.mood="flee"
					p.t=0.
					_run_from(p,here)
				continue
		if _at_work(p,dt): continue
		p.t+=dt
		p.act=maxf(0.,p.act-dt)
		if p.i%THINK==turn: _think(p,here,h,dt*THINK)
		_walk(p,dt)
	_reachable(hero)

func _fly(p,dt:float) -> void:
	p.t+=dt
	p.rise-=9.8*dt
	p.at+=p.vel*dt
	p.y+=p.rise*dt
	if p.y>0.: return
	p.y=0.
	p.at=_clear(p.at.limit_length(span))
	if p.rise<-3.:
		p.rise*=-.25
		p.vel*=.5
		p.y=.01
		return
	p.mood="down"
	p.t=0.
	p.vel=Vector2.ZERO

func _think(p,here:Vector2,h:float,dt:float) -> void:
	var d:float=p.at.distance_to(here)
	p.at=_clear(p.at)
	match p.mood:
		"calm":
			if stars>=1 and d<6.+7.*h or h>3. and d<5.*h:
				_startle(p,here)
				return
			if p.job!="folk" and stars>=1 and d<70.:
				p.mood="fight"
				return
			if d<7. and h>1.5 and h<=3. and rng.randf()<.10:
				p.mood="alert"
				p.t=0.
				return
			p.wait-=dt
			if p.wait>0.: 
				p.goal=p.at
				return
			if p.at.distance_to(p.goal)<.6:
				p.wait=rng.randf_range(1.5,9.)
				p.goal=(p.home if rng.randf()<.7 else Vector2.ZERO)+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(2.,13.)
				if p.goal.length()<3.: p.goal=p.goal.normalized()*4.
				p.t=0.
			elif p.t>16.: p.goal=p.at
		"alert":
			# Stares at the odd stranger, then goes on with the day.
			p.goal=p.at
			p.yaw=lerp_angle(p.yaw,atan2(here.x-p.at.x,here.y-p.at.y),.3)
			if stars>=1: _startle(p,here)
			elif p.t>3.5:
				p.mood="calm"
				p.t=0.
		"flee":
			if evacuating:
				var gate:Vector2=stage.world.gate_at
				if not stage.castle_broken() and p.at.y<gate.y+2. and p.at.y>gate.y-30. and absf(p.at.x-gate.x)<12.:
					p.mood="refuge"
					return
				if p.at.distance_to(p.goal)<4. or p.t>9.:
					p.goal=_refuge_way(p)
					p.t=0.
				return
			if p.at.distance_to(p.goal)<2. or p.t>7.:
				p.t=0.
				if d<16.+6.*h and stars>0: _run_from(p,here)
				elif quiet>10. or d>90.:
					p.mood="calm"
					p.goal=p.at
					p.wait=3.
				else: _run_from(p,here)
			elif d<3.*h and rng.randf()<.3: _run_from(p,here)
		"cower":
			p.goal=p.at
			if p.t>7. and d>8.:
				p.mood="flee"
				_run_from(p,here)
			elif h>4. and p.t>2.:
				p.mood="flee"
				_run_from(p,here)
		"fight": _fight(p,here,h,d,dt)

func _fight(p,here:Vector2,h:float,d:float,dt:float) -> void:
	if stars==0 or d>120.:
		p.mood="calm"
		p.goal=p.home
		return
	if p.job=="folk" and (h>2.8 or p.t>26.):
		p.mood="flee"
		_run_from(p,here)
		return
	var near:float={"folk":6.,"spear":10.,"bow":24.}[p.job]
	var way:Vector2=(p.at-here).normalized()
	if d>near*1.7+h: p.goal=here+way*(near+h*.6)
	elif d<near*.55+h*.5: p.goal=p.at+way*8.
	else:
		p.goal=p.at
		p.yaw=lerp_angle(p.yaw,atan2(here.x-p.at.x,here.y-p.at.y),.5)
	p.wait-=dt
	if p.wait>0. or d>near*1.9+h*2. or not stage.hero.alive() or stage.scene!="": return
	# Archers and spearmen take their turns: fewer at a time on a small giant.
	p.wait=rng.randf_range(2.4,4.4)*(2.2 if h<3. else 1.)*stage.patience()
	p.act=.7
	var from:=Vector3(p.at.x,1.5,p.at.y)
	var aim:Vector3=stage.hero.chest_point()+Vector3(rng.randf_range(-.5,.5),rng.randf_range(-.4,.3),rng.randf_range(-.5,.5))*.35*h
	match p.job:
		"folk": stage.world.loose_arrow(from,aim,13.,.5,.35)
		"spear": stage.world.loose_arrow(from,aim,19.,1.5,1.9)
		"bow": stage.world.loose_arrow(from,aim,36.,.8,.9)

func _walk(p,dt:float) -> void:
	var to:Vector2=p.goal-p.at
	var top:float={"calm":1.25,"alert":1.,"flee":4.9,"refuge":4.4,"cower":0.,"fight":3.3}[p.mood]*p.pace
	if p.wait>0. and p.mood=="flee":
		p.wait-=dt
		top=0.
	var want:=top if to.length()>.5 else 0.
	p.speed=move_toward(p.speed,want,dt*9.)
	if p.speed<.05:
		p.phase+=dt*.4
		return
	var dir:Vector2=to.normalized()
	# Round the corner of whatever is in the way.
	if p.i%THINK==turn:
		var ahead:Vector2=p.at+dir*1.1
		for t in stage.world.near(ahead,.4):
			if t.down or t.fall>=0. or t.soft: continue
			var off:Vector2=stage.world.offset(t,ahead)
			if off.length()>t.r+.5: continue
			var side:Vector2=stage.world.offset(t,p.at).orthogonal().normalized()
			p.vel=side*(1. if side.dot(dir)>=0. else -1.)
			p.fell_far=false
			break
	p.vel=p.vel.move_toward(Vector2.ZERO,dt*1.1)
	dir=(dir+p.vel*1.6).normalized()
	p.at+=dir*p.speed*dt
	p.yaw=lerp_angle(p.yaw,atan2(dir.x,dir.y),1.-exp(-9.*dt))
	p.phase+=dt*p.speed/look_stride(p.speed)

func look_stride(speed:float) -> float:
	return 1.35 if speed<2. else (2.2 if speed<4. else 3.1)

# Feet of a giant among people: from 3 m on nobody stays standing under them.
func _under_foot(hero) -> void:
	var h:float=hero.h
	if h<1.5 or not hero.alive(): return
	var fast:float=hero.vel.length()
	if h<3.:
		# Shouldered aside by someone about as big.
		if fast<1.8: return
		for p in list:
			if up(p) and p.at.distance_to(hero.at())<hero.radius()+.45 and fast>2.6: knock(p,(p.at-hero.at()).normalized(),h*.8,true,.4)
		return
	if not hero.on_feet(): return
	for side in ["foot_l","foot_r"]:
		var q:Vector3=hero.rig.point(side)
		if q.y-hero.position.y>.13*h: continue
		var flat:=Vector2(q.x,q.z)
		var r:=.07*h+.25
		for p in list:
			if absf(p.at.x-flat.x)>r or absf(p.at.y-flat.y)>r or not (up(p) or p.mood=="down"): continue
			if h>7.:
				p.mood="out"
				p.t=0.
				trodden+=1
				if p.job!="folk": fallen_guards+=1
				misdeed(p.at,2.)
				stage.world.dust(Vector3(p.at.x,.2,p.at.y),.8)
			elif fast>.5: knock(p,(p.at-hero.at()).normalized(),h,true,.8)

# Whoever could be taken hold of right now has a prop in the match.
func _reachable(hero) -> void:
	var h:float=hero.h
	var reach:=1.25*h+.8 if h<5. else .9*h
	var most:=8 if h<5. else 16
	var n:=0
	for p in list:
		if p.prop!=null:
			if not is_instance_valid(p.prop) or p.prop.gone:
				p.prop=null
				if p.mood=="held":
					p.mood="gone"
					eaten+=1
			else:
				n+=1
				if p.mood!="held" and (p.at.distance_to(hero.at())>reach*1.15 or not (up(p) or p.mood=="down")):
					p.prop.gone=true
					p.prop.hide()
					p.prop.queue_free()
					stage.game.props.erase(p.prop)
					p.prop=null
	if n>=most or not hero.alive(): return
	for p in list:
		if p.prop!=null or not (up(p) or p.mood=="down"): continue
		if p.at.distance_to(hero.at())>reach: continue
		var c:=Captive.new()
		c.people=self
		c.who=p
		c.stage=stage
		c.dress(hero)
		add_child(c)
		stage.game.add_prop(c)
		p.prop=c
		n+=1
		if n>=most: return

# --- drawing ----------------------------------------------------------------------------------------

func _process(_dt:float) -> void:
	if not ready_ or not visible or stage==null or stage.camera==null or stage.hero==null: return
	draw(stage.camera)

func draw(camera:Camera3D) -> void:
	look.begin_frame(camera)
	look.begin_gear()
	for p in list:
		if p.mood in ["gone","refuge"]: continue
		if p.mood=="out" and p.t>40.: continue
		var anim:="idle"
		var phase:float=p.phase
		var at:=Vector3(p.at.x,p.y,p.at.y)
		var b:=Basis(Vector3.UP,p.yaw)
		match p.mood:
			"fly":
				anim="hit"
				phase=fposmod(p.t*2.,1.)
				b=b*Basis(Vector3.RIGHT,p.t*7.)
				at.y+=.5
			"down","out":
				anim="death"
				phase=1.
				if p.mood=="out" and p.t>34.: at.y-=(p.t-34.)*.12
			"held":
				anim="sprint"
				phase=fposmod(p.t*2.6,1.)
				if p.prop!=null and is_instance_valid(p.prop):
					b=p.prop.global_transform.basis.orthonormalized()*Basis(Vector3.FORWARD,.3*sin(p.t*9.))
					at=p.prop.global_position-b.y*p.h*.5
			"cower": anim="cower"
			_:
				if p.act>0. and p.speed<.4:
					anim="shoot" if p.job=="bow" else "attack"
					phase=1.-p.act/.7
				elif p.speed>3.8: anim="sprint"
				elif p.speed>2.: anim="jog"
				elif p.speed>.12: anim="walk"
		var placed:Transform3D=look.show_person(p.i,Transform3D(b,at),p.h,anim,phase,p.cloth,p.skin,p.hair)
		if p.job=="folk" or placed.basis.x.length_squared()<.0001: continue
		_gear(p,placed,look.frames_for(anim,phase))
	look.end_frame()
	look.end_gear()

func _gear(p,placed:Transform3D,fr:Vector3) -> void:
	var up_:Vector3=placed.basis.y.normalized()
	var head:Vector3=placed.origin+placed.basis.y*float(look.info[look.by_name[Look.VARIANTS[look.variant_of[p.i]]]].height)*.93
	look.add_gear("helm",Transform3D(Basis(placed.basis.x.normalized(),up_,placed.basis.z.normalized()).scaled(Vector3(.27,.22,.29)),head-up_*.035),Color("#8d9298"))
	var hand:Transform3D=placed*look.hand(p.i,int(fr.x),1 if p.job=="bow" else 0)
	if p.job=="spear":
		var way:Vector3=(up_*.9+placed.basis.z.normalized()*.35).normalized()
		var side:Vector3=way.cross(placed.basis.z.normalized()).normalized()
		var b:=Basis(side,way,side.cross(way))
		look.add_gear("shaft",Transform3D(b.scaled_local(Vector3(.035,2.2,.035)),hand.origin+way*.35),Color("#7a5a38"))
		look.add_gear("tip",Transform3D(b.scaled_local(Vector3(.09,.26,.09)),hand.origin+way*1.56),Color("#c2c7cc"))
	else:
		look.add_gear("bow",Transform3D(Basis(placed.basis.x.normalized(),up_,placed.basis.z.normalized()).scaled(Vector3(1.,1.35,1.)),hand.origin),Color("#7a5a38"))
