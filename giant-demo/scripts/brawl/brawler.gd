extends Node3D
# One fighting giant: movement, balance, basic moves, grabs, climbing.
# It reads a BrawlIntent, never the keyboard, and leaves contact with others to
# BrawlMatch. All lengths scale with `h` and all times with `tempo`, so one body
# works at any size and in any era. Drawing belongs to `rig` (see README.md).

const Moves := preload("res://scripts/brawl/brawl_moves.gd")
const Intent := preload("res://scripts/brawl/brawl_intent.gd")

const RUN := 1.6                # body heights per second: a brisk run for animals and strangers
# How giants run, in body heights per second and seconds: [10 cm tall, 3.3 m tall].
# The bigger the body, the slower it covers its own length and the longer it takes
# to get going. Worlds without a size law of their own use the figures at PLAIN.
const START := [3.0,1.9]
const TOP := [5.5,3.2]
const SURGE := 1.5              # seconds to top speed at 10 cm
const TALL := 33.               # 3.3 m over 10 cm
const HUGE := 5.
const TITAN := 52.              # and past this, about in step with the body again
const PLAIN := .857
const PLAIN_SURGE := 2.5
const CHARGE_ON := .44          # energy at 75 % of top speed: the shoulder drops
const CHARGE_OFF := .22         # 65 %
const TEETER := .5              # lean at which the fight for balance starts
const FALL := 1.0
const GRAVITY := 7.2
const BUFFER := .20             # a press this early still counts
const FREE := ["move","brace"]
const RUSHING := ["move","arm","slide","coil"]
const OFF_FEET := ["fall","down","rise","held","thrown","climb","ko"]
const TUG_REST := .40            # arm's length to a held tail, in own heights
const SWING_LIMIT := 2.3        # heaviest body, in own weights, that can be swung by its tail
const NO_TEETER := ["leap","mount","fall","down","rise","held","thrown","climb","ko","dive","slide","ride","coil","finish"]
const HELD_AT := .62            # how firm a fresh hold on a living body is
const DAZE := 4.5               # own seconds out cold once a hold has been beaten full
const COIL := .07               # shortest crouch before a leap
const COIL_MAX := .38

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
var prime := 100.               # weight at full health; `mass` follows the health down from it
var shed := 0.                  # health lost since the last piece of flesh came off
var grace := 0.                 # untouchable for a moment after a burst of damage
var recent := []                # [time, amount] of the last blows
var age := 0.
var hide := 1.                  # share of damage that gets through the skin
var frail := 1.                 # how much more a stomp hurts this body
var own_scale := false          # quick or slow against its own full size, not the world's
var taker := Callable()         # takes in flesh in the era's own way instead of overfilling

# --- motion
var vel := Vector2.ZERO
var lift := 0.                  # height of the feet above the ground
var lift_vel := 0.
var facing := Vector2(0,1)
var look := Vector2(0,1)        # where the chest points
var rush := 0.                  # energy of the run: 0 just off, 1 at top speed
var charged := false            # shoulder down, runs into people (and trees) to hurt them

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
var hold_kind := "front"        # how the caught body is held: front, back or head
var pull_side := 0.             # hauling a body held from behind from side to side
var pull_sum := 0.
var swing_rate := 0.
var press_time := -1.           # how long the foot button is down while holding
var arm_wait := -1.             # left button down on the run: a punch or the outstretched arm
var leap_big = null             # jumping at a giant: who, and which part
var leap_part := {}
var leap_from := Vector3.ZERO
var leap_time := .4
var hand := 0                   # which fist comes down next
var off_left := 0.
var grab_held := false          # right button never let go since the catch
var want_tail := false          # reaching for the tail, not the body
var leap_guarded := false       # jumping into the open jaws of an animal
var tail_of = null              # animal whose tail is in the hands
var tugged_by = null
var trip_load := 0.             # how close its feet are to being tangled
var trips := 0
var wiggle_dir := Vector2.ZERO
var pinning = null
var pinned_by = null
var pin_escape := 0.
var rocked := Vector2.ZERO        # thrown about on the back of something that bucks (Tussle)
var harder := 0                 # blows that land harder after riding that out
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

# --- whom a series of blows is for
var mark_foe = null
var flung := 0.                 # knocked off its feet's own way: whatever it runs into suffers
var flung_by = null
var hit_by = null               # who last knocked it about, and when: they land on it if it goes down
var hit_at := -9.
var keen := false               # goes straight onto whoever it brings down
var squash := 0.                # pressed flat by a foot, springs back
var hop_harm := 1.              # share of the usual harm when a throw ends on the ground
var ground_at := 0.             # floor under the feet: the ground, or the rock stood on

# --- beaten senseless in someone's hands
var limp := 0.
var dazes := 0
var pummel := 0.                # fists taken while lying under someone, 1 = out
var wrecked := false            # thrown while out cold: whatever it hits does far more
var ending := false             # the last blow of a mount is on its way

# --- the leap
var dive_power := 1.
var dive_charge := 0.
var dive_run := 0.              # pace and energy of the run it started from
var dive_rush := 0.
var dive_high := 0.             # started this far above the ground, in own heights
var ride_on = null
var perching := false           # on the way onto a rock: that one is not hit

func setup(new_mass:float,world_ref:float) -> void:
	ref_height=world_ref
	mass=new_mass
	prime=new_mass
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
	if full(): gain(share*growth_rate*mass*.5)
	else: mass*=1.+share*growth_rate

# --- weight is life (BrawlMatch.full) ---------------------------------------------

func full() -> bool:
	return arena!=null and arena.full

# Health points and weight are the same thing seen twice: at zero health
# FLESH_FLOOR of the starting weight is left, above full health the body outgrows it.
func weigh() -> void:
	mass=prime*(Moves.FLESH_FLOOR+(1.-Moves.FLESH_FLOOR)*hp/max_hp)

func hp_cap() -> float:
	return max_hp*(2.6 if full() and not taker.is_valid() else 1.)

# Height that counts as normal for running and jumping.
func usual_height() -> float:
	return height_for(prime) if own_scale else ref_height

# Takes in flesh. One piece never makes more than a small part of the eater.
func gain(weight:float) -> void:
	if not alive(): return
	if taker.is_valid():
		taker.call(weight)
		return
	hp=minf(hp_cap(),hp+minf(weight,.08*mass)/(prime*(1.-Moves.FLESH_FLOOR))*max_hp)

# Damage without a blow: burning, being trodden on.
func drain(amount:float) -> void:
	if grace>0.: return
	shed+=minf(amount,hp)
	hp=maxf(0.,hp-amount)

# Lighter bodies run faster and jump higher, heavy ones slower and lower.
func swift() -> float:
	return clampf(pow(usual_height()/h,1.1),.38,1.7) if full() else 1.

# 0 for a 10 cm body, 1 for one of 3.3 m and more.
func _size_step() -> float:
	return clampf(log(h/.1)/log(TALL),0.,1.) if not law.is_empty() else PLAIN

func _own_pace(range_:Array) -> float:
	return lerpf(range_[0],range_[1],_size_step())/(tempo if not law.is_empty() else 1.)*swift()*_stride_of_giants()

