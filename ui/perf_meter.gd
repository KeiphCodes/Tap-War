class_name LTPerfMeter
extends CanvasLayer
## A small speed meter in the corner, behind a setting, so the game can be
## measured on a real phone: frames per second, the slowest frame of the last
## few seconds, how long the town's day takes to work out, and memory.

var main: Node
var label: Label
var _frames: Array = []          # recent frame times, ms
var _sim_us: int = 0             # sim time spent this frame
var _sim_frames: Array = []      # recent sim time per frame, ms
var _day_ms: Array = []          # recent whole-day sim times, ms
var _day_acc_us: int = 0
var _t: float = 0.0
## The last full report, kept so the player can read it out or copy it.
var summary: String = ""


func setup(m: Node) -> void:
	main = m
	layer = 120
	var p: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.78)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the bottom right corner, over the empty foot of the tool column, clear
	# of every card that floats over the map
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -22
	p.offset_bottom = -22
	add_child(p)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(label)


## The town's work this frame, in microseconds.
func add_sim(us: int) -> void:
	_sim_us += us
	_day_acc_us += us


## A whole day finished: what it cost, all phases together.
func day_done() -> void:
	_day_ms.append(float(_day_acc_us) / 1000.0)
	_day_acc_us = 0
	if _day_ms.size() > 60:
		_day_ms.pop_front()


func _process(delta: float) -> void:
	_frames.append(delta * 1000.0)
	_sim_frames.append(float(_sim_us) / 1000.0)
	_sim_us = 0
	while _frames.size() > 300:
		_frames.pop_front()
		_sim_frames.pop_front()
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	var avg: float = 0.0
	var worst: float = 0.0
	var slow: int = 0
	for f in _frames:
		avg += f
		worst = maxf(worst, f)
		if f > 33.4:
			slow += 1
	avg /= maxf(1.0, float(_frames.size()))
	var sim: float = 0.0
	for s in _sim_frames:
		sim += s
	sim /= maxf(1.0, float(_sim_frames.size()))
	var day: float = 0.0
	for d in _day_ms:
		day += d
	day = day / float(_day_ms.size()) if not _day_ms.is_empty() else 0.0
	var mem: float = float(OS.get_static_memory_usage()) / 1048576.0
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var pop: int = main.world.residents() if main.world != null else 0
	summary = "%d fps · frame %.1f ms\nslowest %.0f ms · %d of %d over 33 ms\nsim %.1f ms a frame · %.0f ms a day\ndraws %d · %.0f MB · %d people" % [int(Engine.get_frames_per_second()), avg, worst, slow, _frames.size(), sim, day, draws, mem, pop]
	label.text = summary
