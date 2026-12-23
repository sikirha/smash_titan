extends Node3D
# One fighting giant: movement, balance, basic moves, grabs, climbing.
# It reads a BrawlIntent, never the keyboard, and leaves contact with others to
# BrawlMatch. All lengths scale with `h` and all times with `tempo`, so one body
# works at any size and in any era. Drawing belongs to `rig` (see README.md).

const Moves := preload("res://scripts/brawl/brawl_moves.gd")
const Intent := preload("res://scripts/brawl/brawl_intent.gd")

const RUN := 1.6                # body heights per second
const SPRINT := 2.15
const SLIDE_FROM := 1.5         # Shift at this pace is a leg tackle, below it a brace
const TEETER := .5              # lean at which the fight for balance starts
const FALL := 1.0
const GRAVITY := 7.2
const BUFFER := .20             # a press this early still counts
const FREE := ["move","brace"]
const OFF_FEET := ["fall","down","rise","held","thrown","climb","ko"]
const NO_TEETER := ["fall","down","rise","held","thrown","climb","ko","dive","slide"]

var arena                       # BrawlMatch
var rig                         # drawn body, supplies joint positions
var intent := Intent.new()
var team := 0
var title := "거인"

# --- size and weight
var ref_height := 8.            # the height that plays at normal speed in this world
var mass := 100.                # 100 = ref_height tall
var law := []                   # [height, mass, power] for worlds with their own size law
var h := 8.
var tempo := 1.
var upper_share := .5           # share of the weight above the hips
var hp := 100.
var max_hp := 100.
var skills := ["inhale","laser"]
var growth_rate := 1.
var arm := 1.                   # reach bought in the growth tree
var nimble := 1.                # shorter time on the ground
var brow := 1.                  # headbutt, slam, inhale and laser upgrades
var quake := 1.
var breath := 1.
var glare := 1.
var hide := 1.                  # share of damage that gets through the skin
var frail := 1.                 # how much more a stomp hurts this body

# --- motion
var vel := Vector2.ZERO
var lift := 0.                  # height of the feet above the ground
var lift_vel := 0.
var facing := Vector2(0,1)
var look := Vector2(0,1)        # where the chest points
var run_time := 0.

# --- balance
var tilt := Vector2.ZERO        # lean on the ground plane; 1 = falling
var tilt_vel := Vector2.ZERO
var sway := Vector2.ZERO        # built up by someone hauling at the head
var leg_wear := 0.              # hammered ankles hold less
var leg_falls := 0             # the same trick works less well each time
var counter := 0.               # time left for a boosted hit after saving yourself
var dizzy := 0.
var harden := 0.

# --- state
var state := "move"
var t := 0.
var move_name := ""
var combo := 0
var struck := {}                # ids already hit by this swing
var spent := false
var freeze := 0.
var buffer := {}
var cooldown := {"slam":0.,"skill_a":0.,"skill_b":0.}
var stun := 0.
var fall_dir := Vector2(0,1)
var fall_from := 0.             # lean angle when the fall began
var fall_kind := ""
var down_left := 0.
var chain := 0                  # which punch of the series the next one continues
var chain_left := 0.
var clicks := 0                 # quick clicks still owed a punch
var kick_left := 0.             # a second kick now sweeps the legs
var punch_held := false         # left button never let go since this punch began
var punch_age := 0.
var aim_spot := Vector3.ZERO    # where the fist or foot is going
var trail = null                # last place of the striking limb (BrawlMatch)
var blow := {}                  # last blow taken: part, dir, force, point (for the drawing)
var blow_id := 0
var prone := 0.                 # 1 = stretched out in a dive, back to 0 after landing
var fresh := 0.                 # short protection after standing up
var flash := 0.

# --- grabs
var carry = null                # Brawler or BrawlProp in the hands
var holder = null
var grip := 1.
var spin := 0.                  # spin time so far
var spin_angle := 0.
var spin_release := false
var release_left := 0.
var grab_held := false          # right button never let go since the catch
var wiggle_dir := Vector2.ZERO
var pinning = null
var pinned_by = null
var pin_escape := 0.
var lock_with = null
var lock_meter := 0.

# --- climbing
var climb_on = null
var climbers := []
var climb_leg := 1.
var climb_s := 0.
var climb_phi := 0.
var climb_phase := 0.
var climb_from := Transform3D.IDENTITY
var climb_pull := Vector2.ZERO
var stamina := 100.
var clinging := false
var hack := 0.
var pluck_from := Vector3.ZERO
var pluck_target = null
var stomp_at := Vector3.ZERO
var beam_end := Vector3.ZERO
var beam_on := false

func setup(new_mass:float,world_ref:float) -> void:
	ref_height=world_ref
	mass=new_mass
	h=height_for(mass)
	_retime()

func height_for(m:float) -> float:
	if not law.is_empty(): return law[0]*pow(maxf(m,.0001)/law[1],law[2])
	return ref_height*pow(maxf(m,.001)/100.,1./3.)

func _retime() -> void:
	tempo=clampf(pow(ref_height/h,.40),.42,1.7)

# Changing worlds or outgrowing one: what counts as normal speed moves along.
func set_reference(height:float) -> void:
	ref_height=height
	_retime()

func grow(share:float) -> void:
	mass*=1.+share*growth_rate

# --- small helpers -------------------------------------------------------------

func at() -> Vector2:
	return Vector2(position.x,position.z)

func radius() -> float:
	return .125*h

func pace() -> float:
	return vel.length()/(h*tempo)

# --- the space it takes up; long animals answer these their own way

func core(_from:Vector2) -> Vector2:
	return at()