# Past HUGE metres a stride grows slower than the body: 47 m/s at 30 m, not 96.
func _stride_of_giants() -> float:
	if law.is_empty() or h<=HUGE: return 1.
	return pow(HUGE/minf(h,TITAN),.4)*pow(TITAN/maxf(h,TITAN),.15)

# Pace (see pace()) of the first steps, at full speed, and right now.
func start_pace() -> float:
	return _own_pace(START)

func top_pace() -> float:
	return _own_pace(TOP)

func run_pace() -> float:
	return lerpf(start_pace(),top_pace(),rush)

# Full speed over the ground.
func top_speed() -> float:
	return top_pace()*h*tempo

func surge_time() -> float:
	if law.is_empty(): return PLAIN_SURGE*pow(maxf(.5,h/usual_height()),.2)
	return SURGE*pow(maxf(.5,h/.1),.2)

func running() -> bool:
	return pace()>=.85*start_pace()

# What the run adds to a clash, 0..1.3.
func zeal() -> float:
	return .6*minf(1.,pace()/start_pace())+.7*rush

# Energy builds while the feet keep up with the goal and goes when they do not:
# a wall, a sharp turn, letting go.
func _build_rush(goal:float,dt:float,own:float) -> void:
	var want:=intent.move
	var v:=pace()
	if want.length()<.7: rush=maxf(0.,rush-2.5*own)
	else:
		var along:=vel.normalized().dot(want.normalized()) if v>.05 else 1.
		if v>=.85*goal and along>.9: rush=minf(1.,rush+dt/maxf(.5,surge_time()-.25))
		elif v<.6*goal: rush=maxf(0.,rush-2.*own)
		if along<.9: rush=maxf(0.,rush-2.5*(1.-along)*own)
	var before:=charged
	charged=state=="move" and carry==null and rush>=(CHARGE_OFF if charged else CHARGE_ON) and facing.dot(vel.normalized())>.7
	if charged and not before: arena.note("whoosh",self,.7)

func spend_rush(left:=0.) -> void:
	rush*=left
	charged=charged and rush>=CHARGE_ON

func spring() -> float:
	return clampf(pow(usual_height()/h,.8),.6,1.7) if full() else 1.

# How far a leaning body really tips; the rest is taken up by hips and steps.
func lean_angle(m:float) -> float:
	return m*(.36+.27*minf(m,1.))

func _escape_burst(amount:float) -> void:
	recent.append([age,amount])
	recent=recent.filter(func(r): return age-r[0]<3.)
	var sum:=0.
	for r in recent: sum+=r[1]
	if sum<.42*max_hp or hp<=0.: return
	recent.clear()
	grace=1.2
	if holder!=null and holder.carry==self: holder._drop()
	if pinned_by!=null: pinned_by._unpin()
	down_left=minf(down_left,.1)
	say("탈출! 잠깐 무적","good")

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

# Where someone sitting on this fallen body sits, faces and strikes.
func seat() -> Dictionary:
	return {"at":at()+fall_dir*.60*h,"dir":fall_dir,"high":0.,"mark":head_point()}

# Can a rider of this share of its weight keep it down for a while?
func stays_pinned(share:float) -> bool:
	return share>=.7

func dir3(d:Vector2) -> Vector3:
	return Vector3(d.x,0,d.y)

func head_point() -> Vector3:
	return rig.point("head") if rig!=null else position+Vector3.UP*h*.93

func chest_point() -> Vector3:
	return rig.point("chest") if rig!=null else position+Vector3.UP*h*.72

# Let go somewhere in the air: from here on it falls.
func _aloft(least:float) -> void:
	ground_at=arena.floor_under(self)
	lift=maxf(least,position.y-ground_at)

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
	if state in ["stomp","mount"] and next!=state:
		_unpin()
		rocked=Vector2.ZERO
		harder=0
	if state=="tug" and next!="tug": _let_tail()
	if next!="mount": ending=false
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
	grace=maxf(0.,grace-dt)
	age+=dt
	dizzy=maxf(0.,dizzy-dt)
	harden=maxf(0.,harden-dt)
	fresh=maxf(0.,fresh-dt)
	flash=maxf(0.,flash-dt*6.)
	flung=maxf(0.,flung-dt*tempo)
	limp=maxf(0.,limp-dt*tempo)
	pummel=maxf(0.,pummel-.05*dt*tempo)
	squash=maxf(0.,squash-dt*1.6)
	leg_wear=maxf(0.,leg_wear-.035*dt)
	chain_left=maxf(0.,chain_left-dt*tempo)
	kick_left=maxf(0.,kick_left-dt*tempo)
	var flat:float=(1. if move_name!="smash" and move_name!="dropkick" else 0.) if state=="dive" else (.75 if state=="ride" else 0.)
	prone=move_toward(prone,flat,dt*tempo*(7. if state=="dive" else 3.4))
	sway=sway.move_toward(Vector2.ZERO,.25*dt)
	if state!="climb": stamina=minf(100.,stamina+16.*dt)
	if full(): weigh()
	if not state in RUSHING: spend_rush()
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
		"coil": _coil(dt,own)
		"dive": _dive(dt,own)
		"ride": _ride(dt,own)
		"roll": _roll(dt,own)
		"finish": _finish(dt,own)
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
		"arm": _arm_run(dt,own)
		"leap": _leap(dt,own)
		"mount": _mount(dt,own)
		"hammer": _hammer(dt,own)
		"tug": _tug(dt,own)
		"uplift": _uplift(dt,own)
		"ko": vel=vel.move_toward(Vector2.ZERO,2.*h*own)
		"win": vel=vel.move_toward(Vector2.ZERO,6.*h*own)
		_: _own_state(dt,own)
	_integrate(dt,own)

# States that only some kinds of fighter have.
func _own_state(_dt:float,_own:float) -> void:
	pass

func _integrate(dt:float,own:float) -> void:
	if state in ["held","climb","leap","mount","ride"]: return
	if arena!=null:
		# Off the edge of a rock the feet are in the air; onto one they are not.
		var below:=ground_at
		ground_at=arena.floor_under(self)
		if ground_at!=below and arena.perches(self): lift=maxf(0.,lift+below-ground_at)
	if lift>0. or lift_vel>0.:
		lift_vel-=GRAVITY*h*tempo*own
		lift+=lift_vel*dt
		if lift<=0.:
			lift=0.
			lift_vel=0.
	position.x+=vel.x*dt
	position.z+=vel.y*dt
	position.y=(ground_at if arena!=null else 0.)+lift

func steer(speed:float,own:float,grip_:=1.) -> void:
	var want:=intent.move.limit_length(1.)
	if dizzy>0.: want=want.rotated(sin(t*5.+h)*.9*minf(1.,dizzy))
	var goal:=want*speed*h*tempo
	# Quick to start, quicker to stop: the body leans, the feet obey.
	var rate:=(13. if goal.length()<vel.length() else 11.)*grip_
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
	if state in ["fall","down","ko","held","thrown","climb","leap","mount","ride"]:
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
		# Lean the other way; bracing digs the feet in.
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
	if state in ["fall","down","ko","held","thrown","climb","leap","ride","finish"] or grace>0.: return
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
		down_left={"lost":1.35,"thrown":1.2,"flop":1.7,"tackled":1.6}.get(fall_kind,1.2)
		vel*=.25
		var ko:=hp<=0.
		enter("ko" if ko else "down")
		if ko: t=1.
		arena.body_landed(self)

