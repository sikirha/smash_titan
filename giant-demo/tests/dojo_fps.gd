extends SceneTree
# Frame times of a windowed bot fight (not in the regression list):
#   godot --path giant-demo --resolution 1920x1080 -s res://tests/dojo_fps.gd -- both 12
var dojo
var times := []
var last := 0
var left := 12.
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>1: left=float(args[1])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	dojo=load("res://dojo.tscn").instantiate()
	dojo.auto_play=true
	root.add_child(dojo)
	await process_frame
	dojo.start({"mode":args[0] if args.size()>0 else "both","level":.5,"hero_level":.5,"upper":.5,"skills":["inhale","laser"],"seed":5})

func _process(dt:float) -> bool:
	if dojo==null or not dojo.playing: return false
	var now:=Time.get_ticks_usec()
	if dojo.stats.time>1. and last>0: times.append((now-last)/1000.)
	last=now
	left-=dt
	if left>0.: return false
	times.sort()
	var sum:=0.
	for t in times: sum+=t
	print("FPS avg %.0f  1%% low %.0f  worst %.1f ms  frames %d  draws %d" % [1000.*times.size()/sum,1000./times[int(times.size()*.99)],times[-1],times.size(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	return true