func feet() -> Array:
	return ["foot_l","foot_r"]

func lying_line() -> Array:
	return [at(),at()+fall_dir*h*.95]

func lying_spot() -> Vector2:
	return at()+fall_dir*.45*h

func head_ground() -> Vector2:
	return at()+fall_dir*.88*h

func dir3(d:Vector2) -> Vector3:
	return Vector3(d.x,0,d.y)

func head_point() -> Vector3:
	return rig.point("head") if rig!=null else position+Vector3.UP*h*.93

func chest_point() -> Vector3:
	return rig.point("chest") if rig!=null else position+Vector3.UP*h*.72

func grounded() -> bool:
	return lift<=.001*h and lift_vel<=0.

func on_feet() -> bool:
	return not (state in OFF_FEET)

func lying() -> bool:
	return state=="down" or (state=="ko" and t>.6)

func alive() -> bool:
	return hp>0.

func bracing() -> bool:
	return state=="brace" and t>.05

func free_to_act() -> bool:
	return state in FREE and freeze<=0.

func data() -> Dictionary:
	return Moves.TABLE.get(move_name,{})

func limb_share(limb:String) -> float:
	if limb=="upper": return 2.*upper_share
	if limb=="lower": return 2.*(1.-upper_share)
	return 1.

func say(word:String,tone:="plain") -> void:
	if arena!=null: arena.word(self,word,tone)

func enter(next:String,name:="") -> void:
	if state=="stomp" and next!="stomp": _unpin()
	state=next
	move_name=name
	t=0.
	spent=false
	struck={}
	if next!="punch":
		combo=0
		clicks=0
	trail=null

func press(button:String) -> bool:
	if buffer.get(button,0.)<=0.: return false
	buffer[button]=0.
	return true

# --- one tick --------------------------------------------------------------------

func tick(dt:float) -> void:
	# Clicks during a swing are remembered until the next one can start.
	if intent.hits.has("punch") or not intent.held("punch"): punch_held=false
	if punch_held: punch_age+=dt
	if intent.hits.has("punch") and state=="punch": clicks=mini(clicks+1,3-combo)
	for b in intent.hits: buffer[b]=.36/minf(tempo,1.) if state in ["punch","kick"] else BUFFER
	intent.hits.clear()
	if freeze>0.:
		freeze-=dt
		return
	for b in buffer: buffer[b]=maxf(0.,buffer[b]-dt)
	for c in cooldown: cooldown[c]=maxf(0.,cooldown[c]-dt)
	counter=maxf(0.,counter-dt)
	dizzy=maxf(0.,dizzy-dt)
	harden=maxf(0.,harden-dt)
	fresh=maxf(0.,fresh-dt)
	flash=maxf(0.,flash-dt*6.)
	leg_wear=maxf(0.,leg_wear-.035*dt)
	chain_left=maxf(0.,chain_left-dt*tempo)
	kick_left=maxf(0.,kick_left-dt*tempo)
	prone=move_toward(prone,1. if state=="dive" else 0.,dt*tempo*(7. if state=="dive" else 3.4))
	sway=sway.move_toward(Vector2.ZERO,.25*dt)
	if state!="climb": stamina=minf(100.,stamina+16.*dt)
	var goal:=height_for(mass)
	if absf(goal-h)>.0005*h:
		h=lerpf(h,goal,1.-exp(-4.*dt))
		_retime()
	var own:=dt*tempo
	_balance(own)
	t+=own
	beam_on=false
	match state:
		"move": _move(dt,own)
		"brace": _brace(dt,own)
		"hurt": _hurt(dt,own)
		"teeter": _teeter(dt,own)
		"punch": _punch(dt,own)
		"push": _push(dt,own)
		"kick": _kick(dt,own)
		"grab": _grab(dt,own)
		"hold": _hold(dt,own)
		"held": _held(dt,own)
		"lock": _lock(dt,own)
		"dive": _dive(dt,own)
		"slide": _slide(dt,own)
		"stomp": _stomp(dt,own)
		"slam": _slam(dt,own)
		"cast": _cast(dt,own)
		"thrown": _thrown(dt,own)
		"fall": _falling(dt,own)
		"down": _down(dt,own)
		"rise": _rise(dt,own)
		"climb": _climb(dt,own)
		"shake": _shake(dt,own)
		"pluck": _pluck(dt,own)
		"eat": _eat(dt,own)
		"ko": vel=vel.move_toward(Vector2.ZERO,2.*h*own)
		"win": vel=vel.move_toward(Vector2.ZERO,6.*h*own)
		_: _own_state(dt,own)
	_integrate(dt,own)

# States that only some kinds of fighter have.
func _own_state(_dt:float,_own:float) -> void:
	pass

func _integrate(dt:float,own:float) -> void:
	if state in ["held","climb"]: return
	if lift>0. or lift_vel>0.:
		lift_vel-=GRAVITY*h*tempo*own
		lift+=lift_vel*dt
		if lift<=0.:
			lift=0.
			lift_vel=0.
	position.x+=vel.x*dt
	position.z+=vel.y*dt
	position.y=arena.ground(position)+lift if arena!=null else lift

func steer(speed:float,own:float,grip_:=1.) -> void:
	var want:=intent.move.limit_length(1.)
	if dizzy>0.: want=want.rotated(sin(t*5.+h)*.9*minf(1.,dizzy))
	var goal:=want*speed*h*tempo
	# Quick to start, quicker to stop: the body leans, the feet obey.
	var rate:=(13. if goal.length()<vel.length() else 9.)*grip_
	vel=vel.move_toward(goal,rate*h*tempo*own)

