extends Node3D
# Something to pick up: rocks to throw, food to eat. Weighs in the fighters' units.

const Moves := preload("res://scripts/brawl/brawl_moves.gd")

var arena
var mass := 8.
var r := .8
var food := 0.
var vel := Vector3.ZERO
var held_by = null
var thrower = null
var charge := 0.
var resting := true
var gone := false
var strength := 3

func become_held(by) -> void:
	held_by=by
	resting=false
	vel=Vector3.ZERO

func become_free() -> void:
	held_by=null
	thrower=null

func become_thrown(by,speed:Vector2,up:float,how:float) -> void:
	held_by=null
	thrower=by
	charge=how
	vel=Vector3(speed.x*1.25,up*.75,speed.y*1.25)

func kick(planar:Vector2,up:float) -> void:
	wake()
	vel=Vector3(planar.x,up,planar.y)

func wake() -> void:
	resting=false

func tick(dt:float) -> void:
	if held_by!=null or resting: return
	vel.y-=30.*dt
	position+=vel*dt
	rotate(Vector3(vel.z,0,-vel.x).normalized() if vel.length()>.2 else Vector3.RIGHT,vel.length()/maxf(r,.1)*dt*.7)
	var floor_:float=arena.ground(position)+r
	if thrower!=null: _hits()
	if position.y<=floor_:
		position.y=floor_
		if vel.y<-4.: arena.note("knock",self,clampf(mass/20.,.2,1.),position)
		vel.y=absf(vel.y)*.28
		var flat:=Vector2(vel.x,vel.z).move_toward(Vector2.ZERO,14.*dt+Vector2(vel.x,vel.z).length()*.12)
		vel=Vector3(flat.x,vel.y,flat.y)
		if vel.length()<.8:
			vel=Vector3.ZERO
			resting=true
			thrower=null
	if arena.world!=null: arena.world.limit(self)

var h:
	get: return r*2.
var tempo := 1.

func _hits() -> void:
	var flat:=Vector2(vel.x,vel.z)
	if flat.length()<3.: return
	for f in arena.fighters:
		if f==thrower or f.state in ["held","ko"] or f.climb_on!=null: continue
		if Vector2(position.x,position.z).distance_to(f.at())>f.radius()+r: continue
		if position.y>f.position.y+f.h*(.35 if f.lying() else 1.05): continue
		var d:Dictionary=Moves.TABLE.rock
		# The stone borrows the arm that threw it.
		var scale_:=clampf(sqrt(mass/14.),.35,1.5)*lerpf(.7,1.35,charge)
		arena.strike(thrower,f,d,flat.normalized(),scale_,clampf((position.y-f.position.y)/f.h,.05,1.))
		vel=Vector3(-vel.x*.25,4.,-vel.z*.25)
		thrower=null
		return
	if arena.world!=null and arena.world.smash(position,r,.9*sqrt(mass/14.),flat.normalized(),thrower):
		vel*=.3
		thrower=null

func follow() -> void:
	if held_by==null: return
	var by=held_by
	var fwd:=Vector3(by.facing.x,0,by.facing.y)
	if by.spin>0.: position=by.position+fwd*(.5*by.h+r)+Vector3.UP*.62*by.h
	elif by.rig!=null: position=by.rig.point("hand_l").lerp(by.rig.point("hand_r"),.5)+Vector3.UP*r*.3
	else: position=by.position+fwd*.4*by.h+Vector3.UP*.6*by.h

func say(_a,_b="") -> void:
	pass
