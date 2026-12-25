extends Node3D
# Everything that happens between fighters: hits, shoves, catches, falls on top of
# others, climbing contacts, thrown things and skills. The world is reached only
# through `world` (see README.md), so any era can host a fight.

const Moves := preload("res://scripts/brawl/brawl_moves.gd")
const Brawler := preload("res://scripts/brawl/brawler.gd")

const STRIKING := ["punch","kick","dive","slide","arm","charge"]

signal happened(kind:String, who, at:Vector3, force:float)
signal worded(who, text:String, tone:String)

var fighters := []
var props := []
var world                       # ground(), limit(), solids, smash()
var bumped := {}                # runner -> time of its last shoulder charge
var stomp_marks := []           # telegraphed ground stomps: {at, r, left, total}
var clock := 0.
var full := false               # weight is life, and the moves of the first duel; Jurassic has not moved over yet
var log_hits := false
var tally := {}
var last_blow := {}             # details of the blow being announced through `happened`

func add_fighter(f) -> void:
	f.arena=self
	fighters.append(f)

func add_prop(p) -> void:
	p.arena=self
	props.append(p)

func step(dt:float) -> void:
	clock+=dt
	for f in fighters: f.tick(dt)
	for p in props: p.tick(dt)
	if full: _shed_flesh()
	for p in props:
		if p.gone and p.scrap(): p.queue_free()
	props=props.filter(func(p): return not p.gone)
	_separate()
	_walls(dt)
	for m in stomp_marks: m.left-=dt
	stomp_marks=stomp_marks.filter(func(m): return m.left>0.)
	# Big bodies first: a climber sits on the pose its giant has this very tick.
	var order:=fighters.duplicate()
	order.sort_custom(func(a,b): return a.h>b.h)
	# A swung body is placed by the turn alone, and the hands then close on it.
	order=order.filter(_swung)+order.filter(func(f): return not _swung(f))
	for f in order:
		if f.climb_on!=null: f.stick_to_body()
		if f.holder!=null: f.place_in_hands()
		if f.rig!=null: f.rig.sync(f,dt)
	_touches()
	if full:
		_limbs(dt)
		_crush()
		_pounce_on_fallen()
	for p in props: p.follow()

func _swung(f) -> bool:
	return f.holder!=null and f.holder.spin>0.

# Flesh knocked off a body lies about for anyone to take in.
func _shed_flesh() -> void:
	if world==null or not world.has_method("spawn_flesh"): return
	for f in fighters:
		if f.shed<4. or f.shed<9. and f.freeze>0.: continue
		var weight:float=.5*minf(f.shed,18.)*(1.-Moves.FLESH_FLOOR)*f.prime/f.max_hp
		f.shed=0.
		var from:Vector3=f.blow.get("point",f.chest_point())
		if from.distance_to(f.chest_point())>.8*f.h: from=f.chest_point()
		var dir:Vector2=f.blow.get("dir",-f.facing)
		world.spawn_flesh(from,weight,dir,f)

func ground(at:Vector3) -> float:
	return world.ground(at) if world!=null else 0.

# What the feet of a giant come down on: the ground, or a rock it has jumped onto.
func floor_under(f) -> float:
	var low:=ground(f.position)
	return maxf(low,world.perch(f)) if perches(f) else low

func perches(f) -> bool:
	return full and world!=null and world.has_method("perch") and world.ledges and not f.has_method("guards")

func word(who,text:String,tone:="plain") -> void:
	worded.emit(who,text,tone)

func note(kind:String,who,force:=1.,at=null) -> void:
	tally[kind]=tally.get(kind,0)+1
	happened.emit(kind,who,at if at!=null else who.position+Vector3.UP*who.h*.5,force)

func foes(of) -> Array:
	return fighters.filter(func(f): return f!=of and f.team!=of.team and f.alive())

func others(of) -> Array:
	return fighters.filter(func(f): return f!=of)

# --- who is in reach ------------------------------------------------------------------------

# Closest part of `target` to `who`: the trunk of an equal, a leg of a giant.
func nearest_skin(who,target) -> Dictionary:
	var best:={}
	var from:Vector2=who.at()
	if target.h>who.h*Moves.CLIMB_RATIO and not target.lying() and target.rig!=null:
		for side in target.feet():
			var p:Vector3=target.rig.point(side)
			var flat:=Vector2(p.x,p.z)
			var gap:float=from.distance_to(flat)-.05*target.h-who.radius()
			if best.is_empty() or gap<best.gap: best={"gap":gap,"planar":flat,"part":side}
	elif target.lying():
		# Lying bodies are a line on the ground.
		var a:Vector2=target.lying_line()[0]
		var b:Vector2=target.lying_line()[1]
		var p:=Geometry2D.get_closest_point_to_segment(from,a,b)
		best={"gap":from.distance_to(p)-.10*target.h-who.radius(),"planar":p,"part":"head" if p.distance_to(b)<.2*target.h else "body"}
	else:
		var c:Vector2=target.core(from)
		best={"gap":from.distance_to(c)-target.radius()-who.radius(),"planar":c,"part":"body"}
	return best

func aimed_at(who,dir:Vector2,reach:float):
	var best=null
	var score:=INF
	for f in foes(who):
		if f.state=="held" and f.holder!=who: pass
		if f.climb_on==who: continue
		var skin:=nearest_skin(who,f)
		if skin.gap>reach*who.h: continue
		var off:float=absf(dir.angle_to(skin.planar-who.at()))
		# Something right next to the body counts from any side.
		if off>(1.05 if skin.gap>.25*who.h else 1.9): continue
		var s:float=maxf(0.,skin.gap)/who.h+off*.9
		if s<score:
			score=s
			best=f
	return best

# Whom a giant's blow is for. Right next to the body every side counts, a step or two
# away a wide arc about the cursor, further off only where the cursor points. Of
# several, the one the cursor is nearest to.
const CLOSE := .45
const STEPS := 1.2

func pick_target(who,aim:Vector2,reach:float):
	var cursor:=Vector2(who.intent.aim.x,who.intent.aim.z)
	# The cursor on a fruit or a log within reach means just that.
	for p in props:
		if p.held_by!=null or p.gone or p.loose() or p.r<.16*who.h: continue
		var at:=Vector2(p.position.x,p.position.z)
		if at.distance_to(cursor)<p.r+.05*who.h and at.distance_to(who.at())<p.r+.75*who.h: return aimed_at(who,aim,reach)
	var best=null
	var score:=INF
	for f in foes(who):
		if f.climb_on==who or f.state in ["held","thrown"]: continue
		var skin:=nearest_skin(who,f)
		var gap:float=maxf(0.,skin.gap)/who.h
		if gap>reach: continue
		var off:float=absf(aim.angle_to(skin.planar-who.at()))
		if gap>CLOSE and off>(1.5 if gap<STEPS else 1.05): continue
		var s:float=off+.6*gap+.2*minf(4.,cursor.distance_to(skin.planar)/who.h)
		if f.lying(): s+=.5
		if s<score:
			score=s
			best=f
	return best

func downed_near(who,within:=.60):
	for f in foes(who):
		if not f.lying() or f.h>who.h*Moves.CLIMB_RATIO: continue
		if nearest_skin(who,f).gap<within*who.h: return f
	return null

# What R would take hold of right now, or nothing. The cursor decides between several.
func grab_choice(who) -> Dictionary:
	var best:={}
	var score:=INF
	var aim:Vector2=who.aim_dir()
	var cursor:=Vector2(who.intent.aim.x,who.intent.aim.z)
	for f in foes(who):
		if f.state in ["held","climb","thrown","ko","fall","leap"] or f.grace>0.: continue
		if f.has_method("guards") and f.state!="down":
			if not f.on_feet(): continue
			var part:=_beast_part(who,f)
			if not part.is_empty() and part.score<score:
				score=part.score
				best=part
			continue
		var skin:=nearest_skin(who,f)
		var gap:float=maxf(0.,skin.gap)/who.h
		var to:Vector2=skin.planar-who.at()
		var off:float=absf(aim.angle_to(to)) if to.length()>.05*who.h else 0.
		var found:={}
		if f.h>who.h*Moves.CLIMB_RATIO:
			if gap>2.2 or f.lying() or f.state=="rise" or f.rig==null: continue
			found={"kind":"climb","who":f,"part":climb_pick(who,f)}
		elif f.state=="down":
			if gap>1.5 or f.pinned_by!=null or f.h*2.2<who.h: continue
			found={"kind":"mount","who":f}
		else:
			if gap>.62 or off>1.5 and gap>.25 or f.lift>.35*f.h: continue
			found={"kind":"take","who":f,"dir":to.normalized() if to.length()>.05*who.h else aim}
		var s:float=gap+.5*off+.25*minf(4.,cursor.distance_to(skin.planar)/who.h)
		if s<score:
			score=s
			best=found
	for p in props:
		if p.held_by!=null or p.loose() or p.mass>who.mass*1.3: continue
		var to:Vector2=Vector2(p.position.x,p.position.z)-who.at()
		var gap:float=maxf(0.,to.length()-p.r-who.radius())/who.h
		var off:float=absf(aim.angle_to(to))
		if gap>.60 or off>1.6 and gap>.2: continue
		var s:float=gap+.5*off+.25*minf(4.,cursor.distance_to(Vector2(p.position.x,p.position.z))/who.h)+.1
		if s<score:
			score=s
			best={"kind":"take","who":p,"dir":to.normalized() if to.length()>.05*who.h else aim}
	return best