func turn_to(dir:Vector2,rate:float,own:float) -> void:
	if dir.length_squared()<.0001: return
	if tempo<.75: rate*=.30 if climbers.is_empty() else .16
	var step:=clampf(facing.angle_to(dir),-rate*own,rate*own)
	facing=facing.rotated(step).normalized()

func aim_dir() -> Vector2:
	var d:=Vector2(intent.aim.x,intent.aim.z)-at()
	return d.normalized() if d.length()>.02*h else facing

# --- balance ---------------------------------------------------------------------

func _balance(own:float) -> void:
	if state in ["fall","down","ko","held","thrown","climb"]:
		tilt=tilt.move_toward(Vector2.ZERO,2.5*own) if state in ["held","climb"] else tilt
		tilt_vel=Vector2.ZERO
		return
	if state=="rise":
		tilt=Vector2.ZERO
		tilt_vel=Vector2.ZERO
		return
	var m:=tilt.length()
	if state=="teeter":
		var out:=tilt/maxf(m,.001)
		tilt_vel+=out*(6.2*(m-.40))*own
		# Lean the other way; Shift digs the feet in.
		var fight:=maxf(0.,-intent.move.dot(out))*(8.6 if intent.held("brace") else 5.4)
		if intent.held("brace"): fight=maxf(fight,1.5)
		fight*=1.-.55*leg_wear
		tilt_vel-=out*fight*own
		tilt_vel-=tilt_vel*1.7*own
	else:
		var stiff:=22. if state=="brace" else 14.
		tilt_vel+=(-stiff*tilt-4.0*tilt_vel)*own
	tilt+=tilt_vel*own
	if tilt.length()>=FALL and not (state in NO_TEETER): start_fall(tilt,"lost")
	elif tilt.length()>TEETER and not (state in NO_TEETER) and state!="teeter" and state!="win":
		# A crushing blow throws the body flat; anything less leaves a moment to fight it.
		if tilt_vel.length()>3.9:
			start_fall(tilt_vel,"lost")
			return
		tilt_vel=tilt_vel.limit_length(1.15)
		_drop()
		enter("teeter")
		arena.note("teeter",self)

# A push on the balance: `kick` is planar, already weighted by mass.
func unbalance(kick:Vector2) -> void:
	if state in ["fall","down","ko","held","thrown","climb"]: return
	if harden>0.: kick*=.22
	if fresh>0.: kick*=.35
	tilt_vel+=kick*(1.+1.1*leg_wear)

func start_fall(dir:Vector2,kind:="lost") -> void:
	if state in ["fall","down","ko"]: return
	_drop()
	fall_dir=dir.normalized() if dir.length()>.001 else -facing
	fall_from=minf(tilt.length(),1.)
	fall_kind=kind
	enter("fall")
	arena.note("fall",self)

func _teeter(_dt:float,own:float) -> void:
	var out:=tilt.normalized()
	vel=vel.move_toward(out*.55*h*tempo,5.*h*tempo*own)
	if tilt.length()<.26:
		counter=1.3
		enter("move")
		say("버텼다!","good")
		arena.note("saved",self)

func _falling(_dt:float,own:float) -> void:
	vel=vel.move_toward(fall_dir*.35*h*tempo,4.*h*tempo*own)
	if t>=fall_time():
		tilt=Vector2.ZERO
		down_left={"lost":1.35,"thrown":1.2,"flop":1.7}.get(fall_kind,1.2)
		vel*=.25
		var ko:=hp<=0.
		enter("ko" if ko else "down")
		if ko: t=1.
		arena.body_landed(self)

func fall_time() -> float:
	return .34 if fall_kind=="thrown" else .62

# 0 upright .. 1 flat on the ground, for the drawn body and for contacts.
func lying_amount() -> float:
	match state:
		"fall":
			var k:=clampf(t/fall_time(),0.,1.)
			return lerpf(fall_from*.40,1.,k*k)
		"down": return 1.
		"ko": return 1.
		"rise": return 1.-smoothstep(0.,1.,t/rise_time())
	return 0.

func rise_time() -> float:
	return .75

func lie_down(dir:Vector2,time:float) -> void:
	# Straight onto the ground after a missed dive or slide.
	fall_dir=dir
	tilt=Vector2.ZERO
	tilt_vel=Vector2.ZERO
	prone=0.
	down_left=time
	enter("down")

func _down(_dt:float,own:float) -> void:
	vel=vel.move_toward(Vector2.ZERO,3.2*h*tempo*own)
	var shook:=_wiggle()
	if pinned_by!=null:
		var share:float=pinned_by.mass/mass
		if share>=.7:
			pin_escape+=own*.22+(.11/share if shook else 0.)
			if pin_escape<1.: return
		var top=pinned_by
		top._unpin()
		top.unbalance((top.at()-at()).normalized()*(3.6 if share>=.55 else 5.5)*(.6 if pin_escape<.05 and share>=.55 else 1.))
		top.enter("hurt")
		top.stun=.4
		say("밀쳐냈다!","good")
		down_left=0.
	down_left-=own/nimble+(.09 if shook else 0.)
	if down_left<=0.: enter("rise")

func _rise(_dt:float,_own:float) -> void:
	vel=Vector2.ZERO
	if t>=rise_time()*nimble:
		fresh=.45
		enter("move")

# True on each change of direction: shaking the stick breaks holds and pins.
func _wiggle() -> bool:
	var m:=intent.move
	if m.length()<.5: return false
	if wiggle_dir.length()>.5 and m.normalized().dot(wiggle_dir)>.35: return false
	wiggle_dir=m.normalized()
	return true