func fall_time() -> float:
	return .34 if fall_kind=="thrown" else (.42 if fall_kind=="tackled" else .62)

# 0 upright .. 1 flat on the ground, for the drawn body and for contacts.
func lying_amount() -> float:
	match state:
		"fall":
			var k:=clampf(t/fall_time(),0.,1.)
			return lerpf(lean_angle(fall_from)/(PI*.5),1.,k*k)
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
	if limp>0.: return
	var shook:=_wiggle()
	if pinned_by!=null:
		var share:float=pinned_by.mass/mass
		if stays_pinned(share):
			pin_escape+=pin_strain(own,share,shook)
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

# How fast someone held down works loose.
func pin_strain(own:float,share:float,shook:bool) -> float:
	return own*.22+(.11/share if shook else 0.)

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
	var speed:=run_pace()
	if harden>0.: speed*=.6
	if not climbers.is_empty(): speed*=.8
	steer(speed,own)
	_build_rush(speed,dt,own)
	_face(own)
	if arm_wait>=0.:
		# Down on the run: let go at once for a punch, keep holding to stretch the arm out.
		arm_wait+=dt
		if not intent.held("punch"):
			arm_wait=-1.
			start_punch()
		elif arm_wait>.15:
			arm_wait=-1.
			if running(): start_arm()
			else: start_punch()
		return
	if _act(): return
	if intent.held("brace") and climbers.is_empty(): enter("brace")

func _face(own:float) -> void:
	var aim:=aim_dir()
	look=look.slerp(aim,1.-exp(-14.*own)).normalized() if look.dot(aim)>-.95 else look.rotated(.2)
	if vel.length()>.18*h*tempo:
		var d:=vel.normalized()
		# Back away without turning the back on the target.
		turn_to(-d if d.dot(aim)<-.45 and pace()<start_pace()*1.12 else d,13.,own)
	else: turn_to(aim,11.,own)

func _brace(_dt:float,own:float) -> void:
	steer(.35,own)
	turn_to(aim_dir(),9.,own)
	look=facing
	if _act(): return
	if not intent.held("brace"):
		if full() and arena.rising(self): enter("uplift")
		else: enter("move")

func _hurt(_dt:float,own:float) -> void:
	# Pushed off balance the feet follow the lean instead of standing nailed down.
	vel=vel.move_toward(tilt*1.5*h*tempo,3.4*h*tempo*own)
	if t>=stun and limp<=0.: enter("move")

func _act() -> bool:
	if not grounded(): return false
	if full(): return _act_full()
	if state=="move" and intent.held("brace") and buffer.get("brace",0.)>0.:
		if not climbers.is_empty():
			press("brace")
			enter("shake")
			return true
		if running():
			press("brace")
			start_slide()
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
	return _act_skill()

func _act_skill() -> bool:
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

func start_slide() -> void:
	facing=vel.normalized()
	# Feet go for the nearest leg, not for the gap between two.
	var foe=arena.aimed_at(self,facing,2.4)
	if foe!=null and not foe.lying():
		var skin:Dictionary=arena.nearest_skin(self,foe)
		var leg:Vector2=skin.planar-at()
		if absf(facing.angle_to(leg))<(1.05 if skin.gap<.9*h else .5): facing=leg.normalized()
	look=facing
	enter("slide","slide")
	# The run goes on in the slide: its speed and its energy.
	vel=facing*maxf(1.1*pace(),start_pace())*h*tempo
	charged=false
	arena.note("whoosh",self,1.+.5*rush)

# The keys of the first duel: the right button is the foot (kick, tackle on the run,
# stomp on the fallen), R takes hold of whatever is in reach.
func _act_full() -> bool:
	if state=="move" and intent.held("brace") and buffer.get("brace",0.)>0. and not climbers.is_empty():
		press("brace")
		enter("shake")
		return true
	if press("kick"):
		var prey=_meant(arena.downed_near(self))
		if prey!=null: start_stomp(prey)
		elif running() and state=="move" and _meant(arena.small_target(self))==null: start_slide()
		else: start_kick()
		return true
	if press("punch"):
		var prey=_meant(arena.downed_near(self,.95))
		var small=_meant(arena.small_target(self))
		if prey!=null: start_hammer(prey)
		elif small!=null: start_trample(small)
		elif state=="move" and intent.held("punch") and intent.move.length()>.6 and running(): arm_wait=0.
		else: start_punch()
		return true
	if press("grab"):
		if not climbers.is_empty():
			start_pluck()
			return true
		return arena.catch_charge(self) or start_reach()
	if press("eat") and arena.eat_near(self): return true
	if press("jump"):
		if not climbers.is_empty(): flop()
		else: start_dive()
		return true
	return _act_skill()

# Somebody lying or tiny next to the feet, unless the cursor is on someone standing.
func _meant(prey):
	if prey==null: return null
	var foe=arena.pick_target(self,aim_dir(),1.2)
	return prey if foe==null or foe==prey or foe.lying() or foe.h*2.2<h else null

# R: only when something is there to take. Giants are jumped at where the cursor
# points, the fallen are sat on, everyone and everything else goes into the hands.
func start_reach() -> bool:
	var what:Dictionary=arena.grab_choice(self)
	if what.is_empty(): return false
	match what.kind:
		"climb":
			leap_big=what.who
			leap_part=what.part
			leap_from=position
			var goal:Vector3=leap_big.rig.climb_point(leap_part.leg,leap_part.s,leap_part.phi).pos
			leap_time=clampf(.22+.13*goal.distance_to(position)/h,.28,.75)
			var to:=Vector2(goal.x,goal.z)-at()
			if to.length()>.05*h: facing=to.normalized()
			look=facing
			leap_guarded=leap_big.has_method("guards") and leap_big.guards(self)
			enter("leap","leap")
			arena.note("whoosh",self)
		"mount":
			start_mount(what.who)
			arena.note("whoosh",self)
		_:
			facing=what.dir
			look=facing
			want_tail=what.get("part","")=="tail"
			enter("grab","grab")
			arena.note("swing",self)
	return true

func _leap(_dt:float,own:float) -> void:
	var big=leap_big
	if big==null or not is_instance_valid(big) or big.lying() or big.state in ["fall","ko"]:
		_fall_short()
		return
	var k:=clampf(t/leap_time,0.,1.)
	var goal:Vector3=big.rig.climb_point(leap_part.leg,leap_part.s,leap_part.phi).pos
	position=leap_from.lerp(goal,k)+Vector3.UP*sin(PI*k)*.22*h
	vel=Vector2(goal.x-leap_from.x,goal.z-leap_from.z)/maxf(leap_time,.1)*tempo
	_aloft(0.)
	if k<1.: return
	if leap_guarded:
		leap_big=null
		big.swat(self)
	else: attach(big,leap_part.leg,leap_part.s,leap_part.phi)

func _fall_short() -> void:
	leap_big=null
	enter("dive","dive")
	_plain_leap()
	lift=maxf(.01*h,position.y-ground_at)
	lift_vel=0.

# --- on top of a fallen body ---------------------------------------------------------

func mount_spot(prey) -> Vector2:
	return prey.seat().at