# Animals are taken by the part under the cursor. A tail goes into the hands, small
# ones are picked up, and from the own size on the giant jumps onto leg, back or neck.
func _beast_part(who,f) -> Dictionary:
	var skin:=nearest_skin(who,f)
	var to:Vector2=skin.planar-who.at()
	var gap:float=maxf(0.,skin.gap)/who.h
	var off:float=absf(who.aim_dir().angle_to(to)) if to.length()>.05*who.h else 0.
	var tip:Vector3=f.rig.point("tail_grip")
	var tail_to:Vector2=Vector2(tip.x,tip.z)-who.at()
	var tail_gap:float=maxf(0.,tail_to.length()-who.radius())/who.h
	var big:bool=f.h>who.h*Moves.CLIMB_RATIO
	if minf(gap,tail_gap)>(2.2 if big else 1.4): return {}
	var cursor:=Vector2(who.intent.aim.x,who.intent.aim.z)
	var score:float=minf(gap,tail_gap)+.4*off+.25*minf(4.,cursor.distance_to(skin.planar)/who.h)
	var part:=climb_pick(who,f)
	var tail:bool=part.leg==3. and part.s<.42 if part.pointed else tail_gap<.75 and f.facing.dot(who.at()-f.at())<-.2*f.h
	if tail and not big and not f.body.get("light",false):
		if tail_gap>.75 or tip.y>who.position.y+1.2*who.h: return {}
		return {"kind":"take","who":f,"part":"tail","dir":tail_to.normalized(),"score":score}
	if _head_open(who,f) and gap<.62 and (not part.pointed or part.s>.55 or part.leg!=3. and part.s>.47):
		return {"kind":"take","who":f,"part":"head","dir":(f.head_ground()-who.at()).normalized(),"score":score}
	if f.h<.8*who.h or f.body.get("light",false) and f.h<1.7*who.h:
		if gap>.62 or off>1.5 and gap>.25 or f.lift>.35*f.h: return {}
		return {"kind":"take","who":f,"part":"body","dir":to.normalized() if to.length()>.05*who.h else who.aim_dir(),"score":score}
	if not part.pointed and not big:
		# Pointing past it: the flank next to the hands.
		part=f.rig.closest_climb(who.position+Vector3.UP*who.h*.8,.56)
		part.s=.56
	return {"kind":"climb","who":f,"part":part,"score":score}

# An animal that has just bitten past, or that is fighting for its balance, can be
# taken by the head from the front.
func _head_open(who,f) -> bool:
	if f.h>1.7*who.h or f.mass>2.6*who.mass or f.body.get("light",false) or f.body.get("huge",false) or f.lift>.2*f.h: return false
	if f.guards(who) or f.facing.dot((who.at()-f.at()).normalized())<.35: return false
	return f.state in ["hurt","teeter","punch"] or f.tilt.length()>.35 or f.h<.8*who.h

# The part of a giant under the cursor, no higher than the jump carries.
func climb_pick(who,big) -> Dictionary:
	var ray:Vector3=who.intent.ray
	var from:Vector3=who.intent.ray_from
	var leg:=1.
	var s:=.10
	var near:=INF
	if ray!=Vector3.ZERO:
		for side in (big.rig.routes() if big.rig.has_method("routes") else [-1.,1.]):
			for k in 33:
				var at_s:float=lerpf(.04,1.,k/32.)
				# Every way up ends in the same back and neck.
				if side!=1. and at_s>.47: break
				var core:Vector3=big.rig._spine_at(side,at_s)
				var d:float=core.distance_to(from+ray*maxf(0.,(core-from).dot(ray)))-big.rig.climb_radius(at_s,side)
				if d<near:
					near=d
					leg=side
					s=at_s
	if near>.22*big.h:
		# Not pointed at the body: whatever is closest to the hands.
		var spot:Dictionary=big.rig.closest_climb(who.position+Vector3.UP*who.h*.5,.10)
		return {"leg":spot.leg,"s":.10,"phi":spot.phi,"pointed":false}
	var top:float=who.position.y+who.h*(1.+1.6*who.spring())
	while s>.06 and big.rig._spine_at(leg,s).y>top: s-=.02
	var phi:=0.
	var best:=INF
	for k in 16:
		var a:=TAU*k/16.-PI
		var p:Vector3=big.rig.climb_point(leg,s,a).pos
		var d:float=p.distance_to(who.position+Vector3.UP*(p.y-who.position.y))
		if d<best:
			best=d
			phi=a
	return {"leg":leg,"s":s,"phi":phi,"pointed":true}

# Can `who` hurt `f` right now? 0 green: overpowers it, 1 yellow: even, 2 red: no match.
func threat_band(who,f) -> int:
	if f.lying() or f.state in ["hurt","teeter","rise","held","fall"]: return 0
	var drive_a:float=1.+who.zeal()
	var drive_b:float=1.+f.zeal()
	var ratio:float=pow(who.mass/f.mass,.48)*drive_a/drive_b
	var to:Vector2=(f.at()-who.at()).normalized()
	ratio*=1.+.5*maxf(0.,f.facing.dot(to))
	return 0 if ratio>=1.24 else (2 if ratio<=.68 else 1)

func head_down(a,b) -> bool:
	if not b.lying() or b.h<a.h*Moves.CLIMB_RATIO: return false
	return a.at().distance_to(b.head_ground())<.13*b.h+.6*a.h

func small_target(who):
	var best=null
	for f in foes(who):
		if f.h*2.2>who.h or f.climb_on!=null or f.state=="held": continue
		var d:float=f.at().distance_to(who.at())
		if d<.75*who.h and (best==null or d<best.at().distance_to(who.at())): best=f
	return best

# --- one hit ----------------------------------------------------------------------------------

func strength(a,b,limb:String) -> float:
	return clampf(sqrt(a.mass*a.limb_share(limb)/b.mass),.05,2.6)

# Applies a move to a body. Returns "hit", "blocked" or "none".
func strike(a,b,d:Dictionary,dir:Vector2,scale_:=1.,height:=-1.,touch:={}) -> String:
	if b.grace>0.: return "none"
	if b.state=="grab" and b.t<Moves.GRAB.until and a.has_method("head_taken") and a.state=="charge" and a.head_taken(b): return "none"
	if b.state in ["held","win"] and b.holder!=a and b.holder!=null: return "none"
	if b.state=="rise" and d.get("limb","")!="lower": scale_*=.5
	var ratio:=strength(a,b,d.limb)
	var level:float=height if height>=0. else d.at
	# A small attacker only reaches the shins of a giant.
	if height<0. and b.on_feet(): level=clampf((a.position.y+d.at*a.h-b.position.y)/b.h,.02,1.)
	var low:=level<.40
	var power:float=d.power*ratio*scale_
	var damage:float=d.damage*clampf(pow(ratio,1.2),.12,3.)*scale_
	var knock:float=d.knock*ratio*scale_
	var word_:=""
	# The payoff for toppling a giant: its head is within reach, and it hurts.
	if head_down(a,b) and d.limb!="all":
		damage=maxf(damage,d.damage*.85*scale_)
		word_="급소!"
	if a.counter>0.:
		power*=1.45
		damage*=1.4
		a.counter=0.
		word_="반격!"
	# Braced feet stop charges and soften fists, but a shove or a catch goes through.
	if b.bracing() and b.facing.dot(-dir)>-.2:
		if d.get("breaks",false):
			power*=1.35
			word_="버티기 무너뜨림!"
			b.enter("hurt")
			b.stun=.3
		elif d.get("blockable",false) and ratio<2.:
			b.unbalance(dir*power*.12)
			b.counter=1.2
			b.say("막았다!","good")
			note("block",b)
			a.vel=-dir*.7*a.h*a.tempo
			a.lie_down(-dir,.95)
			return "blocked"
		else:
			power*=.30
			damage*=.30
			knock*=.25
			word_="막힘"
			if full and d.limb=="lower" and ratio<2. and b.state=="brace" and a.state=="kick":
				# A blocked kick hurts the shin that threw it.
				a.enter("hurt")
				a.stun=.42
				a.unbalance(-dir*1.5)
				a.hurt_by(b,2.5,Vector2.ZERO)
	# Reaching for a shove or a grab leaves the body open.
	elif b.state in ["push","grab","pluck","cast","windup","kick"] and b.t<.45 and d.limb!="all" or (b.state=="lock"):
		power*=1.4
		damage*=1.3
		word_="끊었다!"
	# Leaning into a run and struck from behind: the lean carries on.
	if b.state in ["move","slide"] and b.pace()>1.2 and b.vel.normalized().dot(dir)>.5: power*=1.4
	var u:float=clampf(b.upper_share,.2,.8)
	var kick:Vector2
	if low:
		# Legs cut from under: a heavy top on light legs goes over far more easily.
		power*=pow(u/(1.-u),.9)
		kick=(-dir if d==Moves.TABLE.slide and b.h<a.h*Moves.CLIMB_RATIO else dir)*power
		if b.h>a.h*Moves.CLIMB_RATIO: b.leg_wear=minf(1.,b.leg_wear+.05*d.power/1.5)
	else:
		power*=pow(u/.5,.5)*lerpf(.75,1.12,clampf(level,0.,1.))
		kick=dir*power
	# A swinging blow turns the target aside instead of straight back.
	if touch.has("point") and d.has("side"): kick=kick.rotated(d.side)
	var tackled:bool=d==Moves.TABLE.slide and full and b.on_feet() and b.harden<=0. and b.grace<=0. and not b.bracing()
	if tackled:
		kick*=lerpf(.6,1.,minf(1.,a.rush*2.))
		# How far the run carries: the taller the target, the more energy it takes.
		var share:float=tackle_limit(a.rush)*a.h/b.h
		tackled=share>=1.
		if not tackled and b.h>a.h*1.15: kick=kick.normalized()*maxf(kick.length(),3.5*clampf(1.5*share,0.,1.))
	b.unbalance(kick)
	b.mark_blow(a)
	var hard:bool=full and HEAVY.has(a.move_name if d!=Moves.TABLE.shoulder else "shoulder") and not a.has_method("guards")
	b.vel+=dir*knock*(1.35 if hard and not b.bracing() else 1.)*b.h*b.tempo
	# Light bodies bounce off heavy ones.
	if ratio<.7 and d.limb!="all": a.vel-=dir*(.9*(1.-ratio))*a.h*a.tempo
	if hard and a.state!="dive" and not b.lying():
		# Equals push each other apart; a much heavier body does not give at all.
		if ratio<1.3: a.vel-=dir*.35*(1.3-ratio)*a.h*a.tempo
		if ratio<.62: a.unbalance(-dir*1.6*(1.-ratio))
	if full and power>2. and b.on_feet() and not b.bracing():
		b.flung=.6
		b.flung_by=a
	if touch.get("part","")=="head": damage*=1.2
	# Legs taken away from someone busy with something else: straight down.
	var floored:bool=d==Moves.TABLE.trip and ratio>.7 and b.state in ["hurt","teeter","punch","kick","push","grab"] and b.harden<=0.
	var stop:=clampf(.035+.024*power,.03,.15)
	# The one that is hit stands still longer than the one that hits.
	a.freeze=maxf(a.freeze,stop*(.75 if full else 1.))
	b.freeze=maxf(b.freeze,minf(.16 if b.team==0 else .22,stop*lerpf(1.2,1.6,clampf(power/5.,0.,1.))) if full else stop)
	if b.state in ["move","brace","hurt","push","grab","punch","kick","stomp","slam","cast","hold","eat","windup","arm","mount","hammer","uplift","tug"] and d.stun>0. and power>.5 and b.harden<=0. and not (b.state=="brace"):
		if b.state=="hold": b.grip=0.
		if power>1. or b.state!="hold":
			if not (b.h>a.h*Moves.CLIMB_RATIO):
				b._drop()
				b.enter("hurt")
				b.stun=d.stun*clampf(power/1.6,.6,1.4)
	if word_!="": b.say(word_,"hit")
	tally["damage"]=tally.get("damage",0.)+damage
	var point:Vector3=touch.get("point",b.position+Vector3.UP*level*b.h-Vector3(dir.x,0,dir.y)*b.radius())
	var part:String=touch.get("part","leg_l" if low else ("belly" if level<.6 else ("chest" if level<.82 else "head")))
	var force:=clampf(power/3.,.2,1.6)
	b.take_blow(part,dir.rotated(d.get("side",0.)) if not low else dir,force,point)
	last_blow={"part":part,"move":d,"dir":dir,"force":force,"by":a,"to":b,"soft":b.bracing()}
	note("heavy" if power>2.4 else "hit",b,force,point)
	last_blow={}
	if floored: b.start_fall(dir.rotated(d.side))
	elif tackled and b.on_feet():
		b.say("다리를 걸었다!","hit")
		b.start_fall(-dir)
	elif d==Moves.TABLE.arm and part=="head" and ratio>.62 and b.on_feet() and b.harden<=0. and not b.bracing():
		# Hooked by the neck at a run: the feet go on, the head does not.
		b.say("목이 걸렸다!","hit")
		b.start_fall(dir)
	b.hurt_by(a,damage,dir)
	# Someone much lighter leaves the ground.
	if hard and ratio>=1.45 and scale_>.3 and b.alive() and not b.bracing() and b.harden<=0. and b.grace<=0. and (b.on_feet() or b.state=="fall") and b.climb_on==null:
		b._drop()
		var far:float=clampf(.55*ratio,.8,1.4)
		b.become_thrown(a,(dir.rotated(d.get("side",0.)*.6))*minf(1.9*far*a.h*a.tempo,3.4*b.h*b.tempo),minf(1.0*far*a.h*a.tempo,1.7*b.h*b.tempo),.1)
		b.hop_harm=.35
	return "hit"