# --- walking and choosing a move ----------------------------------------------------

func _move(dt:float,own:float) -> void:
	run_time=run_time+own if intent.move.length()>.6 else 0.
	var speed:=lerpf(RUN,SPRINT,smoothstep(.5,1.2,run_time))
	if harden>0.: speed*=.6
	if not climbers.is_empty(): speed*=.8
	steer(speed,own)
	_face(own)
	if _act(): return
	if intent.held("brace") and climbers.is_empty(): enter("brace")

func _face(own:float) -> void:
	var aim:=aim_dir()
	look=look.slerp(aim,1.-exp(-14.*own)).normalized() if look.dot(aim)>-.95 else look.rotated(.2)
	if vel.length()>.18*h*tempo:
		var d:=vel.normalized()
		# Back away without turning the back on the target.
		turn_to(-d if d.dot(aim)<-.45 and pace()<RUN*1.12 else d,13.,own)
	else: turn_to(aim,11.,own)

func _brace(_dt:float,own:float) -> void:
	steer(.35,own)
	turn_to(aim_dir(),9.,own)
	look=facing
	if _act(): return
	if not intent.held("brace"): enter("move")

func _hurt(_dt:float,own:float) -> void:
	vel=vel.move_toward(Vector2.ZERO,3.4*h*tempo*own)
	if t>=stun: enter("move")

func _act() -> bool:
	if not grounded(): return false
	if state=="move" and intent.held("brace") and buffer.get("brace",0.)>0.:
		if not climbers.is_empty():
			press("brace")
			enter("shake")
			return true
		if pace()>=SLIDE_FROM:
			press("brace")
			facing=vel.normalized()
			enter("slide","slide")
			vel=facing*2.75*h*tempo
			arena.note("whoosh",self)
			return true
	if press("kick"):
		start_kick()
		return true
	if press("punch"):
		var prey=arena.downed_near(self)
		if prey!=null: start_stomp(prey)
		elif arena.small_target(self)!=null: start_trample(arena.small_target(self))
		else: start_punch()
		return true
	if press("grab"):
		if not climbers.is_empty(): start_pluck()
		else: start_grab()
		return true
	if press("eat") and arena.eat_near(self): return true
	if press("jump"):
		if not climbers.is_empty(): flop()
		else: start_dive()
		return true
	if press("slam"):
		if cooldown.slam<=0.:
			cooldown.slam=Moves.TABLE.slam.cooldown
			enter("slam","slam")
			return true
	for i in 2:
		var slot:String=["skill_a","skill_b"][i]
		if i<skills.size() and press(slot) and cooldown[slot]<=0.:
			cooldown[slot]=Moves.SKILLS[skills[i]].cooldown
			enter("cast",skills[i])
			return true
	return false

# Turn onto the enemy closest to the aim so a swing goes where it was meant to.
func _lock_on(reach:float) -> void:
	var aim:=aim_dir()
	var foe=arena.aimed_at(self,aim,reach)
	if foe!=null: aim=(arena.nearest_skin(self,foe).planar-at()).normalized()
	if aim.length()>.1: facing=aim
	look=facing

# --- strikes --------------------------------------------------------------------------

func start_punch() -> void:
	var next:=(combo if state=="punch" else (chain if chain_left>0. else 0))+1
	_lock_on(1.5)
	punch_held=intent.held("punch")
	punch_age=0.
	enter("punch",["jab","cross","hook"][(next-1)%3])
	combo=next
	chain_left=0.
	aim_spot=arena.aim_spot(self,data())
	arena.note("swing",self)

func _punch(_dt:float,own:float) -> void:
	var d:=data()
	_approach(d,own)
	# Still holding the first click once the fist is out: both palms follow it.
	if combo==1 and t>=d.hit and punch_held and punch_age>=Moves.PUSH_HOLD:
		enter("push","push")
		return
	if t>=d.hit and t<=d.until: arena.sweep(self,d)
	# A fist that found its mark flows on faster than one that hit air.
	var flow:float=d.until+(.02 if not struck.is_empty() else .09)
	if t>=flow and (buffer.get("punch",0.)>0. or clicks>0) and combo<3:
		press("punch")
		clicks=maxi(0,clicks-1)
		start_punch()
	elif t>=flow and press("kick"): start_kick()
	elif t>=d.until and _cancel(): return
	elif t>=d.end:
		var done:=combo
		enter("move")
		if done<3:
			chain=done
			chain_left=Moves.CHAIN

# The step that carries a blow to its mark: just as far as needed, or not at all.
func _approach(d:Dictionary,own:float) -> void:
	var foe=arena.aimed_at(self,facing,1.)
	var pace_:=0.
	if foe!=null and (t<d.hit or t<d.until and struck.is_empty()):
		var skin:Dictionary=arena.nearest_skin(self,foe)
		var far:float=skin.gap/h-float(d.get("ideal",.12))
		if far>0.: pace_=minf(far/maxf(d.hit-t,.05),3.2)
		turn_to((skin.planar-at()).normalized(),9.,own)
		look=facing
	vel=vel.move_toward(facing*pace_*h*tempo,(26. if pace_>0. else 12.)*h*tempo*own)
	if struck.is_empty() and t<=d.until: aim_spot=arena.aim_spot(self,d)

# A blocked or landed punch may flow into another move, a missed one may not.
func _cancel() -> bool:
	if struck.is_empty(): return false
	if buffer.get("grab",0.)>0. or buffer.get("jump",0.)>0. or buffer.get("slam",0.)>0.:
		enter("move")
		return _act()
	return false