var mount_force := 1.
var mount_hop := .38

func start_mount(prey) -> void:
	mount_force=dive_power if state in ["dive","ride"] else 1.
	mount_hop=.06 if state=="ride" else .38
	enter("mount","pound")
	pinning=prey
	leap_from=position
	leap_time=clampf(.20+.14*mount_spot(prey).distance_to(at())/h,.22,.5)
	off_left=0.

func _mount(dt:float,_own:float) -> void:
	var prey=pinning
	if prey==null or not is_instance_valid(prey) or prey.state!="down" or spent and prey.pinned_by!=self:
		vel=Vector2.ZERO
		enter("move")
		return
	var place:Dictionary=prey.seat()
	var spot:Vector2=place.at
	var k:=clampf(t/leap_time,0.,1.) if not spent else 1.
	var flat:=Vector2(leap_from.x,leap_from.z).lerp(spot,k)
	position=Vector3(flat.x,0.,flat.y)
	position.y=arena.ground(position)+sin(PI*k)*mount_hop*h+place.high*k
	position+=dir3(rocked)*.12*h+Vector3.UP*.05*h*rocked.length()
	facing=facing.slerp(place.dir,1.-exp(-14.*dt)).normalized() if facing.dot(place.dir)>-.95 else facing.rotated(.2)
	look=facing
	lift=0.
	vel=Vector2.ZERO
	ground_at=arena.ground(position)
	if not spent:
		if k<1.: return
		spent=true
		prey.pinned_by=self
		prey.pin_escape=0.
		t=1.
		arena.pound(self,prey,.6*maxf(1.,mount_force))
		mount_force=1.
		say("올라탔다!","good")
		return
	if ending:
		# Both fists, from as high as they go.
		if t>=.38 and not struck.has("end"):
			struck["end"]=true
			prey.limp=0.
			arena.finish(self,prey,prey.seat().mark)
		if t>=.80:
			ending=false
			vel=-facing*1.1*h*tempo
			enter("move")
		return
	# Fists come down one after the other for as long as the button is worked.
	var d:=data()
	if t<d.end:
		if t>=d.hit and not struck.has("pound"):
			struck["pound"]=true
			arena.pound(self,prey,1.)
	elif press("punch"):
		t=0.
		hand=1-hand
		struck.clear()
		arena.note("swing",self)
	off_left=off_left+dt if intent.move.length()>.6 else minf(0.,off_left)
	# Leaning against a buck is no wish to get off, nor is letting go of the key a little late.
	if "tussle" in prey and prey.tussle!=null and (prey.tussle.what!="" or prey.tussle.after>0.): off_left=-.45
	if prey.limp>0. and press("jump"):
		ending=true
		t=0.
		struck.clear()
		arena.note("swing",self,1.8)
		return
	if press("jump") or press("kick") or press("grab") or off_left>.5:
		vel=(intent.move if intent.move.length()>.3 else -facing).normalized()*1.2*h*tempo
		buffer.erase("punch")
		clicks=0
		enter("move")

func start_hammer(prey) -> void:
	var spot:Vector2=arena.nearest_skin(self,prey).planar
	if spot.distance_to(at())>.05*h: facing=(spot-at()).normalized()
	look=facing
	enter("hammer","hammer")
	aim_spot=Vector3(spot.x,prey.position.y+.10*prey.h,spot.y)
	leap_big=prey
	arena.note("swing",self,1.4)

func _hammer(_dt:float,own:float) -> void:
	var d:=data()
	var prey=leap_big
	var gap:Vector2=Vector2(aim_spot.x,aim_spot.z)-at()
	vel=vel.move_toward(facing*(clampf((gap.length()/h-.34)/maxf(d.hit-t,.05),0.,3.6) if t<d.hit else 0.)*h*tempo,30.*h*tempo*own)
	if t>=d.hit and not spent:
		spent=true
		if prey!=null and is_instance_valid(prey) and prey.lying() and gap.length()<.62*h: arena.pound(self,prey,1.2)
	if t>=d.end: enter("move")

# Straightening up under someone in the air.
func _uplift(_dt:float,own:float) -> void:
	vel=vel.move_toward(Vector2.ZERO,8.*h*tempo*own)
	if t>=.42: enter("move")

# --- running with the arm stretched out ------------------------------------------------

func start_arm() -> void:
	enter("arm","arm")
	arena.note("whoosh",self)

func _arm_run(_dt:float,own:float) -> void:
	var want:=intent.move.normalized() if intent.move.length()>.3 else Vector2.ZERO
	# Runs past on the side of the arm, so that the arm and not the chest gets there.
	var mark=arena.aimed_at(self,want,2.6) if want!=Vector2.ZERO else null
	if mark!=null and mark.h<h*Moves.CLIMB_RATIO and struck.is_empty():
		var to:Vector2=mark.at()-at()
		var ahead:float=to.dot(want)
		var right:=Vector2(-want.y,want.x)
		if ahead>.1*h and absf(to.dot(right))<.6*h:
			want=(want*ahead+right*(to.dot(right)-.27*h)).normalized()
	vel=vel.move_toward((want if want!=Vector2.ZERO else facing)*1.04*run_pace()*h*tempo,9.*h*tempo*own)
	_build_rush(run_pace(),_dt,own)
	if vel.length()>.1*h*tempo: turn_to(vel.normalized(),9.,own)
	look=facing
	if want==Vector2.ZERO or not intent.held("punch") or t>.25 and pace()<.5*start_pace():
		enter("move")
		return
	if press("jump"): start_dive()
	elif press("kick"): start_slide()

# Turn onto the enemy the blow is for, whichever way the body stood. Within a series
# the same one is kept until the cursor clearly points at somebody else.
func _lock_on(reach:float) -> void:
	var aim:=aim_dir()
	var foe=arena.pick_target(self,aim,reach)
	if foe!=mark_foe and (state in ["punch","kick"] or chain_left>0. or kick_left>0.) and _marked(reach):
		var off:=absf(aim.angle_to(arena.nearest_skin(self,mark_foe).planar-at()))
		if foe==null or off<.35+absf(aim.angle_to(arena.nearest_skin(self,foe).planar-at())): foe=mark_foe
	mark_foe=foe
	if foe!=null: aim=(arena.nearest_skin(self,foe).planar-at()).normalized()
	if aim.length()>.1: facing=aim
	look=facing

func _marked(reach:float) -> bool:
	var f=mark_foe
	return f!=null and is_instance_valid(f) and f.alive() and not (f.state in ["ko","held","thrown","climb"]) and arena.nearest_skin(self,f).gap<reach*h

# The one a swing under way is meant for.
func swing_at(reach:float):
	return mark_foe if _marked(reach) and not has_method("guards") else arena.aimed_at(self,facing,reach)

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
	var foe=swing_at(1.)
	var pace_:=0.
	if foe!=null and (t<d.hit or t<d.until and struck.is_empty()):
		var skin:Dictionary=arena.nearest_skin(self,foe)
		var room:float=skin.gap
		# Animals are long: what counts is the part this blow can get at.
		if foe.has_method("guards"): room=Vector2(aim_spot.x,aim_spot.z).distance_to(at())-radius()
		# Still short once the limb is out: keep walking into it.
		var far:float=room/h-float(d.get("ideal",.12))+.07*clampf((t-d.hit)/.05,0.,1.)
		if far>0.: pace_=minf(far/maxf(d.hit-t,.05),3.2)
		# Too close for a straight limb: a small step back first.
		elif far<-.04: pace_=maxf(far/maxf(d.hit-t,.08),-1.1)
		turn_to((skin.planar-at()).normalized(),9.,own)
		look=facing
	vel=vel.move_toward(facing*pace_*h*tempo,(26. if pace_!=0. else 12.)*h*tempo*own)
	if struck.is_empty() and t<=d.until: aim_spot=arena.aim_spot(self,d)