const HEAVY := {"hook":1,"kick":1,"club":1,"shoulder":1,"smash":1,"dropkick":1}

# Swing of the current move over everyone in reach.
func sweep(who,d:Dictionary) -> void:
	for f in others(who):
		var id:int=f.get_instance_id()
		if who.struck.has(id) or f.team==who.team or f.climb_on==who or f.state=="held" and f.holder==who: continue
		if f.state in ["ko"]: continue
		var skin:=nearest_skin(who,f)
		if d.has("touch") and touchable(who,f): continue
		if skin.gap>d.reach*who.h*who.arm: continue
		# Tails strike behind and to the side, everything else in front.
		var front:Vector2=-who.facing if d.get("behind",false) else who.facing
		if absf(front.angle_to(skin.planar-who.at()))>d.get("arc",1.0) and skin.gap>-.02*who.h: continue
		# Leaping bodies pass over the slide, flying dives over the lying.
		if (who.move_name=="slide" or d.get("hop",false)) and f.lift>.18*f.h: continue
		if (who.move_name=="dive" or who.move_name=="dropkick") and f.lying() : continue
		if full and who.state=="dive" and f.bracing(): continue
		if f.climb_on!=null and absf(f.position.y-who.position.y)>.9*who.h: continue
		who.struck[id]=true
		var dir:Vector2=(skin.planar-who.at()).normalized()
		if dir.length()<.1: dir=who.facing
		if _leaping(who): dive_hit(who,f,d,dir,-1.,{})
		else: strike(who,f,d,dir)
		if who.state in ["down","ko","ride","climb","hold","thrown"]: return
	for p in props:
		if p.held_by==null and not p.loose() and not who.struck.has(p.get_instance_id()):
			var to:Vector2=Vector2(p.position.x,p.position.z)-who.at()
			if to.length()<(d.reach+.2)*who.h+p.r and absf(who.facing.angle_to(to))<1.:
				who.struck[p.get_instance_id()]=true
				if p.hit_by(who,d): continue
				p.kick(who.facing*d.knock*2.*who.h*who.tempo*clampf(sqrt(who.mass/p.mass)*.4,.1,2.),.6*who.h*who.tempo)
	# A charging skull meets the world by itself (Beast._butt).
	if who.state=="charge" and who.has_method("rams") and who.rams(): return
	if world!=null and not who.struck.has("wall"):
		var at:Vector3=who.position+Vector3(who.facing.x,0,who.facing.y)*(who.radius()+d.reach*.7*who.h)
		if d.get("behind",false) and who.rig!=null and who.rig.has_method("limb"): at=who.rig.limb("tail")[1]
		if world.smash(at,.1*who.h,.30*d.power*pow(who.h/who.ref_height,2.),who.facing,who): who.struck["wall"]=true

# --- limbs that really meet bodies ----------------------------------------------------------------

# Both drawn bodies know their joints, so the limb itself decides (see _touches).
func touchable(who,f) -> bool:
	return who.rig!=null and who.rig.has_method("limb") and f.rig!=null and f.rig.has_method("shapes")

# Where a blow should go: the part of the target closest to its usual height.
func aim_spot(who,d:Dictionary) -> Vector3:
	var fwd:=Vector3(who.facing.x,0,who.facing.y)
	var from:Vector3=who.position+Vector3.UP*float(d.at)*who.h
	var foe=who.swing_at(1.)
	if foe==null: return from+fwd*.46*who.h
	if not touchable(who,foe):
		var skin:Vector2=nearest_skin(who,foe).planar
		var high:float=clampf(foe.chest_point().y,who.position.y+.05*who.h,who.position.y+.95*who.h)
		return Vector3(skin.x,minf(high,from.y) if d.at<.4 else high,skin.y)
	var best:Vector3=from+fwd*.46*who.h
	var gap:=INF
	var near:Vector3=from+fwd*.10*who.h
	for s in foe.rig.shapes():
		if d.has("parts") and not s[0] in d.parts: continue
		if not d.has("parts") and s[0].begins_with("leg") and foe.on_feet() and foe.h<who.h*Moves.CLIMB_RATIO: continue
		var p:=Geometry3D.get_closest_point_to_segment(near,s[1],s[2])
		var g:float=p.distance_to(near)-s[3]
		# A head held high is out of a kick's way; the body behind it is not.
		if d.limb=="lower": g+=2.*maxf(0.,p.y-s[3]-who.position.y-.62*who.h)
		if g<gap:
			gap=g
			best=p-(p-near).normalized()*s[3]*.4
	return best

func _touches() -> void:
	for who in fighters:
		var d:Dictionary=who.data()
		if not d.has("touch") or not (who.state in STRIKING) or who.rig==null or not who.rig.has_method("limb"):
			who.trail=null
			continue
		if who.freeze>0.: continue
		var limb:Array=who.rig.limb(d.touch)       # [joint, tip, radius]
		var before:Vector3=who.trail if who.trail!=null else limb[1]
		who.trail=limb[1]
		if who.t<d.hit*.55 or who.t>d.until: continue
		for f in others(who):
			var id:int=f.get_instance_id()
			if who.struck.has(id) or f.team==who.team or f.climb_on!=null or f.state in ["ko","held","thrown"] or not touchable(who,f): continue
			if who.state=="dive" and (f.lying() and who.move_name!="smash" or full and f.bracing()): continue
			if who.state=="arm" and f.lying(): continue
			if who.move_name=="sweep" and f.lift>.12*f.h: continue
			var c:=_meet(before,limb,f,d)
			if c.is_empty(): continue
			who.struck[id]=true
			_land(who,f,d,c)
			if not (who.state in STRIKING): break

# Path of the tip since the last tick, and the limb behind it, against each body part.
func _meet(before:Vector3,limb:Array,f,d:Dictionary) -> Dictionary:
	if limb[1].distance_to(f.position)>1.6*f.h+before.distance_to(limb[1]): return {}
	var best:={}
	for s in f.rig.shapes():
		if d.has("parts") and not s[0] in d.parts: continue
		for from in [before,limb[0]]:
			var p:=Geometry3D.get_closest_points_between_segments(from,limb[1],s[1],s[2])
			var gap:float=p[0].distance_to(p[1])-s[3]-limb[2]
			if gap<0. and (best.is_empty() or gap<best.gap):
				var out:Vector3=(p[0]-p[1]).normalized() if p[0].distance_to(p[1])>.0001 else Vector3.UP
				best={"gap":gap,"part":s[0],"point":p[1]+out*s[3]}
	return best

func _land(who,f,d:Dictionary,c:Dictionary) -> void:
	var dir:Vector2=(f.at()-who.at()).normalized() if not f.lying() and f.h<who.h*Moves.CLIMB_RATIO else who.facing
	if dir.length()<.1: dir=who.facing
	dir=(dir+who.facing).normalized() if dir.dot(who.facing)>-.5 else who.facing
	if who.move_name=="punt" and f.h*2.<who.h and f.on_feet():
		punt(who,f,d,dir,c)
		return
	var level:float=float(d.at) if f.lying() else clampf((c.point.y-f.position.y)/f.h,.02,1.)
	if _leaping(who): dive_hit(who,f,d,dir,level,c)
	else: strike(who,f,d,dir,1.,level,c)
	if who.state=="dive" and not _leaping(who):
		# Shoulder first into the body, not through it.
		who.vel=who.facing*.35*who.h*who.tempo
		who.lift_vel=minf(who.lift_vel,.2*who.h*who.tempo)

func _leaping(who) -> bool:
	return full and who.state=="dive" and not who.has_method("guards")