# F: a front kick that shoves away, then a low spin at the legs. Fallen bodies get
# a boot, tiny ones are punted across the field.
func start_kick() -> void:
	var next:="trip" if state=="kick" and move_name=="kick" or kick_left>0. else "kick"
	if arena.small_target(self)!=null:
		next="punt"
		facing=(arena.small_target(self).at()-at()).normalized()
	elif arena.downed_near(self)!=null:
		next="boot"
		facing=(arena.nearest_skin(self,arena.downed_near(self)).planar-at()).normalized()
	else: _lock_on(1.7)
	look=facing
	kick_left=0.
	enter("kick",next)
	aim_spot=arena.aim_spot(self,data())
	arena.note("swing",self,1.6)

func _kick(_dt:float,own:float) -> void:
	var d:=data()
	_approach(d,own)
	if t>=d.hit and t<=d.until: arena.sweep(self,d)
	var flow:float=d.until+(.03 if not struck.is_empty() else .12)
	if t>=flow and move_name=="kick" and press("kick"): start_kick()
	elif t>=flow and move_name=="kick" and press("punch"): start_punch()
	elif t>=d.until and _cancel(): return
	elif t>=d.end:
		if move_name=="kick": kick_left=Moves.CHAIN
		enter("move")

func _push(_dt:float,own:float) -> void:
	var d:=data()
	steer(.75 if t>d.hit else .3,own)
	if intent.move.length()<.2: vel=vel.move_toward(facing*.55*h*tempo,5.*h*tempo*own)
	turn_to(aim_dir(),2.6,own)
	look=facing
	aim_spot=arena.aim_spot(self,d)
	if t>=d.hit and t<=d.until: arena.shove(self,d,own)
	if t>d.hit+.12 and (not intent.held("punch") or t>=d.until):
		enter("hurt")
		stun=.20

func start_dive() -> void:
	var dir:=intent.move.normalized() if intent.move.length()>.3 else aim_dir()
	var foe=arena.aimed_at(self,dir,2.6)
	if foe!=null: dir=(foe.at()-at()).normalized()
	facing=dir
	look=dir
	enter("dive","dive")
	vel=dir*2.7*h*tempo
	lift_vel=1.95*h*tempo
	arena.note("whoosh",self)

func _dive(_dt:float,_own:float) -> void:
	var d:=data()
	if (press("grab") or intent.held("grab")) and arena.try_climb(self,2.6,.50): return
	if t>=d.hit: arena.sweep(self,d)
	if state!="dive": return
	if t>.12 and grounded():
		if struck.is_empty():
			lie_down(facing,.62)
			arena.note("thud",self)
		else:
			enter("hurt")
			stun=.26
			vel*=.3

func _slide(_dt:float,own:float) -> void:
	var d:=data()
	vel=vel.move_toward(Vector2.ZERO,3.0*h*tempo*own)
	if t>=d.hit and t<=d.until: arena.sweep(self,d)
	if state!="slide": return
	if t>=d.end:
		if struck.is_empty(): lie_down(-facing,.38)
		else: enter("move")

func start_stomp(prey) -> void:
	facing=(prey.at()-at()).normalized() if prey.at().distance_to(at())>.05*h else facing
	look=facing
	enter("stomp","stomp")
	pinning=prey

# A giant many times taller squashes the ground where the small one stands.
func start_trample(prey) -> void:
	facing=(prey.at()-at()).normalized()
	look=facing
	enter("stomp","stomp")
	pinning=null
	var ahead:float=clampf(prey.at().distance_to(at()),.12*h,.42*h)
	stomp_at=position+dir3(facing)*ahead
	arena.mark_stomp(self,stomp_at,.14*h)

func _stomp(_dt:float,own:float) -> void:
	var d:=data()
	vel=vel.move_toward(Vector2.ZERO,8.*h*tempo*own)
	if pinning==null:
		# The telegraphed ground stomp winds up longer.
		if t>=.46 and not spent:
			spent=true
			arena.ground_stomp(self,stomp_at,.14*h)
		if t>=.86: enter("move")
		return
	var prey=pinning
	if not prey.lying() and t>d.until:
		_unpin()
		enter("move")
		return
	var gap:Vector2=prey.lying_spot()-at()
	if t<d.hit and gap.length()>.22*h: vel=gap.normalized()*1.8*h*tempo
	if t>=d.hit and not spent:
		spent=true
		if prey.lying():
			arena.stomp_hit(self,prey,d)
			if prey.pinned_by==null and prey.alive():
				prey.pinned_by=self
				prey.pin_escape=0.
	if spent and prey.pinned_by==self and intent.held("punch"):
		arena.pin_damage(self,prey,own)
		return
	if t>=d.end:
		_unpin()
		enter("move")

func _unpin() -> void:
	if pinning!=null and is_instance_valid(pinning) and pinning.pinned_by==self: pinning.pinned_by=null
	pinning=null

func _slam(_dt:float,own:float) -> void:
	var d:=data()
	vel=vel.move_toward(Vector2.ZERO,8.*h*tempo*own)
	if t>=d.hit and not spent:
		spent=true
		arena.ground_slam(self,d)
	if t>=d.end: enter("move")

func _cast(_dt:float,own:float) -> void:
	steer(.3,own)
	turn_to(aim_dir(),3.2,own)
	look=facing
	match move_name:
		"inhale":
			if t>.18 and t<1.45: arena.inhale(self,own)
			if t>=1.6: enter("move")
		"laser":
			if t>.32 and t<1.35:
				beam_on=true
				arena.laser(self,own)
			if t>=1.55: enter("move")
		"harden":
			if t>.25 and not spent:
				spent=true
				harden=4.
				tilt_vel=Vector2.ZERO
				arena.note("harden",self)
			if t>=.4: enter("move")
		"roar":
			if t>.28 and not spent:
				spent=true
				arena.roar(self)
			if t>=.75: enter("move")

