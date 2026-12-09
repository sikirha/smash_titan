extends Control
# Tutorial prompt: a mouse with the button to press lit (pulsing, or steady when held).
const GOLD := Color("f3c460")
var button := 0 # 0 none, 1 left, 2 right
var hold := false
var clock := 0.0
func _init(which:int,held:bool) -> void:
	button=which
	hold=held
	custom_minimum_size=Vector2(22,30)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func _process(dt:float) -> void:
	clock+=dt
	queue_redraw()
func _draw() -> void:
	var r:=Rect2(Vector2(2,2),size-Vector2(4,4))
	var body:=StyleBoxFlat.new()
	body.bg_color=Color(1,1,1,.10)
	body.border_color=Color(1,1,1,.85)
	body.set_border_width_all(2)
	body.corner_radius_top_left=10
	body.corner_radius_top_right=10
	body.corner_radius_bottom_left=10
	body.corner_radius_bottom_right=10
	draw_style_box(body,r)
	var mid:=r.position.x+r.size.x*.5
	var split:=r.position.y+r.size.y*.42
	draw_line(Vector2(r.position.x+2,split),Vector2(r.end.x-2,split),Color(1,1,1,.85),1.5)
	draw_line(Vector2(mid,r.position.y+2),Vector2(mid,split),Color(1,1,1,.85),1.5)
	if button>0:
		# The pressed button pulses like a finger tapping (or stays lit when held).
		var pulse:=1. if hold else .45+.55*absf(sin(clock*4.))
		var left:=button==1
		var x0:=r.position.x+3. if left else mid+1.
		var x1:=mid-1. if left else r.end.x-3.
		draw_rect(Rect2(Vector2(x0,r.position.y+3.),Vector2(x1-x0,split-r.position.y-4.)),Color(GOLD,pulse))
