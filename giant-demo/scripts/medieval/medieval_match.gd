extends "res://scripts/brawl/brawl_match.gd"
# The fight rules with one thing added: whole buildings, trees and engines can be
# pulled out of the ground with R once the giant is big enough for them.

const Ruin := preload("res://scripts/medieval/ruin_prop.gd")
const HANDS := .78              # toughness the hands manage, in body heights
var rooted := {}                # what R would pull out right now

# The building or tree under the cursor, if the arms are up to it.
func rooted_choice(who) -> Dictionary:
	if world==null or world.stage==null or who!=world.stage.hero or who.h<1.6: return {}
	var cursor:=Vector2(who.intent.aim.x,who.intent.aim.z)
	var best:={}
	var score:=INF
	for t in world.near(who.at(),.75*who.h):
		if t.down or t.fall>=0. or t.soft or t.tough<.16*who.h or t.tough>HANDS*who.h or t.has("keep") or t.has("gate"): continue
		if t.h>(1.7 if t.has("home") else 3.2)*who.h: continue
		var off:Vector2=-world.offset(t,who.at())
		var gap:float=maxf(0.,off.length()-t.r-who.radius())
		if gap>.62*who.h: continue
		var turn_:float=absf(who.aim_dir().angle_to(t.at-who.at()))
		if turn_>1.2: continue
		var miss:float=maxf(0.,world.offset(t,cursor).length()-t.r)
		var s:float=gap/who.h+.5*turn_+.5*minf(3.,miss/who.h)
		if s<score:
			score=s
			best=t
	return {} if best.is_empty() else {"thing":best,"score":score}

func grab_choice(who) -> Dictionary:
	var found:Dictionary=super.grab_choice(who)
	rooted={}
	if not found.is_empty() and found.who is Brawler: return found
	var root:=rooted_choice(who)
	if root.is_empty(): return found
	if not found.is_empty():
		# Between a person and the house behind, the cursor decides.
		var cursor:=Vector2(who.intent.aim.x,who.intent.aim.z)
		var p=found.who
		var there:=Vector2(p.position.x,p.position.z)
		if there.distance_to(cursor)<=maxf(p.r+.12*who.h,world.offset(root.thing,cursor).length()): return found
	rooted=root.thing
	return {"kind":"take","who":root.thing,"dir":(root.thing.at-who.at()).normalized(),"root":true}

func catch_something(who) -> bool:
	if who!=world.stage.hero: return super.catch_something(who)
	var goal:=grab_choice(who)
	if not goal.has("root"): return super.catch_something(who)
	var t:Dictionary=goal.who
	var p:=Ruin.new()
	world.uproot(t)
	p.take_from(t,who,world)
	world.add_child(p)
	add_prop(p)
	world.dust(Vector3(t.at.x,.1*who.h,t.at.y),.3*t.tough)
	world.chips(Vector3(t.at.x,.2,t.at.y),.05*who.h,Color("#6d5638"),14,Vector2.ZERO)
	note("crumble",p,.9,p.position)
	who.say("뽑았다!","good")
	world.stage.razed(t)
	who.hold_kind="front"
	who.take(p)
	note("grip",who)
	return true