# --- grabbing, holding, spinning --------------------------------------------------------

func start_grab() -> void:
	if arena.try_climb(self,Moves.CLIMB_REACH,.10): return
	_lock_on(1.5)
	enter("grab","grab")
	arena.note("swing",self)

func _grab(_dt:float,own:float) -> void:
	var foe=arena.aimed_at(self,facing,1.1)
	var step_in:=1.5 if t<Moves.GRAB.until and foe!=null and arena.nearest_skin(self,foe).gap>.12*h else 0.
	vel=vel.move_toward(facing*step_in*h*tempo,10.*h*tempo*own)
	if t>=Moves.GRAB.hit and t<=Moves.GRAB.until and arena.catch_something(self): return
	if t>=Moves.GRAB.end: enter("move")

func take(thing) -> void:
	carry=thing
	enter("hold")
	grip=1.
	spin=0.
	hack=0.
	spin_release=false
	grab_held=intent.held("grab")
	if thing.has_method("become_held"): thing.become_held(self)

func become_held(by) -> void:
	_drop()
	if climb_on!=null: _let_go()
	holder=by
	wiggle_dir=Vector2.ZERO
	vel=Vector2.ZERO
	lift=0.
	lift_vel=0.
	enter("held")

func carry_mass() -> float:
	return carry.mass if carry!=null else 0.

func light_load() -> bool:
	return carry_mass()<Moves.CARRY_RATIO*mass

func _hold(dt:float,own:float) -> void:
	if carry==null or not is_instance_valid(carry):
		carry=null
		enter("move")
		return
	var body:bool=carry.has_method("become_held")
	hack=maxf(0.,hack-own)
	if spin>0. or spin_release:
		_spinning(dt,own)
		return
	steer(1.25 if light_load() else .7,own)
	turn_to(aim_dir(),7. if light_load() else 4.,own)
	look=facing
	if body:
		grip-=own*(.13 if light_load() else .20)*(1.3-.3*limb_share("upper"))
		if grip<=0.:
			var foe=carry
			_drop()
			foe.vel=-foe.facing*.6*foe.h*foe.tempo
			unbalance(-facing*1.6)
			foe.say("빠져나왔다!","good")
			return
	if move_name=="headbutt":
		if t>=.14 and not spent:
			spent=true
			if body: arena.headbutt(self,carry)
		if t>=.46: move_name=""
	elif move_name=="knee":
		var d:=data()
		if t>=d.hit and not spent:
			spent=true
			if body: arena.knee(self,carry)
			if state!="hold": return
		if t>=d.end: move_name=""
	elif press("punch") and body:
		move_name="headbutt"
		t=0.
		spent=false
	elif press("kick") and body:
		if light_load():
			# Too small for a knee: dropped onto the foot and kicked away.
			var ball=carry
			_drop()
			ball.position=position+dir3(facing)*.30*h
			ball.fresh=0.
			start_kick()
			return
		move_name="knee"
		t=0.
		spent=false
	if press("eat"):
		if arena.eat_carried(self): return
	if press("jump"):
		_drop()
		return
	if not intent.held("grab"): grab_held=false
	if grab_held:
		if t>=Moves.SPIN_DELAY: _start_spin()
	elif press("grab"): _start_spin()

func _start_spin() -> void:
	spin=.001
	spin_release=false
	spin_angle=atan2(facing.x,facing.y)
	arena.note("whoosh",self)

func spin_rate() -> float:
	var load_:=clampf(carry_mass()/mass,.05,2.)
	return lerpf(4.,12.5,smoothstep(0.,1.6,spin))*clampf(1.15-.28*load_,.55,1.1)

func spin_charge() -> float:
	return smoothstep(.05,1.7,spin)

func _spinning(_dt:float,own:float) -> void:
	steer(.35,own)
	var before:=spin_angle
	spin+=own
	spin_angle+=spin_rate()*own
	facing=Vector2(sin(spin_angle),cos(spin_angle))
	look=facing
	if spin>.3: arena.spin_sweep(self)
	if carry==null: return
	if not spin_release and (not intent.held("grab") or spin>=Moves.SPIN_MAX):
		spin_release=true
		release_left=TAU
	if spin_release:
		# Let go as the load swings past the aim, at most one turn later.
		var want:=aim_dir()
		var goal:=atan2(want.x,want.y)
		var ahead:=fposmod(goal-before,TAU)
		release_left-=spin_angle-before
		if ahead<=spin_angle-before+.12 or release_left<=0.: _throw(want)

func _throw(dir:Vector2) -> void:
	var thing=carry
	var charge:=spin_charge()
	var weight:=clampf(pow(mass*limb_share("upper")/maxf(thing.mass,.01),.35),.6,1.6)
	var speed:=(1.7+2.6*charge)*weight
	carry=null
	if thing.has_method("become_thrown"): thing.become_thrown(self,dir*speed*h*tempo,(1.05+.75*charge)*h*tempo,charge)
	facing=dir
	look=dir
	if charge>.55: dizzy=1.7*charge
	spin=0.
	spin_release=false
	enter("hurt")
	stun=.18+.30*charge
	arena.note("throw",self)

