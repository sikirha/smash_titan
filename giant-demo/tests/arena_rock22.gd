extends SceneTree

const DT:=1./60.
var failures:=0
var checks:=0

func _initialize(): run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	failures+=int(not ok)
	print("PASS " if ok else "FAIL ",label)

func run():
	var game=load("res://arena.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	for mode in [0,7]:
		game.start_game(mode)
		await physics_frame
		game.set_process(false)
		game.set_physics_process(false)
		var rock=game.field.rock
		var a=game.fighters[0]
		a.configure(400.,Vector2.RIGHT)
		a.position=Vector3(0.,0.,3.)
		rock.position=a.position+Vector3(.95,game.field.ROCK_RADIUS,0.)
		if mode==0:
			for state in ["punch","kick","shove","clothesline","run"]:
				a.state=state
				a.action_time=.35
				a.move_speed=6.8
				a.hand_spent=false
				game.strike_loose_rock(a)
				check(rock.visible and is_equal_approx(game.rock_hp,24.) and (a.hand_spent or state=="run"),state+" hits reusable arena boulder")
			a.state="idle"
			a.move_speed=0.
			check(game.prop_input(a,DT,true,false,false,rock),"R picks boulder up after hits")
			var before:float=a.mass
			for i in 20:
				game.prop_input(a,DT,false,false,true)
			check(game.held_prop==rock and rock.visible and game.rock_hp==24.,"held boulder survives 20 hits")
			for i in 70: game.prop_input(a,DT,true,false,false)
			check(game.held_prop==rock and rock.visible and a.mass==before and a.swallow_target==null,"R cannot consume test boulder")
			game.carry_velocities[a]=Vector3(4.,2.,0.)
			game.prop_input(a,DT,false,true,false)
			check(game.held_prop==null and rock.visible and game.field.momentum.x>3.,"released boulder keeps velocity")
		else:
			check(game.prop_edible(rock,a),"hunt rock edible when small enough")
			a.state="punch"
			a.move_speed=6.8
			a.action_time=.4
			a.hand_spent=false
			game.strike_loose_rock(a)
			check(not rock.visible and game.rock_hp==0.,"hunt rock still breaks on strong hit")
	print("ARENA ROCK ",checks," checks / ",failures," failures")
	game.queue_free()
	for i in 4: await process_frame
	quit(failures)
