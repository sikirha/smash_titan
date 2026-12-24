extends "res://scripts/medieval/ruin_prop.gd"
# A tank, helicopter, jet or launcher in the giant's hand: to throw, to club with, or
# to bite into. It blows up where it lands.

var kind := ""

func seize(u,hero,stage_) -> void:
	stage=stage_
	kind=u.kind
	wide=u.r
	tree=true                   # carried in front, not overhead
	r=clampf(u.r*.6,.06*hero.h,.20*hero.h)
	mass=hero.mass*.05
	heft=hero.mass
	unit=hero.h/8.
	hull=99.
	material="mineral"
	tint=Color("#8d8f7a")
	worth=.035*hero.prime
	food=1.
	position=u.position
	u.node.transform=Transform3D(Basis.from_scale(u.node.scale),Vector3.ZERO)
	add_child(u.node)

func follow() -> void:
	if held_by==null: return
	var by=held_by
	var fwd:=Vector3(by.facing.x,0,by.facing.y)
	if by.spin>0.: position=by.position+fwd*(.5*by.h+r)+Vector3.UP*.62*by.h
	else: position=by.rig.point("hand_l").lerp(by.rig.point("hand_r"),.5)+fwd*r*.4
	rotation=Vector3(-.2,atan2(by.facing.x,by.facing.y)+.7,.15*sin(age*9.))

func burst(way:Vector2) -> void:
	if gone: return
	super.burst(way)
	stage.army.burst(Vector3(position.x,0,position.z),maxf(1.5*wide,.30*stage.hero.h),7.,true)

func feed(by) -> void:
	stage.army.fx.explosion(position,.8*r)
	super.feed(by)

func taste() -> String:
	return "와그작!"