func _drop() -> void:
	if carry!=null and is_instance_valid(carry):
		if carry.has_method("become_free"): carry.become_free()
	carry=null
	spin=0.
	spin_release=false
	if lock_with!=null:
		if lock_with.lock_with==self:
			lock_with.lock_with=null
			if lock_with.state=="lock": lock_with.enter("move")
		lock_with=null
	if state=="hold" or state=="lock": enter("move")

func become_free() -> void:
	holder=null
	lift=maxf(0.,position.y-arena.ground(position))
	lift_vel=0.
	if state=="held":
		fresh=.3
		enter("move")

func become_thrown(by,speed:Vector2,up:float,charge:float) -> void:
	holder=null
	lift=maxf(.05*h,position.y-arena.ground(position))
	vel=speed
	lift_vel=up
	fall_dir=speed.normalized()
	facing=-fall_dir
	enter("thrown","body")
	grip=charge
	struck={by.get_instance_id():true}
	pinned_by=null
	wiggle_dir=Vector2.ZERO
	arena.note("fly",self)

func _held(_dt:float,_own:float) -> void:
	if holder==null or not is_instance_valid(holder) or holder.carry!=self:
		become_free()
		return
	if _wiggle() and holder.spin<=0.:
		holder.grip-=.10*clampf(pow(mass/holder.mass,.5),.25,1.5)
	place_in_hands()

# Where the hands keep the caught body. The spinner holds it by the feet.
func place_in_hands() -> void:
	var by=holder
	if by==null: return
	var fwd:Vector3=dir3(by.facing)
	if by.has_method("jaw_spot"):
		# Dangling from an animal's jaws, not held in hands.
		position=by.jaw_spot()-Vector3.UP*.52*h
		facing=by.facing.orthogonal()
		look=facing
		return
	if by.light_load():
		position=by.rig.point("hand_r")-Vector3.UP*h*.55 if by.rig!=null else by.position+fwd*.5*by.h+Vector3.UP*.6*by.h
		if by.spin>0.: position=by.position+fwd*(.55*by.h)+Vector3.UP*.62*by.h
	elif by.spin>0.:
		var rise_:=smoothstep(0.,.5,by.spin)
		position=by.position+fwd*(.24*by.h+lerpf(.14,.05,rise_)*h)+Vector3.UP*lerpf(.02,.60,rise_)*by.h
	else: position=by.position+fwd*(.22*by.h+.16*h)
	facing=-by.facing
	look=facing

func _thrown(_dt:float,_own:float) -> void:
	arena.thrown_sweep(self)
	if state!="thrown": return
	if grounded() and t>.05:
		hurt_by(null,6.+9.*grip,Vector2.ZERO)
		if state=="ko" or state=="fall": return
		down_left=1.05+.5*grip
		tilt=Vector2.ZERO
		vel*=.55
		enter("down")
		arena.body_landed(self)

func _eat(_dt:float,own:float) -> void:
	steer(.4,own)
	if t>=.55: enter("move")

# Both grabbed at once: push forward and hammer the left button.
func start_lock(other) -> void:
	lock_with=other
	other.lock_with=self
	for f in [self,other]:
		f.enter("lock")
		f.lock_meter=0.
	arena.note("lock",self)

func _lock(_dt:float,own:float) -> void:
	var foe=lock_with
	if foe==null or not is_instance_valid(foe) or foe.lock_with!=self:
		lock_with=null
		enter("move")
		return
	var toward:Vector2=(foe.at()-at()).normalized()
	facing=toward
	look=toward
	var effort:=.35*maxf(0.,intent.move.dot(toward))*own
	if press("punch"): effort+=.10
	effort*=pow(mass/foe.mass,.5)*limb_share("upper")
	lock_meter+=effort
	var lead:float=lock_meter-foe.lock_meter
	vel=toward*clampf(lead,-1.,1.)*.8*h*tempo
	if lead>=.6 or (t>3.5 and lead>0.):
		lock_with=null
		foe.lock_with=null
		foe.enter("hurt")
		foe.stun=.5
		foe.unbalance(toward*4.6)
		foe.vel=toward*1.2*foe.h*foe.tempo
		enter("move")
		counter=1.
		say("힘으로 이겼다!","good")
		arena.note("heavy",foe)

# --- climbing ------------------------------------------------------------------------------

func attach(big,leg:float,s:float,phi:float) -> void:
	_drop()
	climb_on=big
	climb_leg=leg
	climb_s=s
	climb_phi=phi
	climb_from=rig.global_transform if rig!=null else transform
	if not big.climbers.has(self): big.climbers.append(self)
	vel=Vector2.ZERO
	lift=0.
	lift_vel=0.
	tilt=Vector2.ZERO
	tilt_vel=Vector2.ZERO
	hack=0.
	enter("climb")
	say("매달렸다!","good")
	arena.note("grip",self)

func climb_zone() -> String:
	if climb_s<.17: return "ankle"
	if climb_s<.45: return "leg"
	if climb_s<.84: return "back"
	return "head"

func climb_spot() -> Dictionary:
	return climb_on.rig.climb_point(climb_leg,climb_s,climb_phi)