# A blocked or landed punch may flow into another move, a missed one may not.
func _cancel() -> bool:
	if struck.is_empty(): return false
	if buffer.get("grab",0.)>0. or buffer.get("jump",0.)>0. or buffer.get("slam",0.)>0.:
		enter("move")
		return _act()
	return false

# A front kick that shoves away, then a low spin at the legs. Fallen bodies get
# a boot, tiny ones are punted across the field.
func start_kick() -> void:
	var next:="trip" if state=="kick" and move_name=="kick" or kick_left>0. else "kick"
	var small=_meant(arena.small_target(self))
	var prey=_meant(arena.downed_near(self))
	if small!=null:
		next="punt"
		mark_foe=small
		facing=(small.at()-at()).normalized()
	elif prey!=null:
		next="boot"
		mark_foe=prey
		facing=(arena.nearest_skin(self,prey).planar-at()).normalized()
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
	turn_to((arena.nearest_skin(self,mark_foe).planar-at()).normalized() if _marked(.6) else aim_dir(),2.6 if not _marked(.6) else 7.,own)
	look=facing
	aim_spot=arena.aim_spot(self,d)
	if t>=d.hit and t<=d.until: arena.shove(self,d,own)
	if t>d.hit+.12 and (not intent.held("punch") or t>=d.until):
		enter("hurt")
		stun=.20

# --- the leap -----------------------------------------------------------------------------
# A short crouch, then off the ground with open arms. A tap goes low and fast, holding
# the button gathers for a high jump that comes down on somebody. The run, the crouch
# and the height it starts from all go into the blow.

func start_dive() -> void:
	dive_rush=rush
	dive_high=_height_up()
	_aim_dive()
	dive_run=maxf(0.,vel.dot(facing)/(h*tempo))
	dive_charge=0.
	enter("coil","coil")
	arena.note("swing",self,.6)

# How far the feet are above the open ground, in own heights.
func _height_up() -> float:
	return maxf(0.,position.y-arena.ground(position))/h

# The stick says where to, the cursor when there is none. Somebody close by is
# leapt at from any side, unless the stick points away from them.
func _aim_dive() -> void:
	var led:=intent.move.length()>.3
	var dir:=intent.move.normalized() if led else aim_dir()
	var foe=arena.pick_target(self,dir,2.6)
	mark_foe=null
	if foe!=null and not (led and absf(dir.angle_to(foe.at()-at()))>1.75):
		mark_foe=foe
		dir=(foe.at()-at()).normalized()
	facing=dir
	look=dir

func _coil(_dt:float,own:float) -> void:
	vel=vel.move_toward(facing*.75*dive_run*h*tempo,8.*h*tempo*own)
	if t<COIL: return
	dive_charge=clampf((t-.14)/(COIL_MAX-.14),0.,1.)
	if intent.held("jump") and t<COIL_MAX: return
	_leap_off()

func _leap_off() -> void:
	_aim_dive()
	var charge:=dive_charge
	enter("dive","dive")
	dive_charge=charge
	dive_power=(1.+.55*dive_rush)*(1.+.5*charge)*(1.+.8*clampf(dive_high,0.,1.))
	var ahead:=maxf(3.*clampf(swift(),.75,1.3),dive_run)
	lift_vel=lerpf(1.75,3.1,charge)*h*tempo*spring()
	if charge>.2 and mark_foe!=null:
		# As far as it takes to come down on them.
		var air:=2.*lift_vel/(GRAVITY*h*tempo)
		ahead=lerpf(ahead,clampf((mark_foe.at().distance_to(at())/h-.10)/maxf(air,.1),.5,3.6),smoothstep(.2,.5,charge))
	perching=false
	if mark_foe==null and arena.perches(self):
		# A rock under the cursor: onto its top.
		var rock:Dictionary=arena.world.ledge_at(self,Vector2(intent.aim.x,intent.aim.z))
		if not rock.is_empty():
			perching=true
			var to:Vector2=rock.at-at()
			var g:=GRAVITY*h*tempo
			var rise_:float=maxf(0.,rock.h-ground_at)
			lift_vel=maxf(lift_vel,sqrt(2.*g*tempo*(rise_+.10*h)))
			var air:=(lift_vel+sqrt(maxf(0.,lift_vel*lift_vel-2.*g*tempo*rise_)))/(g*tempo)
			facing=to.normalized()
			look=facing
			ahead=clampf(to.length()/(maxf(air,.05)*h*tempo),.3,3.6)
	vel=facing*ahead*h*tempo
	spend_rush()
	arena.note("whoosh",self,1.+charge)

# A leap that was not gathered: off a body, or a jump at one that fell away.
func _plain_leap() -> void:
	dive_charge=0.
	dive_run=0.
	dive_rush=0.
	dive_high=_height_up()
	dive_power=1.+.8*clampf(dive_high*.7,0.,1.)
	mark_foe=null
	perching=false

func _dive(_dt:float,own:float) -> void:
	var d:=data()
	if full() and not has_method("guards"):
		if intent.move.length()>.3 and vel.length()>.2*h*tempo:
			# A little say in where it goes.
			var turn_:=clampf(vel.angle_to(intent.move),-1.1*own,1.1*own)
			vel=vel.rotated(turn_)
			facing=facing.rotated(turn_).normalized()
			look=facing
		if move_name=="dive":
			if (press("grab") or intent.held("grab")) and (arena.try_climb(self,2.6,.50) or arena.air_grab(self)): return
			if press("punch"):
				_change_leap("smash")
				lift_vel=minf(lift_vel,-.6*h*tempo)
				return
			if press("kick"):
				_change_leap("dropkick")
				vel=facing*maxf(vel.length(),3.2*h*tempo)
				lift_vel=maxf(lift_vel,.5*h*tempo)
				return
		if lift_vel<0. and lift<.40*h:
			# Coming down on somebody who lies there.
			var prey=arena.downed_near(self,.30)
			if prey!=null and prey.state=="down" and prey.pinned_by==null and prey.h*2.2>h and (prey.lying_spot()-at()).dot(facing)>-.35*h and move_name!="dropkick":
				start_mount(prey)
				return
	elif (press("grab") or intent.held("grab")) and arena.try_climb(self,2.6,.50): return
	if t>=d.hit and not perching: arena.sweep(self,d)
	if state!="dive": return
	if t>.12 and grounded(): _come_down()

func _change_leap(name:String) -> void:
	var foe=arena.pick_target(self,aim_dir(),1.2)
	enter("dive",name)
	perching=false
	if foe!=null:
		facing=(foe.at()-at()).normalized()
		vel=facing*vel.length()
	look=facing
	mark_foe=foe
	arena.note("swing",self,1.4)

