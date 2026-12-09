extends PanelContainer
# Tutorial prompt: a keyboard key cap.
func _init(text:String,font:Font) -> void:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(1,1,1,.92)
	s.border_color=Color(1,1,1,.4)
	s.set_corner_radius_all(5)
	s.border_width_bottom=3
	s.border_color=Color(.55,.55,.55)
	s.content_margin_left=7
	s.content_margin_right=7
	s.content_margin_top=1
	s.content_margin_bottom=1
	add_theme_stylebox_override("panel",s)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var l:=Label.new()
	l.text=text
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",14)
	l.add_theme_color_override("font_color",Color("1d1d1f"))
	add_child(l)