func _climb(dt:float,own:float) -> void:
	var big=climb_on
	if big==null or not is_instance_valid(big) or not big.climbers.has(self):
		_let_go()
		return
	hack=maxf(0.,hack-own)
	clinging=intent.held("brace")
	var zone:=climb_zone()
	var drain:=3.2
	climb_pull=Vector2.ZERO
	var moved:=0.
	if not clinging and move_name=="" :
		var stick:=intent.stick
		if zone=="head" and stick.y>-.3 and (absf(stick.x)>.3 or climb_s>.95):
			# Haul the head around: the whole giant sways that way.
			if intent.move.length()>.3:
				climb_pull=intent.move.normalized()
				big.pull_head(self,climb_pull,dt)
				drain=6.5
		else:
			var length:float=big.h*1.02
			moved=stick.y*1.15*h*own
			climb_s=clampf(climb_s+moved/length,.02,1.)
			var ring:float=big.rig.climb_radius(climb_s)
			climb_phi=wrapf(climb_phi+stick.x*.9*h*own/maxf(ring,.05*big.h),-PI,PI)
			climb_phase+=(absf(moved)+absf(stick.x)*.9*h*own)/(.22*h)
			if stick.length()>.3: drain=5.5
	if move_name=="":
		if press("punch"): _climb_strike("hack")
		elif press("eat"): _climb_strike("bite")
	elif t>=(.15 if move_name=="hack" else .24) and not spent:
		spent=true
		arena.climb_hit(self,big,move_name)
	if move_name!="" and t>=(.27 if move_name=="hack" else .60): move_name=""
	if big.state=="shake" and big.t>.22:
		drain=20. if clinging else 60.
		if not clinging and t>.2 and big.t>.42:
			fling(big,1.)
			say("떨어졌다!","bad")
			return
	stamina-=drain*dt*(1.35 if clinging and big.state!="shake" else 1.)
	if stamina<=0.:
		say("힘이 빠졌다!","bad")
		fling(big,.35)
		return
	if press("jump"):
		hop_off()
		return
	stick_to_body()

func _climb_strike(kind:String) -> void:
	move_name=kind
	t=0.
	spent=false

func stick_to_body() -> void:
	if climb_on==null or climb_on.rig==null: return
	var spot:=climb_spot()
	position=spot.pos
	var n:=Vector2(spot.normal.x,spot.normal.z)
	if n.length()>.05: facing=-n.normalized()
	look=facing

func hop_off() -> void:
	var dir:=intent.move if intent.move.length()>.3 else -facing
	var big=climb_on
	_let_go()
	enter("dive","dive")
	facing=dir.normalized()
	look=facing
	vel=facing*2.*h*tempo
	lift=maxf(0.,position.y-arena.ground(position))
	lift_vel=1.5*h*tempo
	if big!=null: struck[big.get_instance_id()]=true
	arena.note("whoosh",self)

func fling(big,force:float) -> void:
	var out:Vector2=(at()-big.at()).normalized()
	if out.length()<.1: out=-big.facing
	_let_go()
	lift=maxf(.02*h,position.y-arena.ground(position))
	vel=out*(1.2+1.4*force)*h*tempo
	lift_vel=(.4+1.0*force)*h*tempo
	fall_dir=out
	facing=-out
	enter("thrown","body")
	grip=.2*force
	struck={big.get_instance_id():true}

func _let_go() -> void:
	if climb_on!=null and is_instance_valid(climb_on): climb_on.climbers.erase(self)
	climb_on=null
	clinging=false
	climb_pull=Vector2.ZERO
	if state=="climb":
		lift=maxf(0.,position.y-arena.ground(position))
		enter("move")

# --- what the big one can do about it ------------------------------------------------------

func pull_head(_by,dir:Vector2,dt:float) -> void:
	if state in ["fall","down","ko","rise","held","thrown"]: return
	# The head is a long lever, so a small body can sway a huge one.
	# It builds up while the pull goes one way, so there is time to shake it off.
	sway=(sway+dir*.55*dt).limit_length(1.) if sway.dot(dir)>=0. else sway.lerp(Vector2.ZERO,minf(1.,4.*dt))
	tilt_vel+=dir*(3.2+7.0*sway.length()+4.5*leg_wear)*dt*tempo*(.25 if harden>0. else 1.)

func _shake(_dt:float,own:float) -> void:
	vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
	if t>=1.0: enter("move")

func start_pluck() -> void:
	var prey=null
	for c in climbers:
		if arena.can_pluck(self,c): prey=c
	enter("pluck")
	pluck_target=prey
	pluck_from=prey.position if prey!=null else position
	if prey!=null: prey.say("손이 온다! 움직여!","bad")

func _pluck(_dt:float,own:float) -> void:
	vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
	var prey=pluck_target
	if prey!=null and (not is_instance_valid(prey) or prey.climb_on!=self): prey=null
	if prey!=null and t<.34: pluck_from=pluck_from.lerp(prey.position,1.-exp(-9.*own))
	if t>=.60 and not spent:
		spent=true
		if prey!=null and prey.position.distance_to(pluck_from)<.095*h:
			prey._let_go()
			take(prey)
			arena.note("grip",self)
			return
	if t>=.85: enter("move")

func flop() -> void:
	tilt=-facing*.55
	start_fall(-facing,"flop")
	for c in climbers: c.say("깔린다! 뛰어내려!","bad")

# Remembered for the drawing: where the blow landed and which way it went.
func take_blow(part:String,dir:Vector2,force:float,point:Vector3) -> void:
	blow={"part":part,"dir":dir,"force":force,"point":point}
	blow_id+=1

# --- being hurt ----------------------------------------------------------------------------

func hurt_by(_by,amount:float,dir:Vector2) -> void:
	if state=="win" or amount<=0.: return
	hp=maxf(0.,hp-amount*hide)
	flash=1.
	if hp<=0. and state!="ko":
		if climb_on!=null: fling(climb_on,.4)
		if holder!=null:
			holder.carry=null
			holder=null
		if state in ["down","thrown"]:
			enter("ko")
			t=1.
		elif state!="fall": start_fall(dir if dir.length()>.1 else -facing)
		arena.note("ko",self)