# A giant in the air reaches somebody. With arms open it is a tackle that goes down
# together, from behind a hold on the neck; fists and feet have their own say.
func dive_hit(who,f,d:Dictionary,dir:Vector2,level:float,c:Dictionary) -> void:
	var ratio:=strength(who,f,"all")
	var force:=clampf(who.dive_power,1.,2.1)
	var beast:bool=f.has_method("guards")
	if who.move_name=="dive" and f.on_feet() and f.climb_on==null and who.vel.length()>.1*who.h and f.facing.dot(who.facing)>.45:
		if beast and f.h>=.8*who.h and not f.body.get("light",false) and f.rig!=null and f.rig.has_method("closest_climb") and f.h<=5.*who.h:
			var s:=clampf((who.position.y+1.05*who.h-f.position.y)/f.h,.5,.86)
			var spot:Dictionary=f.rig.closest_climb(who.position+Vector3.UP*who.h*.6,s)
			who.attach(f,spot.leg,s,spot.phi)
			who.say("목에 매달렸다!" if s>.76 else "등에 매달렸다!","good")
			f.unbalance(who.facing*2.2*minf(1.2,ratio*force))
			return
		if not beast and f.h<=who.h*Moves.CLIMB_RATIO and f.state!="held" and f.h>.6*who.h:
			who.hold_kind="back"
			who.take(f)
			who.say("뒤에서 붙잡았다!","good")
			note("grip",who)
			return
	var answer:=strike(who,f,d,dir,force*(1. if who.move_name!="dive" else .85),level,c)
	if answer!="hit" or who.state!="dive": return
	if who.move_name=="dropkick":
		who.vel=-dir*.45*who.h*who.tempo
		who.lift_vel=.55*who.h*who.tempo
		return
	var topples:bool=f.h<=who.h*Moves.CLIMB_RATIO and ratio*force>=(.72 if who.move_name=="dive" else 1.05) and f.harden<=0. and not f.bracing()
	if who.move_name=="smash":
		if topples and f.on_feet(): f.start_fall(dir)
		who.vel*=.2
		return
	if topples and f.alive() and (f.on_feet() or f.state=="fall") and f.h*2.2>who.h:
		f._drop()
		if f.state!="fall": f.start_fall(dir,"tackled")
		else: f.fall_kind="tackled"
		f.vel=who.vel*clampf(ratio,.3,1.)*.5
		who.say("안고 쓰러졌다!","good")
		who.start_ride(f)
		return
	# Too heavy: off it like off a wall.
	who.vel=-dir*(.7 if ratio>.5 else 1.1)*who.h*who.tempo
	who.lift_vel=.7*who.h*who.tempo
	if ratio*force<.45 and f.alive():
		who.hurt_by(null,3.,Vector2.ZERO)
		who.say("너무 무겁다! 튕겨 나갔다","bad")

# R in the middle of a leap: whoever is within arm's length.
func air_grab(who) -> bool:
	var best=null
	var gap_best:float=.50*who.h
	for f in foes(who):
		if not f.on_feet() or f.climb_on!=null or f.grace>0.: continue
		if who.struck.has(f.get_instance_id()) and who.t<.25: continue
		var gap:float=nearest_skin(who,f).gap
		if gap<gap_best:
			gap_best=gap
			best=f
	if best==null: return false
	who.struck[best.get_instance_id()]=true
	if best.has_method("guards"):
		if best.guards(who):
			best.swat(who)
			return true
		if best.h>=.8*who.h and not best.body.get("light",false):
			var s:=clampf((who.position.y+1.0*who.h-best.position.y)/best.h,.45,.86)
			var spot:Dictionary=best.rig.closest_climb(who.position+Vector3.UP*who.h*.6,s)
			who.attach(best,spot.leg,s,spot.phi)
			return true
	who.want_tail=false
	who.hold_kind="back" if best.facing.dot(who.facing)>.5 else ("head" if best.state in ["hurt","teeter"] else "front")
	who.lift=0.
	who.lift_vel=0.
	who.take(best)
	note("grip",who)
	return true

# The blow that ends it, on somebody out cold.
func finish(who,prey,at:Vector3) -> void:
	var power:=clampf(strength(who,prey,"all"),.55,1.4)
	prey.take_blow("head",who.facing,1.6,at)
	who.freeze=.10
	prey.freeze=.16
	last_blow={"part":"head","move":Moves.TABLE.hammer,"dir":who.facing,"force":1.5,"by":who,"to":prey,"soft":false}
	note("heavy",prey,1.5,at)
	last_blow={}
	note("finish",who,1.2,at)
	who.say("박살!","good")
	var harm:float=.26*prey.max_hp*power+6.
	if prey.has_method("spend_pin") and prey.state=="down": prey.spend_pin(who,harm,.10)
	else: prey.hurt_by(who,harm,Vector2.ZERO)
	for f in foes(who):
		if f==prey or not f.on_feet(): continue
		var off:Vector2=f.at()-who.at()
		if off.length()<1.2*who.h+f.radius(): f.unbalance(off.normalized()*2.4*clampf(strength(who,f,"all"),.2,1.4))
	if world!=null: world.dust(Vector3(at.x,ground(at),at.z),.35*who.h)

func punt(who,f,d:Dictionary,dir:Vector2,c:Dictionary) -> void:
	f.hurt_by(who,d.damage,dir)
	who.freeze=.08
	f.freeze=.08
	last_blow={"part":"chest","move":d,"dir":dir,"force":1.2,"by":who,"to":f,"soft":false}
	note("heavy",f,1.2,c.point)
	last_blow={}
	f.take_blow("chest",dir,1.2,c.point)
	if not f.alive(): return
	f._drop()
	f.become_thrown(who,dir*minf(2.4*who.h*who.tempo,6.*f.h*f.tempo),minf(1.3*who.h*who.tempo,2.6*f.h*f.tempo),.6)
	who.say("걷어찼다!","good")

# Two palms: one jolt, then steady pressure for as long as the button is held.
func shove(who,d:Dictionary,own:float) -> void:
	for f in others(who):
		if f.team==who.team or f.state in ["held","ko","climb"] or f.lying(): continue
		var skin:=nearest_skin(who,f)
		if skin.gap>(.24 if touchable(who,f) else float(d.reach))*who.h or absf(who.facing.angle_to(skin.planar-who.at()))>.8: continue
		var dir:Vector2=(skin.planar-who.at()).normalized()
		var id:int=f.get_instance_id()
		if f.state=="push" and f.facing.dot(who.facing)<-.4 and f.h<who.h*Moves.CLIMB_RATIO and who.h<f.h*Moves.CLIMB_RATIO:
			who.start_lock(f)
			return
		if not who.struck.has(id):
			who.struck[id]=true
			strike(who,f,d,dir)
		else:
			var ratio:=strength(who,f,"upper")
			f.unbalance(dir*3.4*ratio*own)
			f.vel=f.vel.move_toward(dir*1.0*minf(ratio,1.4)*f.h*f.tempo,24.*f.h*f.tempo*own)

# --- catching ------------------------------------------------------------------------------------

func catch_something(who) -> bool:
	var best=null
	var gap_best:=INF
	for f in others(who):
		if f.team==who.team or f.state in ["held","climb","thrown","ko","fall","leap"] or f.grace>0. or f.fresh>0. and f.state=="move": continue
		if f.lift>.35*f.h: continue
		var skin:=nearest_skin(who,f)
		if f.h>who.h*Moves.CLIMB_RATIO or full and not who.want_tail and f.has_method("guards") and f.mass>2.6*who.mass: continue
		if who.want_tail and f.has_method("guards"):
			var tip:Vector3=f.rig.point("tail_grip")
			skin.gap=Vector2(tip.x,tip.z).distance_to(who.at())-who.radius()-.1*who.h
			skin.planar=Vector2(tip.x,tip.z)
		var reach:float=Moves.GRAB.reach*who.h*who.arm*(1.3 if f.h<who.h*.6 else 1.)
		# A tail right overhead is in reach whichever way the giant looks.
		var over:bool=who.want_tail and skin.planar.distance_to(who.at())<.45*who.h
		if skin.gap>reach or not over and absf(who.facing.angle_to(skin.planar-who.at()))>.95: continue
		# A fist already on its way beats open hands.
		if f.state=="punch" and f.t>.05 and f.t<f.data().until: continue
		if skin.gap<gap_best:
			gap_best=skin.gap
			best=f
	for p in props:
		if p.held_by!=null or p.loose() or p.mass>who.mass*1.3: continue
		var to:Vector2=Vector2(p.position.x,p.position.z)-who.at()
		var gap:float=to.length()-p.r-who.radius()
		if gap>.42*who.h or absf(who.facing.angle_to(to))>1.1 and to.length()>.25*who.h: continue
		if best!=null and gap>gap_best-.1*who.h: continue
		gap_best=gap
		best=p
	if best==null: return false
	if best is Brawler and best.state=="grab" and best.t<Moves.GRAB.until and best.facing.dot(who.facing)<-.3:
		who.start_lock(best)
		return true
	if best is Brawler and best.bracing(): best.say("잡혔다!","hit")
	who.hold_kind="front"
	if best is Brawler and best.has_method("guards"):
		if best.guards(who):
			best.swat(who)
			return true
		if who.want_tail and best.mass>=Moves.CARRY_RATIO*who.mass:
			who.start_tug(best)
			return true
		if who.want_tail: who.hold_kind="tail"
		elif best.facing.dot(who.facing)>.5: who.hold_kind="back"
		elif full and best.facing.dot(who.facing)<-.2 and not best.body.get("light",false):
			who.hold_kind="head"
			who.say("머리를 잡았다!","good")
	elif full and best is Brawler:
		if best.state in ["hurt","teeter"] and best.h*2.<who.h*3.:
			who.hold_kind="head"
			who.say("머리를 잡았다!","good")
		elif best.facing.dot(who.facing)>.5:
			who.hold_kind="back"
			who.say("뒤를 잡았다!","good")
	who.take(best)
	note("grip",who)
	return true

# R while an animal that can be wrestled comes charging: its head is caught in both
# hands. A moment too early and the hands close on nothing.
func catch_charge(who) -> bool:
	for f in foes(who):
		if not f.has_method("head_taken") or f.state!="charge": continue
		var to:Vector2=(f.at()-who.at()).normalized()
		# Whichever way it was walking, it turns to what it grabs for.
		var before:Vector2=who.facing
		who.facing=to
		if f.head_taken(who): return true
		who.facing=before
		if f.wrestles(who) and f.at().distance_to(who.at())<4.*f.h and f.facing.dot((who.at()-f.at()).normalized())>.8:
			who.facing=to
			who.enter("grab","grab")
			note("swing",who)
			return true
	return false

# Any big body near enough: the hands find the closest limb on their own.
func try_climb(who,reach:float,level:float) -> bool:
	var best=null
	var gap_best:=INF
	for f in others(who):
		if f.team==who.team or f.h<who.h*Moves.CLIMB_RATIO or f.rig==null: continue
		if f.lying() or f.state in ["fall","ko","rise"]: continue
		var gap:float=nearest_skin(who,f).gap
		if gap<reach*who.h and gap<gap_best:
			gap_best=gap
			best=f
	if best==null: return false
	var s:=clampf(maxf(level,(who.position.y+who.h*.3-best.position.y)/best.h),.05,.8)
	var spot:Dictionary=best.rig.closest_climb(who.position+Vector3.UP*who.h*.5,s)
	who.attach(best,spot.leg,s,spot.phi)
	return true

