extends SceneTree
## A stranger with a phone: presses whatever buttons show in Live a life, in a
## random order, lets days pass. Not one of the five suites: run it by hand,
##   MSEED=7 PRESSES=1500 xvfb-run -a godot --rendering-driver opengl3 --resolution 1600x720 --script tests/monkey_life.gd
## and read the log: each PRESS line comes before anything that went wrong.
var main
var frames := 0
var rng := RandomNumberGenerator.new()
var presses: int = 0
var log_lines: Array = []
const SKIP: Array = ["Main menu", "New town", "Load", "Today", "Quit", "Help", "Credits", "Keep going"]
func _init() -> void:
	rng.seed = int(OS.get_environment("MSEED")) if OS.get_environment("MSEED") != "" else 7
	main = load("res://town/main.tscn").instantiate()
	root.add_child(main)

func _all(n: Node) -> Array:
	var out: Array = [n]
	for ch in n.get_children():
		out.append_array(_all(ch))
	return out

func _process(_d: float) -> bool:
	frames += 1
	if frames == 5:
		main.settings["ui_size"] = 1
		main.apply_settings()
	if frames == 20:
		main.new_town(int(rng.randi() % 99999), {"start": "classic", "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
		main.world.run_days(20)
		for c in main.world.citizens:
			if main.world.is_present(c) and main.world.age_years(c) >= 22 and main.world.age_years(c) <= 35:
				LTLife.start(main.world, c)
				break
		main.view.rebuild()
		main.hud.on_new_world()
		main.hud._show_tab("Mayor")
	if frames < 40:
		return false
	if presses >= int(OS.get_environment("PRESSES") if OS.get_environment("PRESSES") != "" else "1200"):
		print("MONKEY DONE presses %d day %d alive %s life %s" % [presses, main.world.day, str(LTLife.is_on(main.world)), str(LTLife.cid(main.world))])
		quit()
		return false
	if frames % 2 == 0:
		return false
	var btns: Array = []
	for n in _all(main.hud.root):
		if n is BaseButton and (n as Control).is_visible_in_tree() and not (n as BaseButton).disabled and not (n is MenuButton):
			var t: String = (n as Button).text if n is Button else ""
			var bad: bool = false
			for s in SKIP:
				if t.contains(s):
					bad = true
			if n in main.hud.speed_btns:
				bad = true
			if not bad:
				btns.append(n)
	if btns.is_empty():
		main.hud._show_tab("Mayor")
		return false
	var b: BaseButton = btns[rng.randi() % btns.size()]
	var label: String = (b as Button).text.substr(0, 50) if b is Button else b.get_class()
	if label == "":
		label = b.tooltip_text.substr(0, 50)
	print("PRESS %d day %d [%s] %s" % [presses, main.world.day, main.hud.life_sub, label])
	if b is CheckBox or b is CheckButton:
		b.button_pressed = not b.button_pressed
	elif b is OptionButton:
		var ob: OptionButton = b
		if ob.item_count > 0:
			ob.select(rng.randi() % ob.item_count)
			ob.item_selected.emit(ob.selected)
	else:
		b.pressed.emit()
	presses += 1
	# time passes as a player would let it: a day every few presses
	if presses % 4 == 0:
		main.finish_day()
		main.world.tick_day()
		main.hud.feed(main.world.events_today)
		main.hud.refresh_all()
	if main.hud.notice.visible and rng.randf() < 0.5:
		main.hud.notice.visible = false
	return false
