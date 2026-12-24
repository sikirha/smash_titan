extends "res://scripts/brawl/brawl_prop.gd"
# Food and materials on the forest floor. Small next to the giant: walking over it
# is enough. Bigger: crack it open with a few blows, or lift it and throw or eat it.

var worth := .01                # kilograms it adds
var material := "wood"          # growth material it counts as
var special := 0.               # special ore inside
var rock := false               # a stone: to throw or to break open, not to eat
var hull := 1.                  # blows of an equal-sized giant it takes
var bit := false                # loose crumb that flies to the giant
var age := 0.
var wait := .4                  # a loose piece lies this long before it can be drawn in
var own := false                # flesh of the giant itself
var lost := false               # beaten out of the giant: only for others
var pulled := 0.                # seconds since the giant started drawing it in
var stage                       # Jurassic, told when something is eaten
var tint := Color.WHITE
var glow_node:Node3D

func loose() -> bool:
	return bit or lost or pulled>0.

func scrap() -> bool:
	return bit or lost

func hit_by(who,move:Dictionary) -> bool:
	if bit or who!=stage.hero: return false
	var power:float=move.get("power",1.)*clampf(who.h/(r*2.2),.15,3.)
	hull-=power*.42
	if hull>0.: stage.world.chips(position,r*.35,tint,4,who.facing)
	arena.note("crack",self,.5,position)
	if hull<=0.:
		_burst(who)
		stage.cracked()
	else: kick(who.facing*.35*who.h*who.tempo,.5*who.h*who.tempo)
	return true

# A body far bigger than this ran into it or stepped on it.
func crush(who) -> void:
	if stays(stage.hero) and not rock or "who" in self or "wide" in self: return
	arena.note("crack",self,.7,position)
	_burst(who)

func _burst(who) -> void:
	gone=true
	hide()
	stage.world.chips(position,r*.35,tint,8,who.facing)
	stage.world.spill(position,r,worth,material,special,tint)

# Left alone by the giant's pull: things on somebody's stall are stolen with F, and
# stones that fill a hand are for throwing.
func stays(hero) -> bool:
	if has_meta("good"): return hero.h<5.
	return rock and 2.*r>=.38*hero.h

func taste() -> String:
	return "냠!"

func feed(who) -> void:
	gone=true
	hide()
	stage.taken(self)
	if who==stage.hero: stage.absorb(worth,material,special,true)

func tick(dt:float) -> void:
	age+=dt
	if pulled<=0. or held_by!=null:
		super.tick(dt)
		return
	# Drawn in: a short hop into the chest.
	pulled+=dt
	var who=stage.hero
	var goal:Vector3=who.chest_point()
	var k:=smoothstep(0.,.30/who.tempo,pulled)
	position=position.lerp(goal,clampf(dt*(6.+30.*k),0.,1.))
	scale=Vector3.ONE*maxf(.2,1.-.7*k)
	if k>=1. or position.distance_to(goal)<.12*who.h:
		gone=true
		hide()
		stage.absorb(worth,material,special,false,own)