func can_pluck(big,prey) -> bool:
	# Nobody reaches the middle of the own back.
	return not (prey.climb_s>.50 and prey.climb_s<.80 and absf(prey.climb_phi)<1.0)

func climb_hit(who,big,kind:String) -> void:
	var zone:String=who.climb_zone()
	var at:Vector3=who.position
	# On an animal of about the own size the same fists do real harm.
	var heft:float=clampf(1.+3.2*who.mass/big.mass,1.,3.4) if big.has_method("guards") else 1.
	if kind=="bite":
		var before:float=big.hp
		big.hurt_by(who,(2.6 if zone!="head" else 3.6)*sqrt(heft),Vector2.ZERO)
		who.hp=minf(who.hp_cap(),who.hp+5.)
		who.stamina=minf(100.,who.stamina+9.)
		who.grow(.07)
		if not full: big.mass*=.997
		note("bite",who,1.,at)
		who.say("뜯어 먹었다! 커졌다","good")
		if before>0. and big.hp<=0.: who.say("쓰러뜨렸다!","good")
		return
	match zone:
		"ankle","leg":
			var worn:float=.105 if zone=="ankle" else .045
			if big.has_method("leg_share"): worn*=big.leg_share(who)
			big.leg_wear=minf(1.,big.leg_wear+worn/(1.+.45*big.leg_falls)*pow(big.upper_share/(1.-big.upper_share),.6))
			big.hurt_by(who,.9*heft,Vector2.ZERO)
			var out:Vector2=Vector2(sin(big.t*7.),cos(big.t*7.))
			big.unbalance(out*.5)
			if big.leg_wear>=1. and big.has_method("give_way"):
				big.give_way(who)
			elif big.leg_wear>=1.:
				# The leg gives way.
				big.leg_wear=.2
				big.leg_falls+=1
				big.unbalance(-big.facing.rotated(.4*who.climb_leg)*4.4)
				big.say("발목이 꺾였다!","hit")
				note("heavy",big,1.4,at)
		"back","tail":
			big.hurt_by(who,1.5*heft,Vector2.ZERO)
			big.take_blow("chest" if zone=="back" else "tail",who.facing,.3*heft,at)
			if big.has_method("neck_struck") and big.place_of(who)==big.NECK: big.neck_struck(who,.8*heft)
		"head":
			big.hurt_by(who,3.0*lerpf(1.,heft,.6),Vector2.ZERO)
			big.unbalance(-who.facing.rotated(0.)*-.7)
			if big.has_method("neck_struck"): big.neck_struck(who,heft)
	note("hit",who,.6,at)

func headbutt(who,prey) -> void:
	var d:Dictionary=Moves.TABLE.headbutt
	prey.take_blow("head",who.facing,.8,prey.head_point())
	prey.hurt_by(who,d.damage*who.brow*clampf(strength(who,prey,"upper"),.4,2.),who.facing)
	if full: who.squeeze(.26*clampf(strength(who,prey,"upper"),.5,1.6))
	else: who.grip=minf(1.,who.grip+.28)
	who.freeze=.05
	prey.freeze=.05
	note("heavy",prey,.7,who.head_point())
	if prey.state!="held" and who.carry==prey: who.carry=null

# Quick fists into a head held fast.
func face_hit(who,prey) -> void:
	var d:Dictionary=Moves.TABLE.face
	var power:=clampf(strength(who,prey,"upper"),.4,1.8)
	if full: who.squeeze(.15*power)
	else: who.grip-=.035
	who.freeze=.04
	prey.freeze=.04
	prey.take_blow("head",who.facing.rotated(.5 if who.hand==0 else -.5),.55*power,prey.head_point())
	last_blow={"part":"head","move":d,"dir":who.facing,"force":.5*power,"by":who,"to":prey,"soft":false}
	note("hit",prey,.5*power,prey.head_point())
	last_blow={}
	prey.hurt_by(who,d.damage*power,who.facing)
	if prey.state!="held" and who.carry==prey: who.carry=null

# Fists coming down on someone lying there.
func pound(who,prey,scale_:float) -> void:
	var d:Dictionary=Moves.TABLE.pound
	var power:=clampf(strength(who,prey,"upper"),.3,1.8)*scale_
	var fights:bool="tussle" in prey and prey.tussle!=null and who.state=="mount" and scale_>.9
	if fights and prey.tussle.open_to_fist(): prey.tussle.foiled()
	if who.harder>0 and who.state=="mount":
		who.harder-=1
		power*=prey.tussle.HARDER if fights else 1.
	var at:Vector3=prey.seat().mark if who.state=="mount" and scale_>.9 else (who.aim_spot if who.state=="hammer" else prey.chest_point())
	who.freeze=.045
	prey.freeze=.045
	var side:Vector2=who.facing.orthogonal()*(1. if who.hand==0 else -1.)
	prey.take_blow("head" if who.state=="mount" else "chest",side,.7*power,at)
	last_blow={"part":"head","move":d,"dir":who.facing,"force":.75*power,"by":who,"to":prey,"soft":false}
	note("heavy",prey,.75*power,at)
	last_blow={}
	prey.down_left+=.10
	if full and who.state=="mount" and prey.alive() and prey.limp<=0. and prey.team!=0:
		prey.pin_escape=maxf(0.,prey.pin_escape-.05*power)
		prey.pummel+=.20*power/(1.+.35*prey.dazes)
		if prey.pummel>=1.: prey.start_daze()
	var harm:float=d.damage*power
	if not prey.has_method("pin_room"):
		prey.hurt_by(who,harm,Vector2.ZERO)
		return
	# The big ones take only so much on the ground before they heave whoever it is off.
	prey.spend_pin(who,harm,0.)
	if prey.alive() and prey.pin_room()<=0. and prey.pinned_by!=null: prey.break_out()

# Whatever is in the hands makes a club.
func club(who,d:Dictionary) -> void:
	var thing=who.carry
	var weight:=clampf(sqrt(thing.mass/who.mass/.14),.45,1.5)
	for f in others(who):
		var id:int=f.get_instance_id()
		if who.struck.has(id) or f.team==who.team or f.state in ["held","ko","climb"]: continue
		var skin:=nearest_skin(who,f)
		if skin.gap>d.reach*who.h or absf(who.facing.angle_to(skin.planar-who.at()))>1.: continue
		who.struck[id]=true
		strike(who,f,d,(skin.planar-who.at()).normalized(),weight,-1.,{})
	if world!=null and not who.struck.has("wall"):
		var at:Vector3=who.position+Vector3(who.facing.x,0,who.facing.y)*.6*who.h
		if world.smash(at,.14*who.h,1.3*weight*pow(who.h/who.ref_height,2.),who.facing,who): who.struck["wall"]=true

# A foot between two locked bodies.
func kick_off(who,foe,dir:Vector2) -> void:
	var d:Dictionary=Moves.TABLE.kick
	var power:=clampf(strength(who,foe,"lower"),.4,1.7)
	foe.take_blow("belly",dir,power,foe.position+Vector3.UP*.55*foe.h)
	foe.unbalance(dir*2.6*power)
	foe.vel=dir*1.9*power*foe.h*foe.tempo
	who.unbalance(-dir*.8)
	who.vel=-dir*.5*who.h*who.tempo
	last_blow={"part":"belly","move":d,"dir":dir,"force":.8*power,"by":who,"to":foe,"soft":false}
	note("heavy",foe,.8*power,foe.position+Vector3.UP*.55*foe.h)
	last_blow={}
	foe.hurt_by(who,d.damage,dir)

# Straightening up below a leaping body throws it into the air.
func rising(who) -> bool:
	for f in foes(who):
		if f.state!="dive" or f.lift<.06*f.h or f.at().distance_to(who.at())>.80*maxf(who.h,f.h): continue
		if f.h>who.h*Moves.CLIMB_RATIO: continue
		var power:=clampf(strength(who,f,"all"),.4,1.5)
		var dir:Vector2=f.vel.normalized() if f.vel.length()>.1 else -f.facing
		who.freeze=.08
		f.freeze=.08
		note("heavy",f,1.1*power,f.position+Vector3.UP*.1*f.h)
		f.hurt_by(who,8.*power,dir)
		if f.alive(): f.become_thrown(who,dir*1.5*f.h*f.tempo,3.0*power*f.h*f.tempo,.4)
		who.say("받아쳤다!","good")
		return true
	return false

# Knee into the belly of whoever is held: hurts more than the forehead, but the
# grip loosens with each one.
func knee(who,prey) -> void:
	var d:Dictionary=Moves.TABLE.knee
	var power:=clampf(strength(who,prey,"lower"),.4,1.8)
	if full: who.squeeze(.28*power)
	else: who.grip-=.10
	who.freeze=.08
	prey.freeze=.08
	prey.take_blow("belly",who.facing,power,prey.position+Vector3.UP*.55*prey.h)
	last_blow={"part":"belly","move":d,"dir":who.facing,"force":.8*power,"by":who,"to":prey,"soft":false}
	note("heavy",prey,.8*power,prey.position+Vector3.UP*.55*prey.h-Vector3(who.facing.x,0,who.facing.y)*.08*prey.h)
	last_blow={}
	prey.hurt_by(who,d.damage*power,who.facing)
	if prey.state!="held" and who.carry==prey: who.carry=null

# F with empty hands: food within arm's length.
func eat_near(who) -> bool:
	for p in props:
		if p.held_by!=null or p.food<=0. or p.gone or p.loose(): continue
		if Vector2(p.position.x,p.position.z).distance_to(who.at())<.6*who.h+p.r:
			who.carry=p
			return eat_carried(who)
	return false

func eat_carried(who) -> bool:
	var thing=who.carry
	if thing==null: return false
	if thing is Brawler:
		if thing.mass<who.mass*Moves.CARRY_RATIO and (full or thing.hp<=thing.max_hp*.4):
			thing.grace=0.
			thing.hurt_by(who,9999.,who.facing)
			who.carry=null
			who.hp=minf(who.hp_cap(),who.hp+25.)
			who.grow(.10)
			who.say("꿀꺽!","good")
			thing.visible=false
		elif full:
			who.say("삼키기엔 너무 크다","plain")
			return false
		elif who.hack<=0.:
			who.hack=.7
			thing.hurt_by(who,8.,who.facing)
			who.hp=minf(who.hp_cap(),who.hp+5.)
			who.grow(.03)
			who.say("물어뜯었다!","good")
			note("bite",who)
			if thing.state!="held":
				if who.carry==thing: who.carry=null
				return false
			return true
		else: return false
	elif thing.food>0.:
		who.carry=null
		thing.feed(who)
		who.say(thing.taste(),"good")
	else:
		who.say("먹을 수 없어요","plain")
		return false
	note("bite",who)
	who.enter("eat")
	return true