func _come_down() -> void:
	if move_name=="dropkick":
		lie_down(-facing,.30)
		arena.note("thud",self)
	elif move_name=="smash":
		if struck.is_empty(): arena.note("land",self,.5*clampf(dive_power,.6,1.4))
		enter("hurt")
		stun=.34 if struck.is_empty() else .20
		vel*=.2
	elif not struck.is_empty():
		enter("hurt")
		stun=.26
		vel*=.3
	elif ground_at>arena.ground(position)+.05*h:
		enter("move")
		vel*=.25
	elif full() and intent.move.length()>.5:
		facing=intent.move.normalized()
		look=facing
		vel=facing*maxf(1.5*h*tempo,.8*vel.length())
		enter("roll")
	else:
		lie_down(facing,.62)
		arena.note("thud",self)

# Over the shoulder and onto the feet again.
func _roll(_dt:float,own:float) -> void:
	vel=vel.move_toward(facing*start_pace()*h*tempo,6.*h*tempo*own)
	if t>=.42: enter("move")

# Arms round the body that is going over, down with it and on top of it.
func start_ride(foe) -> void:
	var from:=position
	enter("ride","ride")
	ride_on=foe
	leap_from=from
	vel=Vector2.ZERO
	lift=0.
	lift_vel=0.
	arena.note("grip",self)

func _ride(_dt:float,_own:float) -> void:
	var foe=ride_on
	if foe==null or not is_instance_valid(foe) or not (foe.state in ["fall","down"]):
		ride_on=null
		ground_at=arena.floor_under(self)
		lift=maxf(0.,position.y-ground_at)
		enter("hurt")
		stun=.15
		return
	if foe.state=="down":
		ride_on=null
		start_mount(foe)
		return
	var k:=smoothstep(0.,1.,foe.lying_amount())
	var seat_:Dictionary=foe.seat()
	var flat:Vector2=(foe.core(at())-facing*(foe.radius()+.42*h)).lerp(seat_.at,k)
	var high:float=lerpf(maxf(leap_from.y,foe.position.y+.06*h),foe.position.y+seat_.high+.05*h,k)
	position=leap_from.lerp(Vector3(flat.x,high,flat.y),smoothstep(0.,.14,t))

# --- what ends it ---------------------------------------------------------------------------

# Out cold: no more struggling until it wears off. Heroes only ever bend.
func start_daze(time:=DAZE) -> void:
	if team==0 or limp>0. or not alive(): return
	limp=time/(1.+.25*dazes)
	dazes+=1
	pummel=0.
	say("기절!","good")
	arena.note("daze",self,1.,head_point())

# Up with the limp body in the arms, and its head into the ground.
func start_finish() -> void:
	enter("finish","spike")
	lift_vel=2.5*h*tempo*clampf(1.15-.15*carry_mass()/mass,.75,1.)
	vel=facing*.5*h*tempo
	arena.note("whoosh",self,1.6)

func _finish(_dt:float,own:float) -> void:
	if not spent:
		if carry==null or not is_instance_valid(carry):
			enter("move")
			return
		if t>.1 and grounded():
			spent=true
			t=1.
			var prey=carry
			carry=null
			prey.holder=null
			prey.lift=0.
			prey.limp=0.
			prey.position=position+dir3(facing)*.42*h
			prey.position.y=arena.ground(prey.position)
			prey.vel=Vector2.ZERO
			prey.lie_down(facing,1.8)
			arena.finish(self,prey,prey.position+Vector3.UP*.08*prey.h)
		return
	vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
	if t>=1.42: enter("move")

func _slide(_dt:float,own:float) -> void:
	var d:=data()
	vel=vel.move_toward(Vector2.ZERO,3.0*h*tempo*own)
	if t>=d.hit and t<=d.until: arena.sweep(self,d)
	if state!="slide": return
	if t>=d.end:
		spend_rush()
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
	if spent and prey.pinned_by==self and (intent.held("kick") if full() else intent.held("punch")):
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
	if want_tail and foe!=null and foe.has_method("guards"):
		var tip:Vector3=foe.rig.point("tail_grip")
		var to:=Vector2(tip.x,tip.z)-at()
		step_in=1.5 if to.length()>.35*h and t<Moves.GRAB.until else 0.
		if to.length()>.2*h: turn_to(to.normalized(),12.,own)
	vel=vel.move_toward(facing*step_in*h*tempo,10.*h*tempo*own)
	if t>=Moves.GRAB.hit and t<=Moves.GRAB.until and arena.catch_something(self): return
	if t>=Moves.GRAB.end: enter("move")

func take(thing) -> void:
	carry=thing
	enter("hold")
	grip=HELD_AT if full() and thing.has_method("take_blow") and not has_method("guards") else 1.
	spin=0.
	hack=0.
	spin_release=false
	grab_held=intent.held("grab")
	press_time=-1.
	pull_side=0.
	pull_sum=0.
	swing_rate=0.
	if not thing.has_method("take_blow"): hold_kind="front"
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

# Blows into a held body: the bar over its head runs out, and then it hangs there.
func squeeze(amount:float) -> void:
	var prey=carry
	if prey==null or not prey.has_method("take_blow"): return
	grip=minf(1.,grip+amount/(1.+.35*prey.dazes))
	if grip>=1.: prey.start_daze()

func carry_mass() -> float:
	return carry.mass if carry!=null else 0.

func light_load() -> bool:
	return carry_mass()<Moves.CARRY_RATIO*mass

func _hold(dt:float,own:float) -> void:
	if carry==null or not is_instance_valid(carry):
		carry=null
		enter("move")
		return
	var body:bool=carry.has_method("take_blow")
	hack=maxf(0.,hack-own)
	if spin>0. or spin_release:
		_spinning(dt,own)
		return
	if full():
		_hold_full(dt,own,body)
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

