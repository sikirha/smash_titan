extends RefCounted
# Keyboard and mouse to BrawlIntent. Letters follow the physical key, so the same
# fingers work with a Korean layout on.

# The keys of the first duel, with skills on the digits.
var keys := {KEY_R:"grab",KEY_E:"jump",KEY_Q:"brace",KEY_F:"eat",KEY_C:"drop",KEY_1:"slam",KEY_2:"skill_a",KEY_3:"skill_b"}
var mouse := {MOUSE_BUTTON_LEFT:"punch",MOUSE_BUTTON_RIGHT:"kick"}

# Layout of eras that have not moved over yet (Jurassic).
func use_first_layout() -> void:
	keys={KEY_E:"eat",KEY_F:"slam",KEY_Q:"skill_a",KEY_R:"skill_b",KEY_SPACE:"jump",KEY_SHIFT:"brace"}
	mouse={MOUSE_BUTTON_LEFT:"punch",MOUSE_BUTTON_RIGHT:"grab"}

func event(e:InputEvent,intent) -> bool:
	if e is InputEventMouseButton:
		var b:String=mouse.get(e.button_index,"")
		if b=="": return false
		if e.pressed: intent.press(b)
		else: intent.release(b)
		return true
	if e is InputEventKey and not e.echo:
		var code:int=e.physical_keycode if e.physical_keycode else e.keycode
		if keys.has(code):
			if e.pressed: intent.press(keys[code])
			else: intent.release(keys[code])
			return true
	return false

func poll(intent,camera,hero,screen:Vector2) -> void:
	var s:=Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_D): s.x+=1.
	if Input.is_physical_key_pressed(KEY_A): s.x-=1.
	if Input.is_physical_key_pressed(KEY_W): s.y+=1.
	if Input.is_physical_key_pressed(KEY_S): s.y-=1.
	steer(intent,camera,s)
	aim(intent,camera,hero,screen)

func steer(intent,camera,s:Vector2) -> void:
	intent.stick=s
	intent.move=camera.to_world(s.limit_length(1.))

func aim(intent,camera,hero,screen:Vector2) -> void:
	var from:Vector3=camera.project_ray_origin(screen)
	var dir:Vector3=camera.project_ray_normal(screen)
	intent.ray_from=from
	intent.ray=dir
	var level:float=hero.position.y+hero.h*.35
	var far:float=hero.h*14.
	if dir.y<-.01 and (level-from.y)/dir.y<far: intent.aim=from+dir*((level-from.y)/dir.y)
	else:
		# Pointing at the sky: same bearing, at arm's length and beyond.
		var flat:=Vector3(dir.x,0,dir.z).normalized()
		intent.aim=hero.position+flat*hero.h*5.+Vector3.UP*hero.h