# --- bodies as weapons ------------------------------------------------------------------------------

func spin_sweep(who) -> void:
	# The swung body clubs whoever stands in the circle.
	var load_=who.carry
	var tip:Vector2=who.at()+who.facing*(who.h*.35+(load_.h*.8 if load_ is Brawler else load_.r))
	for f in others(who):
		if f==load_ or f.team==who.team or f.struck.has("spin") and false: continue
		if f.state in ["held","thrown","ko","climb"] or f.lying(): continue
		var id:int=f.get_instance_id()
		if clock-float(who.struck.get(id,-9.))<.6: continue
		var p:=Geometry2D.get_closest_point_to_segment(f.at(),who.at()+who.facing*who.h*.2,tip)
		if p.distance_to(f.at())>f.radius()+.12*who.h: continue
		who.struck[id]=clock
		var side:Vector2=Vector2(who.facing.y,-who.facing.x)*.8+who.facing*.4
		strike(who,f,Moves.TABLE.body,side.normalized(),.55+.4*who.spin_charge())
		if load_ is Brawler: load_.hurt_by(who,4.,Vector2.ZERO)
	if world!=null: world.smash(Vector3(tip.x,who.h*.5,tip.y),.15*who.h,.6*pow(who.h/who.ref_height,2.),who.facing,who)

func thrown_sweep(who) -> void:
	for f in others(who):
		var id:int=f.get_instance_id()
		if who.struck.has(id) or f.state in ["held","ko","climb"] or f.climb_on==who: continue
		var gap:float=f.at().distance_to(who.at())-f.radius()-.3*who.h
		if gap>0. or who.lift>f.h*1.0: continue
		who.struck[id]=true
		var fast:float=who.vel.length()/(who.h*who.tempo)
		strike(who,f,Moves.TABLE.body,who.vel.normalized(),clampf(fast/3.,.3,1.3)*(1.6 if who.wrecked else 1.))
		if full: _wreck(who,fast)
		who.vel*=.35
		if who.state!="thrown": return
	var speed:float=who.vel.length()/(who.h*who.tempo)
	if world!=null and world.smash(who.position+Vector3.UP*.3*who.h,.35*who.h,1.1*pow(who.h/who.ref_height,2.),who.vel.normalized(),who):
		who.vel*=.4
		if full: _wreck(who,speed)
		else: who.hurt_by(null,5.,Vector2.ZERO)

# A flying body meets something solid: the faster, the worse, and worst for one that
# was out cold when it was thrown.
func _wreck(who,fast:float) -> void:
	if fast<.5: return
	var harm:=clampf(2.+3.4*fast,3.,14.)*(.5 if who.hop_harm<1. else 1.)
	if who.wrecked:
		harm=harm*2.5+.10*who.max_hp
		who.wrecked=false
		who.say("박살!","hit")
		note("finish",who,1.2,who.position)
	who.take_blow("chest",-who.vel.normalized(),clampf(fast/2.,.4,1.4),who.chest_point())
	note("heavy",who,clampf(fast/2.4,.4,1.3))
	who.hurt_by(null,harm,Vector2.ZERO)

# A falling body flattens what lies under it.
func body_landed(who) -> void:
	var weight:float=pow(who.h/who.ref_height,2.)
	var a:Vector2=who.lying_line()[0]
	var b:Vector2=who.lying_line()[1]
	note("land",who,clampf(weight,.6,4.),Vector3((a.x+b.x)*.5,ground(who.position),(a.y+b.y)*.5))
	for c in who.climbers.duplicate():
		var out:Vector2=(c.at()-a)
		if who.has_method("guards") and who.state=="down" and who.h<c.h*1.9:
			# Rode it all the way down: already sitting on top.
			c._let_go()
			c.start_mount(who)
			continue
		var under:bool=c.climb_spot().normal.dot(Vector3(who.fall_dir.x,-.6,who.fall_dir.y).normalized())>.35 and out.length()>0.
		c.fling(who,.5)
		if under:
			c.hurt_by(who,24.,Vector2.ZERO)
			c.say("깔렸다!","bad")
	for f in others(who):
		if f.state in ["held","climb","ko","ride","mount"] or f.lift>.5*f.h: continue
		# Whoever cut its legs away has rolled clear.
		if full and who.hit_by==f and clock-who.hit_at<1.6 and who.fall_kind!="flop": continue
		var p:=Geometry2D.get_closest_point_to_segment(f.at(),a.lerp(b,.2),b)
		if p.distance_to(f.at())>.13*who.h+f.radius()*.6: continue
		if who.fall_kind!="lost" and f.h>who.h*1.5: continue
		var side:Vector2=(f.at()-p).normalized()
		if side.length()<.1: side=who.fall_dir
		strike(who,f,Moves.TABLE.crush,(side+who.fall_dir).normalized(),clampf(strength(who,f,"all"),.4,1.))
		f.say("깔렸다!","bad")
	# Going down hurts, and hurts the heavy more.
	var harm:float={"lost":9.,"flop":5.,"tackled":7.}.get(who.fall_kind,0.)
	who.hurt_by(null,harm*clampf(pow(who.h/who.ref_height,.6),.7,2.2),Vector2.ZERO)
	if world!=null:
		for i in 6:
			var q:=a.lerp(b,(i+.5)/6.)
			world.smash(Vector3(q.x,0,q.y),.16*who.h,1.3*weight,who.fall_dir,who)

func stomp_hit(who,prey,d:Dictionary) -> void:
	var ratio:=strength(who,prey,"lower")
	prey.hurt_by(who,d.damage*clampf(ratio,.15,2.5)*prey.frail,Vector2.ZERO)
	prey.down_left+=.25*clampf(ratio,0.,1.5)
	note("stomp",prey,clampf(ratio,.3,1.5),prey.position)
	if prey.state=="ko" and prey.hp<=0.: prey.say("제압!","hit")

func pin_damage(who,prey,own:float) -> void:
	if prey.hp<=0.: return
	prey.drain(7.*prey.frail*own*clampf(strength(who,prey,"lower"),.1,2.))
	if prey.hp<=0.: prey.hurt_by(who,.1,Vector2.ZERO)

func mark_stomp(who,at:Vector3,r:float) -> void:
	var time:float=.46/who.tempo
	stomp_marks.append({"at":at,"r":r,"left":time,"total":time})

func ground_stomp(who,at:Vector3,r:float) -> void:
	note("stomp",who,clampf(who.h/who.ref_height,.6,3.),at)
	for f in others(who):
		if f.state in ["held","climb","ko"] or f.lift>.4*f.h: continue
		var off:Vector2=f.at()-Vector2(at.x,at.z)
		if off.length()<r+f.radius():
			strike(who,f,Moves.TABLE.stomp,off.normalized() if off.length()>.01 else who.facing,1.,.1)
		elif off.length()<r*2.6: f.unbalance(off.normalized()*2.6*(1.-(off.length()-r)/(r*2.)))
	if world!=null: world.smash(at,r,1.5*pow(who.h/who.ref_height,2.),who.facing,who)

func ground_slam(who,d:Dictionary) -> void:
	note("slam",who,clampf(who.h/who.ref_height,.7,3.),who.position+Vector3(who.facing.x,0,who.facing.y)*.3*who.h)
	for f in others(who):
		if f.team==who.team or f.state in ["held","ko","climb"]: continue
		var off:Vector2=f.at()-who.at()
		var reach:float=d.reach*who.h*who.quake
		if off.length()>reach: continue
		if f.lift>.12*f.h:
			f.say("뛰어넘었다!","good")
			continue
		strike(who,f,d,off.normalized(),lerpf(1.1,.45,off.length()/reach),.1 if f.h>who.h*Moves.CLIMB_RATIO else .6)
	for p in props:
		var off:Vector2=Vector2(p.position.x,p.position.z)-who.at()
		if p.held_by==null and off.length()<d.reach*who.h: p.kick(off.normalized()*.8*who.h,1.4*who.h)
	if world!=null: world.smash(who.position,.75*who.h,.7*pow(who.h/who.ref_height,2.),who.facing,who)

# --- skills ---------------------------------------------------------------------------------------------

func inhale(who,own:float) -> void:
	var mouth:Vector3=who.head_point()+Vector3(who.facing.x,0,who.facing.y)*.1*who.h
	for f in others(who):
		if f.team==who.team or f.state in ["held","ko","climb"]: continue
		var off:Vector2=who.at()-f.at()
		if off.length()>3.2*who.breath*who.h or absf(who.facing.angle_to(-off))>.75: continue
		var pull:float=strength(who,f,"upper")*(.35 if f.bracing() else 1.)
		if off.length()>.5*who.h: f.vel=f.vel.move_toward(off.normalized()*1.9*minf(pull,1.3)*f.h*f.tempo,24.*pull*f.h*f.tempo*own)
		f.unbalance(off.normalized()*1.7*pull*own)
	for p in props:
		if p.held_by!=null or p.mass>who.mass*.3: continue
		var to:Vector3=mouth-p.position
		if to.length()>3.4*who.breath*who.h or absf(who.facing.angle_to(Vector2(-to.x,-to.z)))>.8: continue
		p.wake()
		p.vel=p.vel.lerp(to.normalized()*3.*who.h*who.tempo,minf(1.,6.*own))
		if to.length()<.28*who.h and p.food>0.:
			p.feed(who)
			note("bite",who)

func laser(who,own:float) -> void:
	var from:Vector3=who.head_point()
	var goal:Vector3=who.intent.aim
	var foe=aimed_at(who,who.facing,4.5)
	if foe!=null: goal=foe.chest_point()
	var flat:=Vector2(goal.x-from.x,goal.z-from.z)
	var dir:=Vector3(who.facing.x*flat.length(),goal.y-from.y,who.facing.y*flat.length()).normalized()
	var length:float=4.8*who.h*sqrt(who.glare)
	var hit=null
	for f in others(who):
		if f.team==who.team or f.state=="ko": continue
		var top:Vector3=f.head_point()
		var pts:=Geometry3D.get_closest_points_between_segments(from,from+dir*length,f.position,top)
		if pts[0].distance_to(pts[1])<.14*f.h:
			length=from.distance_to(pts[0])
			hit=f
	who.beam_end=from+dir*length
	if hit!=null:
		var d2:=Vector2(dir.x,dir.z).normalized()
		var soft:float=.35 if hit.bracing() else 1.
		hit.drain(13.*who.glare*own*soft*clampf(strength(who,hit,"all"),.2,1.6))
		hit.flash=maxf(hit.flash,.5)
		hit.unbalance(d2*3.3*own*soft*strength(who,hit,"all"))
		if hit.hp<=0.: hit.hurt_by(who,.1,d2)
	if world!=null: world.smash(who.beam_end,.12*who.h,.9*own*pow(who.h/who.ref_height,2.),who.facing,who)