# Everything a full pair of hands can do with the keys of the first duel.
func _hold_full(dt:float,own:float,body:bool) -> void:
	var light:=light_load()
	# A body in the arms is felt: the heavier, the slower the feet and the turn.
	var load_:=carry_mass()/mass
	var free_:=clampf(1.25-.45*load_,.30,1.)
	steer((.85*start_pace() if light else .7*swift()*free_),own)
	if body and not light and carry.limp<=0.: vel+=carry.intent.move*1.4*minf(load_,1.6)*h*tempo*own
	var before:=facing
	var aim:=aim_dir()
	turn_to(aim,12. if light else (2.4 if hold_kind=="back" else 4.)*free_,own)
	look=facing
	swing_rate=lerpf(swing_rate,before.angle_to(facing)/maxf(own,.0001),.3)
	if body and carry.limp<=0.:
		if grip>=1.: grip=.75 if carry.team==0 else HELD_AT      # it has come to again
		grip-=own*(.10 if light else (.11 if hold_kind=="back" else .15))*(1.3-.3*limb_share("upper"))
		if grip<=0.:
			var foe=carry
			_drop()
			foe.vel=facing*.6*foe.h*foe.tempo
			unbalance(-facing*1.6)
			foe.say("빠져나왔다!","good")
			return
	# A small captive follows the cursor round and clubs whoever is in the way.
	if light and absf(swing_rate)>3.2:
		arena.spin_sweep(self)
		if carry==null or state!="hold": return
	if hold_kind=="back" and body and _haul(aim,own): return
	match move_name:
		"headbutt","knee","face":
			var d:=data()
			if t>=d.hit and not spent:
				spent=true
				match move_name:
					"headbutt": arena.headbutt(self,carry)
					"knee": arena.knee(self,carry)
					"face": arena.face_hit(self,carry)
				if state!="hold": return
			if t>=d.end: move_name=""
		"club":
			var d:=data()
			if t<=d.until: _approach(d,own)
			if t>=d.hit and t<=d.until: arena.club(self,d)
			if state!="hold": return
			if t>=d.end: move_name=""
		_:
			if press("punch"):
				move_name=("face" if hold_kind=="head" else "headbutt") if body else "club"
				if body and light: move_name="face"
				hand=1-hand
				t=0.
				spent=false
				struck={}
				if not body:
					mark_foe=arena.pick_target(self,aim,1.2)
					arena.note("swing",self,1.5)
				return
	if not intent.held("grab"): grab_held=false
	# The foot button: a tap is a knee, holding it winds up for the spinning throw.
	if press("kick"): press_time=0.
	elif press_time>=0.:
		press_time+=dt
		if press_time>=Moves.SPIN_DELAY and intent.held("kick"):
			press_time=-1.
			_start_spin()
			return
		if not intent.held("kick"):
			press_time=-1.
			if not body: _toss(aim)
			elif light:
				var ball=carry
				_drop()
				ball.position=position+dir3(facing)*.30*h
				ball.fresh=0.
				start_kick()
			else:
				move_name="knee"
				t=0.
				spent=false
			return
	if body and press("jump"):
		if carry.limp>0. and not light:
			start_finish()
			return
		if not light: say("아직 버틴다! 더 때려서 기절시키자","plain")
	if press("eat") and arena.eat_carried(self): return
	if press("drop"): _drop()
	elif not grab_held and press("grab"): _toss(aim)

func _toss(dir:Vector2) -> void:
	spin=.8 if "food" in carry else .35
	_throw(dir)

# Held from behind: big pulls of the cursor to either side take the feet away.
func _haul(aim:Vector2,own:float) -> bool:
	pull_sum=maxf(0.,pull_sum-.22*own)
	var off:=facing.angle_to(aim)
	if absf(off)<.40 or signf(off)==pull_side: return false
	pull_side=signf(off)
	pull_sum+=.36*clampf(sqrt(mass*limb_share("upper")/carry.mass),.45,1.6)
	var side:=facing.rotated(pull_side*PI*.5)
	carry.take_blow("chest",side,.55,carry.chest_point())
	arena.note("swing",self,1.2)
	if pull_sum<1.: return false
	var foe=carry
	_drop()
	foe.hurt_by(self,8.,Vector2.ZERO)
	foe.mark_blow(self)
	foe.start_fall(side)
	enter("hurt")
	stun=.22
	say("잡아 넘어뜨렸다!","good")
	arena.note("heavy",foe,1.)
	return true

# --- a tail in the hands ------------------------------------------------------------------

# The animal stays on its feet at the other end: it runs, turns and bites while the
# holder digs in, hauls it off balance, or gets it off the ground and swings it.
func start_tug(big) -> void:
	enter("tug")
	tail_of=big
	big.tugged_by=self
	grip=1.
	hack=0.
	grab_held=intent.held("grab")
	press_time=-1.
	pull_side=0.
	pull_sum=0.
	say("꼬리를 잡았다!","good")
	arena.note("grip",self)

func _let_tail() -> void:
	if tail_of!=null and is_instance_valid(tail_of) and tail_of.tugged_by==self: tail_of.tugged_by=null
	tail_of=null

func braced_tug() -> bool:
	return state=="tug" and intent.held("brace")

func _tug(dt:float,own:float) -> void:
	var big=tail_of
	if big==null or not is_instance_valid(big) or big.tugged_by!=self or not big.on_feet():
		enter("move")
		return
	var dug_in:=intent.held("brace")
	hack=maxf(0.,hack-own)
	steer(.12 if dug_in else .85*swift(),own)
	var hold_at:Vector3=big.rig.point("tail_grip")
	var span:=Vector2(hold_at.x,hold_at.z)-at()
	var gap:=span.length()
	var out:=span/gap if gap>.01*h else facing
	# Always at the tip side of the hands, facing up the tail toward the body.
	var trunk:Vector2=(big.at()-at()).normalized()
	var ahead_:=span.dot(trunk)
	if ahead_<.18*h:
		arena._shift(self,-trunk*minf(.18*h-ahead_,3.*h*tempo*dt))
		out=trunk
	facing=facing.rotated(clampf(facing.angle_to(out),-9.*own,9.*own)).normalized()
	look=facing
	# The arms are a rope: whoever weighs more, or stands firmer, moves less.
	var mine:=mass*(3.2 if dug_in else 1.1)
	var give:float=mine/(mine+big.mass)
	var stretch:=gap-TUG_REST*h
	var taut:=clampf(stretch/(.25*h),0.,1.)
	if stretch>0.:
		var by:=minf(stretch,7.*h*tempo*dt)
		arena._shift(self,out*by*(1.-give))
		arena._shift(big,-out*by*give)
		big.vel-=out*maxf(0.,big.vel.dot(out))*give*minf(1.,7.*own)
		# The nose swings away from whoever hauls at the other end.
		var away:Vector2=(big.at()-at()).normalized()
		big.facing=big.facing.rotated(clampf(big.facing.angle_to(away),-1.,1.)*give*3.*taut*own).normalized()
	if dug_in and taut>.2: big.tangle(own*2.*give*smoothstep(.10,.80,big.stride_share()))
	grip-=own*(.05+.11*taut*clampf(sqrt(big.mass/mass),.5,1.8))*(.75 if dug_in else 1.)
	if grip<=0. or gap>1.7*h:
		say("꼬리를 놓쳤다!","bad")
		enter("move")
		unbalance(-facing*1.3)
		return
	if dug_in and _haul_tail(big,own): return
	if big.trip_load>=1.:
		_topple(big,(big.facing*.8+big.facing.orthogonal()*(1. if big.facing.cross(out)>0. else -1.)*.6).normalized(),"버텨서 넘어뜨렸다!")
		return
	if press("punch") and hack<=0.:
		# One hard jerk: breaks off whatever it was about to do.
		hack=.60
		grip-=.05
		big.vel-=out*1.5*give*big.h*big.tempo
		big.unbalance(-out*2.4*give)
		big.take_blow("tail",-out,.6,hold_at)
		big.hurt_by(self,2.5,Vector2.ZERO)
		arena.note("hit",big,.6,hold_at)
		if give>.25 and big.state in ["windup","punch","charge","cast"]:
			big.enter("hurt")
			big.stun=.40
			say("끊었다!","good")
		return
	if not intent.held("grab"): grab_held=false
	if press("kick"): press_time=0.
	elif press_time>=0.:
		press_time+=dt
		if press_time>=Moves.SPIN_DELAY and intent.held("kick"):
			press_time=-1.
			if big.mass>SWING_LIMIT*mass: say("너무 무겁다! 때려서 깎자","bad")
			else:
				enter("move")
				take(big)
				hold_kind="tail"
				_start_spin()
				return
		elif not intent.held("kick"):
			press_time=-1.
			enter("move")
			start_kick()
			return
	if press("jump"):
		enter("move")
		start_dive()
	elif press("drop") or not grab_held and press("grab"): enter("move")

