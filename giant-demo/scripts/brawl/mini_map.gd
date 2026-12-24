extends RefCounted
# Round map around the giant. Up on the map is up the screen, because the view never
# turns. It reaches 15 body heights, so it grows along with the body.

const REACH := 15.
const SIZE := 82.
const INK := Color("#1d2320")
const BANDS := [Color("#6fe08c"),Color("#ffd23f"),Color("#ff5f4a")]     # beatable, even, too strong
const GOLD := Color("#ffc53d")
const FOOD := Color("#cfe8a0")
const ME := Color("#53ffd8")

var reach := 0.                 # metres from the middle to the rim

# marks: {at:Vector2, kind: foe|food|house|goal, band, size, label}
func draw(canvas:Control,font:Font,mid:Vector2,hero,marks:Array) -> void:
	var goal:float=REACH*hero.h
	reach=goal if reach<=0. or reach>goal*3. or reach<goal*.3 else lerpf(reach,goal,.04)
	canvas.draw_circle(mid,SIZE+3.,Color(INK,.85))
	canvas.draw_circle(mid,SIZE,Color("#2b3d30",.82))
	canvas.draw_arc(mid,SIZE*.5,0.,TAU,40,Color(1,1,1,.07),1.,true)
	for kind in ["house","food","foe","goal"]:
		for m in marks:
			if m.kind==kind: _mark(canvas,font,mid,hero,m)
	canvas.draw_arc(mid,SIZE+1.,0.,TAU,64,Color("#fff3d6",.55),2.,true)
	var f:Vector2=hero.facing.normalized()
	var side:=f.orthogonal()
	var arrow:=PackedVector2Array([mid+f*11.,mid-f*7.+side*7.,mid-f*3.5,mid-f*7.-side*7.])
	canvas.draw_colored_polygon(arrow,ME)
	arrow.append(arrow[0])
	canvas.draw_polyline(arrow,INK,1.5,true)

func place(hero,at:Vector2) -> Vector2:
	return (at-hero.at())/reach*SIZE

func _mark(canvas:Control,font:Font,mid:Vector2,hero,m:Dictionary) -> void:
	var off:=place(hero,m.at)
	var inside:=off.length()<SIZE-5.
	match m.kind:
		"house":
			if off.length()<SIZE-6.: canvas.draw_rect(Rect2(mid+off-Vector2(3,3),Vector2(6,6)),Color("#8d8068",.6))
		"food":
			if inside: canvas.draw_circle(mid+off,1.8,Color(FOOD,.85))
		"foe":
			if inside:
				var r:=clampf(3.5+2.2*float(m.size),4.,9.)
				canvas.draw_circle(mid+off,r+1.5,INK)
				canvas.draw_circle(mid+off,r,BANDS[m.band])
		"goal":
			if inside: canvas.draw_arc(mid+off,clampf(3.5+2.2*float(m.size),4.,9.)+4.,0.,TAU,28,GOLD,2.5,true)
			else:
				var d:=off.normalized()
				var p:=mid+d*(SIZE-3.)
				var side:=d.orthogonal()*8.
				canvas.draw_colored_polygon(PackedVector2Array([p+d*13.,p-d*4.+side,p-d*4.-side]),GOLD)
				var q:=mid+d*(SIZE-26.)+Vector2(-40,5)
				canvas.draw_string_outline(font,q,m.label,HORIZONTAL_ALIGNMENT_CENTER,80,13,5,INK)
				canvas.draw_string(font,q,m.label,HORIZONTAL_ALIGNMENT_CENTER,80,13,GOLD)