func roar(who) -> void:
	note("roar",who,1.2,who.head_point())
	for c in who.climbers.duplicate():
		if not c.clinging: c.fling(who,.8)
		else: c.stamina-=25.
	for f in others(who):
		if f.team==who.team or f.state in ["held","ko","climb"]: continue
		var off:Vector2=f.at()-who.at()
		if off.length()>1.9*who.h: continue
		var soft:float=.3 if f.bracing() else 1.
		f.unbalance(off.normalized()*1.7*soft*strength(who,f,"upper"))
		f.vel+=off.normalized()*1.6*soft*f.h*f.tempo*minf(1.5,strength(who,f,"upper"))
		if soft==1. and f.on_feet() and f.h<who.h*Moves.CLIMB_RATIO:
			f._drop()
			f.enter("hurt")
			f.stun=.45

# --- moving limbs are solid -------------------------------------------------------------------------

const LEG_SHARE := .12          # part of the body's weight behind a swinging leg, or a tail
const TAIL_SHARE := .10
var limb_at := {}               # fighter id -> where its legs and tail were a tick ago
var brushed := {}               # [who, whom] -> when they last collided

# Legs and tails of walking bodies meet whoever stands in their way. No attack is
# needed: the speed of the limb and the weight behind it decide between a nudge, a
# stumble and a flight. A foot that comes down on somebody small treads on them.
func _limbs(dt:float) -> void:
	if dt<=0.: return
	for a in fighters:
		var prey:=[]
		if a.rig!=null and a.rig.has_method("shapes") and a.on_feet() and a.lift<=0. and a.freeze<=0. and not a.state in ["ride","mount"]:
			for f in fighters:
				if f!=a and _in_reach(a,f): prey.append(f)
		if prey.is_empty():
			limb_at.erase(a.get_instance_id())
			continue
		var now:=_moving_parts(a)
		var before:Array=limb_at.get(a.get_instance_id(),now)
		limb_at[a.get_instance_id()]=now
		if before.size()!=now.size(): continue
		for f in prey: _brush(a,f,before,now,dt)

func _in_reach(a,f) -> bool:
	if f.team==a.team or not f.alive() or a.mass<1.3*f.mass or a.at().distance_to(f.at())>1.5*a.h+f.h: return false
	if f.climb_on!=null or f.holder!=null or a.carry==f or f.tail_of==a or a.tail_of==f or a.lock_with==f or a.pinning==f or f.pinning==a: return false
	return not f.state in ["held","climb","thrown","leap","mount","ride","ko","dive","slide"]

# [part, near end, far end, radius, is it the one with the foot]
func _moving_parts(a) -> Array:
	var out:=[]
	for s in a.rig.shapes():
		var leg:bool=s[0].begins_with("leg")
		if not leg and s[0]!="tail": continue
		if s[0]=="tail" and a.state=="punch" and a.move_name=="tail": continue       # that is a blow of its own
		out.append([s[0],s[1],s[2],s[3],leg and s[2].y<s[1].y and s[2].y-a.position.y<.30*a.h])
	return out

# The line through a body that things run into, and its thickness.
func _trunk_line(f) -> Array:
	if f.lying() or f.state=="fall" and f.t>.4 or f.state=="rise" and f.t<.3:
		var line:Array=f.lying_line()
		var up:Vector3=Vector3.UP*(ground(f.position)+.08*f.h)
		return [Vector3(line[0].x,0,line[0].y)+up,Vector3(line[1].x,0,line[1].y)+up,.09*f.h]
	if f.has_method("guards") and f.rig!=null: return [f.rig.point("hips"),f.rig.point("chest"),f.radius()*.9]
	return [f.position+Vector3.UP*.10*f.h,f.position+Vector3.UP*.88*f.h,.085*f.h]

func _brush(a,f,before:Array,now:Array,dt:float) -> void:
	var body:=_trunk_line(f)
	var own:Vector3=f.dir3(f.vel)
	var worst:={}
	var under:=false
	for i in now.size():
		var s:Array=now[i]
		var old:Array=before[i]
		# Set down somewhere else since the last tick: that was no kick.
		if old[2].distance_to(s[2])>.25*a.h: continue
		if s[4] and _treads(a,f,s,old,body,dt): under=true
		var c:=Geometry3D.get_closest_points_between_segments(s[1],s[2],body[0],body[1])
		var gap:float=c[0].distance_to(c[1])-s[3]-body[2]
		if gap>=0.: continue
		var long:float=s[1].distance_to(s[2])
		var k:float=clampf(c[0].distance_to(s[1])/long,0.,1.) if long>.0001 else 0.
		var speed:Vector3=(c[0]-old[1].lerp(old[2],k))/dt-own
		var out:=Vector2(c[1].x-c[0].x,c[1].z-c[0].z)
		if out.length()<.001*f.h: out=Vector2(speed.x,speed.z)
		if out.length()<.0001: out=a.facing
		out=out.normalized()
		var into:=maxf(Vector2(speed.x,speed.z).dot(out),.55*Vector2(speed.x,speed.z).length())
		if worst.is_empty() or into>worst.into: worst={"into":into,"out":out,"gap":gap,"part":s[0],"at":c[1],"way":Vector2(speed.x,speed.z)}
	if under:
		_trodden(a,f)
		return
	if worst.is_empty(): return
	# Solid: out of the way at least, whatever else happens.
	if not f.lying(): _shift(f,worst.out*minf(-worst.gap,.25*f.h))
	var key:=[a.get_instance_id(),f.get_instance_id()]
	if clock-float(brushed.get(key,-9.))<.55/a.tempo or f.grace>0. or a.struck.has(f.get_instance_id()): return
	var limb:float=a.mass*(TAIL_SHARE if worst.part=="tail" else LEG_SHARE)
	var gain_:float=1.35*limb/(limb+f.mass)*worst.into/(f.h*f.tempo)     # own heights a second it is sent off with
	if gain_<.30: return
	brushed[key]=clock
	if a.state in STRIKING: a.struck[f.get_instance_id()]=true
	var dir:Vector2=(worst.out+worst.way.normalized()*.8).normalized()
	var held_firm:bool=f.bracing() or f.harden>0.
	if held_firm: gain_*=.35
	var harm:float=clampf(5.5*gain_,1.5,16.)*f.max_hp/100.
	f.mark_blow(a)
	f.take_blow("leg_l" if f.has_method("guards") else ("belly" if worst.at.y-f.position.y<.6*f.h else "chest"),dir,clampf(.55*gain_,.3,1.6),worst.at)
	note("heavy" if gain_>1.1 else "hit",f,clampf(.6*gain_,.3,1.4),worst.at)
	f.hurt_by(a,harm,dir)
	if not f.alive() or f.lying(): return
	f.unbalance(dir*3.2*gain_)
	if gain_>1.1 and not held_firm and (f.on_feet() or f.state in ["fall","rise"]):
		f._drop()
		f.become_thrown(a,dir*minf(1.25*gain_,3.4)*f.h*f.tempo,clampf(.75*gain_,.7,1.9)*f.h*f.tempo,.05)
		f.hop_harm=.35
		f.say("꼬리에 치였다!" if worst.part=="tail" else "발에 차였다!","bad" if f.team==0 else "hit")
		return
	f.vel+=dir*gain_*f.h*f.tempo
	if f.on_feet() and not held_firm and f.state in ["move","punch","kick","push","grab","hurt","windup","arm","eat","coil"]:
		f.enter("hurt")
		f.stun=.22+.18*gain_

# Is this foot on its way down with somebody beneath it?
func _treads(a,f,s:Array,old:Array,body:Array,dt:float) -> bool:
	if a.mass<3.*f.mass or f.h>.62*a.h or a.pace()<.05: return false
	var foot:Vector3=s[2]
	var high:float=foot.y-a.position.y
	if high>maxf(.06*a.h,.75*f.h) or (old[2].y-foot.y)/dt<.04*a.h*a.tempo: return false
	var p:=Geometry3D.get_closest_point_to_segment(foot,body[0],body[1])
	return Vector2(p.x-foot.x,p.z-foot.z).length()<.055*a.h+body[2]

func _trodden(a,f) -> void:
	var key:=[f.get_instance_id(),"under"]
	if clock-float(brushed.get(key,-9.))<1.5/a.tempo or f.grace>0.: return
	brushed[key]=clock
	brushed[[a.get_instance_id(),f.get_instance_id()]]=clock+.5
	var weight:=clampf(pow(a.mass/f.mass/8.,.25),.75,1.08)
	if f.bracing(): weight*=.45
	f._drop()
	f.mark_blow(a)
	f.take_blow("chest",a.facing,1.5,f.chest_point())
	f.hurt_by(a,.34*f.max_hp*weight,a.facing)
	note("stomp",f,1.2,f.position)
	if f.alive():
		f.say("밟혔다!","bad" if f.team==0 else "hit")
		if f.state!="down": f.lie_down(a.facing if a.facing.length()>.1 else f.facing,1.1)
	f.squash=1.
	# It trod on something that was not flat.
	a.unbalance(-a.facing.orthogonal()*2.6*clampf(4.*f.mass/a.mass,.15,1.))

# --- things underfoot ---------------------------------------------------------------------------------

var crush_turn := 0