# Big pulls of the cursor from side to side, feet dug in.
func _haul_tail(big,own:float) -> bool:
	pull_sum=maxf(0.,pull_sum-.16*own)
	var off:=facing.angle_to(aim_dir())
	if absf(off)<.40 or signf(off)==pull_side: return false
	pull_side=signf(off)
	var side:=facing.rotated(pull_side*PI*.5)
	pull_sum+=.36*clampf(sqrt(mass*limb_share("upper")/big.mass),.35,1.6)*(1.+.5*big.stride_share()+.8*big.tilt.length())
	big.take_blow("tail",side,.6,big.rig.point("tail_grip"))
	big.unbalance(side*1.1)
	arena.note("swing",self,1.2)
	if pull_sum+.5*big.trip_load<1.: return false
	_topple(big,side,"꼬리를 당겨 넘어뜨렸다!")
	return true

func _topple(big,dir:Vector2,word_:String) -> void:
	enter("move")
	big.trip_load=0.
	big.trips+=1
	big.hurt_by(self,7.,Vector2.ZERO)
	big.mark_blow(self)
	big.start_fall(dir)
	say(word_,"good")
	arena.note("heavy",big,1.)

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
	if not spin_release and (not intent.held("kick" if full() else "grab") or spin>=Moves.SPIN_MAX):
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
	_aloft(0.)
	lift_vel=0.
	if state=="held":
		fresh=.3
		if limp>0.:
			enter("move")
			start_fall(facing)
			return
		enter("move")

func become_thrown(by,speed:Vector2,up:float,charge:float) -> void:
	holder=null
	_aloft(.05*h)
	vel=speed
	lift_vel=up
	fall_dir=speed.normalized()
	facing=-fall_dir
	enter("thrown","body")
	grip=charge
	hop_harm=1.
	wrecked=limp>0.
	limp=0.
	struck={by.get_instance_id():true}
	pinned_by=null
	wiggle_dir=Vector2.ZERO
	arena.note("fly",self)

func _held(_dt:float,_own:float) -> void:
	if holder==null or not is_instance_valid(holder) or holder.carry!=self:
		become_free()
		return
	if limp<=0. and _wiggle() and holder.spin<=0. and holder.state!="finish":
		holder.grip-=(.10 if team==0 or not holder.full() or holder.has_method("guards") else .035)*clampf(pow(mass/holder.mass,.5),.25,1.5)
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
	if by.state=="finish":
		position=by.position+fwd*(.24*by.h+.10*h)+Vector3.UP*.10*by.h
		facing=-by.facing
		look=facing
		return
	if by.light_load() and by.spin<=0.:
		position=by.rig.point("hand_r")-Vector3.UP*h*.55 if by.rig!=null else by.position+fwd*.5*by.h+Vector3.UP*.6*by.h
	elif by.spin>0. and by.hold_kind=="head":
		# By the head: the feet fly outward.
		var rise_:=smoothstep(0.,.5,by.spin)
		position=by.position+fwd*(.29*by.h+.90*h)+Vector3.UP*lerpf(.02,.60,rise_)*by.h
	elif by.spin>0.:
		var rise_:=smoothstep(0.,.5,by.spin)
		position=by.position+fwd*(.24*by.h+lerpf(.14,.05,rise_)*h)+Vector3.UP*lerpf(.02,.60,rise_)*by.h
	else: position=by.position+fwd*(.22*by.h+.16*h)
	facing=by.facing if by.hold_kind=="back" and by.spin<=0. else -by.facing
	look=facing

func _thrown(_dt:float,_own:float) -> void:
	arena.thrown_sweep(self)
	if state!="thrown": return
	if grounded() and t>.05:
		hurt_by(null,(6.+9.*grip)*hop_harm,Vector2.ZERO)
		wrecked=false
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
	if full() and t>.3 and press("kick"):
		# A foot in the belly breaks it up.
		lock_with=null
		foe.lock_with=null
		foe.enter("hurt")
		foe.stun=.42
		arena.kick_off(self,foe,toward)
		enter("hurt")
		stun=.16
		return
	var lead:float=lock_meter-foe.lock_meter
	vel=toward*clampf(lead,-1.,1.)*.8*h*tempo
	if lead>=.6 or (t>(2.2 if full() else 3.5) and lead>0.):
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
		# Animals lose and win this their own way.
		if foe.has_method("outmuscled"): foe.outmuscled(self,toward)
		if has_method("overran"): call("overran",foe)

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
	if climb_leg==3. and climb_s<.42: return "tail"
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
			var ring:float=big.rig.climb_radius(climb_s,climb_leg)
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
	if big.has_method("tangle") and _hang_on_feet(big,zone,own): return
	if press("jump"):
		hop_off()
		return
	stick_to_body()

# Dead weight on a walking leg or a swinging tail: the animal's own stride trips it.
func _hang_on_feet(big,zone:String,own:float) -> bool:
	if not (zone in ["ankle","leg","tail"]) or not big.on_feet(): return false
	var weight:=clampf(sqrt(mass/big.mass),.05,1.2)
	var load_:float=big.stride_share()*(.12+.62*weight+.35*absf(big.turn_rate))*(1.+big.tilt.length())
	big.tangle(own*load_*(1. if clinging else .22)*(.75 if big.h>h*2.5 else 1.))
	if big.trip_load<1.: return false
	var side:Vector2=big.facing.orthogonal()*(1. if big.facing.cross(at()-big.at())>0. else -1.)
	big.trip_load=0.
	big.trips+=1
	big.hurt_by(self,6.,Vector2.ZERO)
	big.start_fall((big.facing*.65+side*.68).normalized())
	say("발을 걸었다!" if zone!="tail" else "꼬리에 매달려 넘어뜨렸다!","good")
	arena.note("heavy",big,1.2)
	return state!="climb"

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
	_plain_leap()
	facing=dir.normalized()
	look=facing
	vel=facing*2.*h*tempo
	ground_at=arena.floor_under(self)
	lift=maxf(0.,position.y-ground_at)
	lift_vel=1.5*h*tempo
	if big!=null: struck[big.get_instance_id()]=true
	arena.note("whoosh",self)

func fling(big,force:float) -> void:
	var out:Vector2=(at()-big.at()).normalized()
	if out.length()<.1: out=-big.facing
	_let_go()
	_aloft(.02*h)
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
		_aloft(0.)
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
func mark_blow(by) -> void:
	hit_by=by
	hit_at=arena.clock

func take_blow(part:String,dir:Vector2,force:float,point:Vector3) -> void:
	blow={"part":part,"dir":dir,"force":force,"point":point}
	blow_id+=1

# --- being hurt ----------------------------------------------------------------------------

func hurt_by(_by,amount:float,dir:Vector2) -> void:
	if state=="win" or amount<=0. or grace>0.: return
	if full():
		shed+=minf(hp,amount*hide)
		hp=maxf(0.,hp-amount*hide)
		_escape_burst(amount*hide)
	else: hp=maxf(0.,hp-amount*hide)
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