# Food, stones and the like break under bodies much bigger than they are. Walking
# feet and tails manage half the body's height, a charge or a fall all of it.
func _crush() -> void:
	if fighters.is_empty(): return
	crush_turn=(crush_turn+1)%3
	for i in range(crush_turn,fighters.size(),3):
		var f=fighters[i]
		if f.rig==null or not f.alive() or f.state in ["held","climb","mount","ride","leap"]: continue
		var fast:bool=f.state in ["thrown","charge","fall","slide"] or f.charged or f.flung>0.
		if not fast and (f.team==0 or f.pace()<.12 and absf(f.get("turn_rate") if "turn_rate" in f else 0.)<.5): continue
		var most:float=f.h*(1. if fast else .5)
		var parts:=[]
		for p in _nearby(f):
			if not is_instance_valid(p) or p.gone or 2.*p.r>most or p.held_by!=null or p.loose() or p.thrower==f: continue
			if Vector2(p.position.x,p.position.z).distance_to(f.at())>1.2*f.h+p.r: continue
			if parts.is_empty(): parts=_crushers(f,fast)
			for s in parts:
				if Geometry3D.get_closest_point_to_segment(p.position,s[0],s[1]).distance_to(p.position)>s[2]+p.r: continue
				p.crush(f)
				break

# Things that could come underfoot in the next third of a second; looked up that often.
var nearby := {}                # fighter id -> [when, things]

func _nearby(f) -> Array:
	var id:int=f.get_instance_id()
	var known:Array=nearby.get(id,[-9.,[]])
	if clock-known[0]<.33: return known[1]
	var out:=[]
	var reach:float=1.6*f.h+.4*f.vel.length()
	var here:Vector3=f.position
	for p in props:
		if p.r<f.h and here.distance_squared_to(p.position)<(reach+p.r)*(reach+p.r) and p.has_method("crush"): out.append(p)
	nearby[id]=[clock,out]
	return out

func _crushers(f,fast:bool) -> Array:
	var out:=[]
	if f.rig.has_method("shapes"):
		for s in f.rig.shapes():
			if not fast and not s[0].begins_with("leg") and s[0]!="tail": continue
			out.append([s[1],s[2],s[3]+(.05*f.h if s[0].begins_with("leg") else 0.)])
	else: out.append([f.position,f.chest_point(),f.radius()])
	return out

# --- straight onto whoever went down --------------------------------------------------------------------

# The giant that brought somebody down is on top of them a moment later, unless it
# walks away, has its hands full or somebody hangs on it.
func _pounce_on_fallen() -> void:
	for who in fighters:
		if not who.keen or not who.alive() or not who.state in ["move","brace"] or who.carry!=null or not who.climbers.is_empty() or who.lift>0.: continue
		if who.intent.held("kick") or who.intent.held("brace"): continue
		for f in foes(who):
			if f.state!="down" or f.hit_by!=who or clock-f.hit_at>3.2 or f.pinned_by!=null or not f.alive() or f.down_left<.25 or "roused" in f and f.roused>clock: continue
			if f.h>who.h*Moves.CLIMB_RATIO or f.h*2.<who.h: continue
			if nearest_skin(who,f).gap>1.2*who.h: continue
			var to:Vector2=f.lying_spot()-who.at()
			f.hit_by=null
			if who.intent.move.length()>.3 and who.intent.move.dot(to.normalized())<-.25: continue
			who.start_mount(f)
			# The stick is still down from the run: that is no wish to get off.
			who.off_left=-1.2
			note("whoosh",who)
			break

# --- bodies do not overlap ----------------------------------------------------------------------------------

func _separate() -> void:
	for i in fighters.size():
		for j in range(i+1,fighters.size()):
			var a=fighters[i]
			var b=fighters[j]
			if a.h<b.h:
				var swap=a
				a=b
				b=swap
			if a.state in ["held","climb"] or b.state in ["held","climb"] or a.tail_of==b or b.tail_of==a: continue
			if a.lying() or b.lying() or a.state=="thrown" or b.state=="thrown": continue
			if a.lock_with==b and (a.has_method("guards") or b.has_method("guards")): continue
			if a.state=="stomp" and a.pinning==b: continue
			if a.h>b.h*Moves.CLIMB_RATIO:
				# Between the legs of a giant there is room; only its feet push.
				if b.lift>.5*b.h or a.rig==null: continue
				if full and b.has_method("guards") and _tread(a,b): continue
				for side in a.feet():
					var p:Vector3=a.rig.point(side)
					if p.y-a.position.y>.12*a.h: continue
					var off:Vector2=b.at()-Vector2(p.x,p.z)
					var need:float=.045*a.h+b.radius()
					if off.length()<need:
						var push:Vector2=off.normalized() if off.length()>.01 else a.facing
						_shift(b,push*(need-off.length()))
						if full: _shoulder(b,a,-push)
						if not full and a.pace()>.5 and clock-float(a.struck.get(b,-9.))>1.:
							a.struck[b]=clock
							strike(a,b,Moves.TABLE.trample,push,.4)
				continue
			if a.lift>.6*b.h or b.lift>.6*a.h: continue
			if full and (a.state=="dive" and b.bracing() or b.state=="dive" and a.bracing()): continue
			if a.state in ["leap","mount","ride"] or b.state in ["leap","mount","ride"]: continue
			var skin_a:Vector2=a.core(b.at())
			var off:Vector2=b.core(skin_a)-skin_a
			var need:float=a.radius()+b.radius()
			var d:=off.length()
			if d>=need: continue
			var dir:=off/d if d>.001 else Vector2.RIGHT
			var share:float=a.mass/(a.mass+b.mass)
			_shift(b,dir*(need-d)*share)
			_shift(a,-dir*(need-d)*(1.-share))
			# Running shoulders exchange momentum.
			var closing:float=(a.vel-b.vel).dot(dir)
			if closing>0.:
				if full:
					_shoulder(a,b,dir)
					_shoulder(b,a,-dir)
					_crash(a,b,dir,closing)
					_crash(b,a,-dir,closing)
				a.vel-=dir*closing*(1.-share)*.9
				b.vel+=dir*closing*share*.9

# Somebody knocked away runs into somebody else: both pay, by speed and weight.
func _crash(f,g,dir:Vector2,closing:float) -> void:
	var fast:float=closing/(f.h*f.tempo)
	if f.flung<=0. or g==f.flung_by or fast<.45 or f.freeze>0.: return
	f.flung=0.
	var push:=clampf(fast*sqrt(f.mass/g.mass),.1,2.4)
	g.take_blow("chest",dir,clampf(push,.3,1.4),g.chest_point())
	note("heavy",g,clampf(.6*push,.3,1.3))
	g.unbalance(dir*4.2*push)
	f.unbalance(-dir*2.2*fast)
	if g.flung<=0.:
		g.flung=.4
		g.flung_by=f.flung_by
	f.hurt_by(f.flung_by,clampf(2.5*fast,1.,7.),-dir)
	g.hurt_by(f.flung_by,clampf(4.5*push,1.,11.),dir)

# Walking over an animal many times lighter, or landing on it, squashes it.
func _tread(big,small) -> bool:
	if big.team==small.team or big.mass<5.*small.mass or not small.alive() or small.grace>0. or small.has_method("spared_by") and small.spared_by(big): return false
	var under:=false
	if big.state=="dive": under=big.lift_vel<0. and big.lift<.45*small.h and small.at().distance_to(big.at()+big.facing*.2*big.h)<.32*big.h+small.radius()
	elif big.state in ["move","arm"] and big.pace()>.3:
		for side in big.feet():
			var p:Vector3=big.rig.point(side)
			# At a run the feet come down harder and further apart: a wider miss still counts.
			var fast:float=minf(1.,big.pace()/3.)
			if p.y-big.position.y<(.13+.10*fast)*big.h and small.core(Vector2(p.x,p.z)).distance_to(Vector2(p.x,p.z))<(.07+.06*fast)*big.h+small.radius(): under=true
	if not under: return false
	small.flat=true
	small.hurt_by(big,9999.,big.facing)
	small.enter("ko")
	big.say("밟아 뭉갰다!","good")
	note("stomp",big,.9,small.position)
	return true

# Running into somebody with the shoulder down. The run is spent on it.
func _shoulder(who,f,dir:Vector2) -> void:
	if not who.charged or f.team==who.team or who.freeze>0. or clock-float(bumped.get(who,-9.))<.5: return
	if who.facing.dot(dir)<.7 or who.vel.dot(dir)<.5*who.vel.length(): return
	bumped[who]=clock
	var energy:=clampf((who.rush-Brawler.CHARGE_ON)/(1.-Brawler.CHARGE_ON),0.,1.)
	strike(who,f,Moves.TABLE.shoulder,dir,lerpf(Moves.RUN_IN[0],Moves.RUN_IN[1],energy))
	who.spend_rush()

# Times the slider's own height that this much energy brings down.
func tackle_limit(energy:float) -> float:
	var t:Array=Moves.TACKLE
	return lerpf(t[0],t[1],energy*2.) if energy<.5 else lerpf(t[1],t[2],energy*2.-1.)

func _shift(f,by:Vector2) -> void:
	f.position.x+=by.x
	f.position.z+=by.y

func _walls(_dt:float) -> void:
	if world==null: return
	for f in fighters:
		if f.state in ["held","climb","leap","mount","ride"]: continue
		var before:Vector2=f.at()
		var fast:float=f.vel.length()/(f.h*f.tempo)
		var force:float=pow(f.h/f.ref_height,2.)*(.25*fast if f.state!="fall" else 0.)
		if f.lying() or f.lift>f.h: 
			world.limit(f)
			continue
		var wall:Vector2=world.collide(f,force)
		if wall!=Vector2.ZERO:
			var into:float=-f.vel.dot(wall)
			if into>0.: f.vel+=wall*into
			var fast_in:float=into/(f.h*f.tempo)
			if full and f.state=="thrown" and fast_in>.6: _wreck(f,fast_in)
			elif full and f.flung>0. and fast_in>.55 and f.state in ["hurt","teeter"]:
				# Knocked into a tree or a rock.
				f.flung=0.
				f.hurt_by(f.flung_by,clampf(2.+4.5*fast_in,3.,13.),Vector2.ZERO)
				note("heavy",f,clampf(.5*fast_in+.3,.5,1.3))
				if f.alive() and fast_in>1.3 and f.on_feet(): f.start_fall(wall)
				else: f.unbalance(-wall*2.*fast_in)
			elif into>1.5*f.h*f.tempo and f.state in ["hurt","teeter","thrown"]:
				f.hurt_by(null,4.,Vector2.ZERO)
				f.unbalance(-wall*1.5)
				note("heavy",f,.8)
			# Scraping a climber against a house.
			for c in f.climbers.duplicate():
				var out:Vector2=(c.at()-f.at()).normalized()
				if out.dot(-wall)>.5 and into>.3*f.h*f.tempo and c.position.y-f.position.y<9.*f.ref_height/8.:
					c.hurt_by(f,6.,Vector2.ZERO)
					c.fling(f,.4)
		if before!=f.at() and f.holder!=null: f.place_in_hands()
