extends Node3D
## Game flow: menus, rounds, camera, sound, and turning sim events into spectacle.

const CH := ["nugget", "fries", "drumstick", "wing", "pop"]
const MENU := ["สู้กับบอท", "ตีกับเพื่อน 2 คน", "โหมดฝึกคอมโบ", "ผจญภัย เก็บเวล", "วิธีเล่น", "ออกจากเกม"]
const RESULT := ["สู้อีกรอบ", "เลือกตัวใหม่", "กลับเมนู"]
const LEVELS := ["ง่าย", "กลาง", "โหด"]
const DUMMY := ["ยืนเฉย", "การ์ด", "สู้กลับ"]
const KEY_TH := {"l": "เบา", "h": "หนัก", "s": "พิเศษ", "throw": "ทุ่ม", "dash": "ซอสแดช", "sup": "ซูเปอร์"}

const BAG_SLOTS := ["weapon", "salt", "cheese", "pepper", "mayo"]
const BAG_AT := 7  # first cursor place inside the bag, after the slots and two buttons

var screen := "menu"
var mode := "cpu"  # cpu, versus, train
var cursor := 0
var pick := [0, 1]
var level := 1
var sim: Sim
var models: Array[FighterModel] = []
var stage: Stage
var fx: Fx
var hud: Hud
var adv: AdvView = null
var adv_hud: AdvHud
var adv_save := {}
var adv_sure := false  # "start over" was pressed once
var bag_sure := -1  # good thing in the bag about to be scrapped
var cam := Camera3D.new()
var cam_pos := Vector3(0, 1.8, 8)
var cam_look := Vector3(0, 1.3, 0)
var shake := 0.0
var clock := 0.0
var pads: Array[Controls] = []
var show_keys := true
var lit := [{}, {}]  # recently pressed keys per player, name -> seconds left, for the key bar
var settings_path := "user://settings.cfg"
var cpus := [null, null]
var names := ["", ""]
var wins := [0, 0]
var best := [0, 0]
var need := 2
var round_no := 1
var intro := 0
var announced := false
var players: Array[AudioStreamPlayer] = []
var next_player := 0
var sounds := {}
var music := AudioStreamPlayer.new()
# training
var mission := 0
var progress := 0
var cleared := {}
var dummy := 0
var demo_bot: Bots.Combo = null
var history: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	stage = Stage.new()
	add_child(stage)
	if OS.get_cmdline_user_args().has("--capture"):
		settings_path = "user://settings_test.cfg"
	load_settings()
	fx = Fx.new()
	add_child(fx)
	cam.fov = 45
	add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new(self)
	layer.add_child(hud)
	adv_hud = AdvHud.new(self)
	adv_hud.visible = false
	layer.add_child(adv_hud)
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		players.append(p)
	for n in ["hit1", "hit2", "hit3", "block", "swing1", "swing2", "jump", "land", "dash", "shot", "splat", "wall", "break", "super", "burst", "ko", "select", "confirm", "bell", "clear"]:
		sounds[n] = load("res://audio/%s.wav" % n)
	var song: AudioStreamWAV = load("res://audio/music.wav")
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	song.loop_begin = 0
	song.loop_end = int(song.get_length() * song.mix_rate)
	music.stream = song
	music.volume_db = -15.0
	add_child(music)
	music.play()
	to_menu()
	if OS.get_cmdline_user_args().has("--capture") and ResourceLoader.exists("res://tests/capture.gd"):
		add_child(load("res://tests/capture.gd").new())


func sfx(n: String, pitch := 1.0, db := -4.0) -> void:
	if screen in ["menu", "select", "help", "advsel"] and n not in ["select", "confirm"]:
		return  # the background demo fight stays quiet
	var p := players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = sounds[n]
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()


# ---------------------------------------------------------------- flow

func to_menu() -> void:
	leave_adv()
	screen = "menu"
	cursor = 0
	mode = "cpu"
	cpus = [Bots.Cpu.new(2), Bots.Cpu.new(2)]
	_new_sim("nugget", "fries")
	intro = 0


func _new_sim(a: String, b: String) -> void:
	Engine.time_scale = 1.0
	sim = Sim.new(a, b)
	for m in models:
		m.queue_free()
	models.clear()
	for i in 2:
		var alt := i == 1 and a == b
		var m := FighterModel.new([a, b][i], alt)
		m.yaw = 1.0 if i == 0 else -1.0
		add_child(m)
		models.append(m)
	fx.clear()
	hud.reset()


func start_match() -> void:
	wins = [0, 0]
	best = [0, 0]
	round_no = 1
	cleared = {}
	mission = 0
	dummy = 0
	var ctl: Array[Controls] = []
	ctl.append(Controls.new(["p1"] if mode == "versus" else ["p1", "alt"], 0))
	ctl.append(Controls.new(["p2"], 1))
	pads = ctl
	names = ["ผู้เล่น 1", {"cpu": "บอท " + LEVELS[level], "versus": "ผู้เล่น 2", "train": "คู่ซ้อม"}[mode]]
	start_round()


func start_round() -> void:
	var m1: float = sim.p[0].meter if round_no > 1 else 50.0
	var m2: float = sim.p[1].meter if round_no > 1 else 50.0
	_new_sim(CH[pick[0]], CH[pick[1]])
	sim.p[0].meter = m1
	sim.p[1].meter = m2
	screen = "fight"
	announced = false
	cpus = [null, Bots.Cpu.new(level) if mode == "cpu" else null]
	progress = 0
	demo_bot = null
	history = []
	if mode == "train":
		sim.training = true
		intro = 0
	else:
		intro = 110
		hud.say("ยก %d" % round_no if wins[0] + wins[1] < 2 else "ยกตัดสิน", 1.1)


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(settings_path) == OK:
		show_keys = bool(c.get_value("hud", "show_keys", true))


func toggle_keys() -> void:
	show_keys = not show_keys
	var c := ConfigFile.new()
	c.load(settings_path)
	c.set_value("hud", "show_keys", show_keys)
	c.save(settings_path)


func pause_rows() -> Array:
	return ["เล่นต่อ", "ปุ่มบนจอ:  ◀ %s ▶" % ("เปิด" if show_keys else "ปิด"), "เริ่มใหม่", "กลับเมนู"]


# ---------------------------------------------------------------- adventure

func adv_rows() -> Array:
	var r := ["ตัวละคร:  ◀ %s ▶" % Moves.CHARS[CH[pick[0]]]["name"]]
	if adv_save.is_empty():
		return r + ["ออกผจญภัย!"]
	return r + ["เล่นต่อ  (เวล %d)" % adv_save["lv"], "กดอีกครั้ง = ลบเซฟเดิม!" if adv_sure else "เริ่มใหม่"]


func adv_pause_rows() -> Array:
	return ["เล่นต่อ", "อัปเวล", "กระเป๋า", "กลับแคมป์", "ปุ่มบนจอ:  ◀ %s ▶" % ("เปิด" if show_keys else "ปิด"), "เซฟแล้วกลับเมนู"]


func adv_stat_rows() -> Array:
	var r := []
	for s: String in Adv.STATS:
		r.append("%s %d   (%s)" % [Adv.STAT_TH[s][0], adv.a.stats[s], Adv.STAT_TH[s][1]])
	return r + ["กระเป๋า", "กลับไปเล่น"]


func _adv_pick() -> void:
	screen = "advsel"
	cursor = 1
	adv_sure = false
	adv_save = AdvView.read_save(CH[pick[0]])
	_show_picks()
	models[1].visible = false
	hud.visible = false
	adv_hud.visible = true


func start_adv(fresh: bool) -> void:
	remove_child(stage)
	for m in models:
		m.visible = false
	fx.visible = false
	adv = AdvView.new(self, CH[pick[0]], fresh)
	add_child(adv)
	screen = "adv"
	adv.swallow()
	adv_hud.big = ""


## Through a portal: same hero, another map.
func travel(to: int) -> void:
	if adv == null:
		return
	var old := adv
	old.a.enter(to)
	adv = AdvView.new(self, old.a.p.ch, false, old.a)
	adv.bot = old.bot
	remove_child(old)
	old.queue_free()
	add_child(adv)
	adv.swallow()
	adv.save()
	sfx("super", 1.2, -3.0)
	adv_hud.say("ด่าน %d: %s" % [adv.a.stage + 1, AdvStages.ALL[adv.a.stage]["name"]], 2.4)


func leave_adv() -> void:
	if adv != null:
		adv.save()
		adv.queue_free()
		adv = null
		add_child(stage)
		fx.visible = true
		cam.make_current()
	adv_hud.visible = false
	hud.visible = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and adv != null:
		adv.save()


func _adv_resume() -> void:
	screen = "adv"
	adv.swallow()


func select_rows() -> Array:
	var other: String = {"cpu": "บอท", "versus": "ผู้เล่น 2", "train": "คู่ซ้อม"}[mode]
	var r := ["ผู้เล่น 1:  ◀ %s ▶" % Moves.CHARS[CH[pick[0]]]["name"], "%s:  ◀ %s ▶" % [other, Moves.CHARS[CH[pick[1]]]["name"]]]
	if mode == "cpu":
		r.append("ความโหด:  ◀ %s ▶" % LEVELS[level])
	r.append("ลุยเลย!")
	return r


func _rows() -> int:
	match screen:
		"menu": return MENU.size()
		"select": return select_rows().size()
		"pause": return pause_rows().size()
		"result": return RESULT.size()
		"advsel": return adv_rows().size()
		"advpause": return adv_pause_rows().size()
		"advstat": return adv_stat_rows().size()
		"advbag": return BAG_AT + Adv.BAG
	return 0


func _show_picks() -> void:
	cpus = [null, null]
	_new_sim(CH[pick[0]], CH[pick[1]])
	intro = 999999


func _confirm() -> void:
	sfx("confirm")
	match screen:
		"menu":
			match cursor:
				0, 1, 2:
					mode = ["cpu", "versus", "train"][cursor]
					screen = "select"
					cursor = 0
					_show_picks()
				3: _adv_pick()
				4: screen = "help"
				5: get_tree().quit()
		"help":
			screen = "menu"
		"advsel":
			if cursor == 0:
				_change(1)
			elif cursor == 1:
				start_adv(adv_save.is_empty())
			elif adv_sure:
				start_adv(true)
			else:
				adv_sure = true
		"advpause":
			match cursor:
				0: _adv_resume()
				1: _adv_stats()
				2: _adv_bag()
				3:
					adv.a._revive()
					_adv_resume()
				4: toggle_keys()
				5: to_menu()
		"advbag":
			if not _bag_use():
				sfx("block", 0.8, -6.0)
		"advstat":
			if cursor < Adv.STATS.size():
				if adv.a.spend(Adv.STATS[cursor]):
					adv.save()
					sfx("clear", 1.4)
			elif cursor == Adv.STATS.size():
				_adv_bag()
			else:
				_adv_resume()
		"select":
			if cursor == select_rows().size() - 1:
				start_match()
			else:
				_change(1)
		"pause":
			match cursor:
				0: screen = "fight"
				1: toggle_keys()
				2: start_match()
				3: to_menu()
		"result":
			match cursor:
				0: start_match()
				1:
					screen = "select"
					cursor = 0
					_show_picks()
				2: to_menu()


func _adv_stats() -> void:
	screen = "advstat"
	cursor = 0


func _adv_bag() -> void:
	screen = "advbag"
	cursor = BAG_AT if not adv.a.bag.is_empty() else 0
	bag_sure = -1
	adv.a.news = false


## The bag screen has three columns: what is worn with two buttons below, and the bag in two columns of six.
func _bag_use() -> bool:
	var a := adv.a
	bag_sure = -1
	if cursor < BAG_SLOTS.size():
		if not a.take_off(BAG_SLOTS[cursor]):
			return false
	elif cursor == BAG_SLOTS.size():
		a.tidy()
	elif cursor < BAG_AT:
		_adv_resume()
		return true
	elif not a.wear(cursor - BAG_AT):
		return false
	adv.save()
	return true


## Good things ask twice.
func _bag_scrap() -> void:
	var i := cursor - BAG_AT
	if i < 0 or i >= adv.a.bag.size():
		return
	if int(adv.a.bag[i]["rare"]) >= 2 and bag_sure != i:
		bag_sure = i
		sfx("select", 0.8)
		return
	bag_sure = -1
	adv.a.scrap(i)
	adv.save()
	sfx("splat", 1.2, -6.0)


func _bag_move(dx: int, dy: int) -> void:
	var col := 0 if cursor < BAG_AT else 1 + (cursor - BAG_AT) / 6
	var row := cursor if col == 0 else (cursor - BAG_AT) % 6
	col = posmod(col + dx, 3)
	row = posmod(row + dy, BAG_AT if col == 0 else 6) if dx == 0 else mini(row, 5)
	cursor = row if col == 0 else BAG_AT + (col - 1) * 6 + row
	bag_sure = -1
	sfx("select")


func _change(d: int) -> void:
	if screen == "advbag":
		_bag_move(d, 0)
		return
	if screen == "advpause" and cursor == 4:
		toggle_keys()
		sfx("select", 1.2)
	if screen == "advsel" and cursor == 0:
		pick[0] = posmod(pick[0] + d, CH.size())
		_adv_pick()
		cursor = 0
		sfx("select", 1.2)
	if screen == "pause" and cursor == 1:
		toggle_keys()
		sfx("select", 1.2)
	if screen != "select":
		return
	if cursor < 2:
		pick[cursor] = posmod(pick[cursor] + d, CH.size())
		_show_picks()
	elif mode == "cpu" and cursor == 2:
		level = posmod(level + d, 3)
	sfx("select", 1.2)


func _back() -> void:
	match screen:
		"help": screen = "menu"
		"select", "result", "advsel": to_menu()
		"adv":
			screen = "advpause"
			cursor = 0
			sfx("select")
		"advpause", "advstat", "advbag": _adv_resume()
		"pause": screen = "fight"
		"fight":
			screen = "pause"
			cursor = 0
			sfx("select")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k == KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif k == KEY_M:
			music.stream_paused = not music.stream_paused
		elif k == KEY_H:
			toggle_keys()
		elif k == KEY_ESCAPE:
			_back()
		elif k == KEY_B and screen in ["adv", "advbag"]:
			if screen == "adv":
				_adv_bag()
			else:
				_adv_resume()
		elif k in [KEY_K, KEY_X, KEY_DELETE] and screen == "advbag":
			_bag_scrap()
		elif k == KEY_TAB and screen in ["adv", "advstat", "advbag"]:
			if screen == "adv":
				_adv_stats()
			else:
				_adv_resume()
		elif screen == "adv":
			pass
		elif screen == "fight":
			if mode == "train":
				_train_key(k)
		elif k in [KEY_UP, KEY_W]: _move(-1)
		elif k in [KEY_DOWN, KEY_S]: _move(1)
		elif k in [KEY_LEFT, KEY_A]: _change(-1)
		elif k in [KEY_RIGHT, KEY_D]: _change(1)
		elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z]: _confirm()
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_START: _back()
		elif screen == "advbag" and e.button_index == JOY_BUTTON_X:
			_bag_scrap()
		elif screen in ["adv", "advstat", "advbag"] and e.button_index == JOY_BUTTON_BACK:
			if screen == "adv":
				_adv_stats()
			else:
				_adv_resume()
		elif screen == "adv":
			pass
		elif screen == "fight":
			if mode == "train" and e.button_index == JOY_BUTTON_BACK:
				_train_key(KEY_TAB)
		else:
			match e.button_index:
				JOY_BUTTON_DPAD_UP: _move(-1)
				JOY_BUTTON_DPAD_DOWN: _move(1)
				JOY_BUTTON_DPAD_LEFT: _change(-1)
				JOY_BUTTON_DPAD_RIGHT: _change(1)
				JOY_BUTTON_A: _confirm()
				JOY_BUTTON_B: _back()
	elif screen == "adv":
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			adv.turn_camera(e.relative)
	elif e is InputEventMouse and screen != "fight":
		for h in (adv_hud if adv_hud.visible else hud).hot:
			if h[0].has_point(e.position):
				if cursor != h[1]:
					cursor = h[1]
					bag_sure = -1
					sfx("select")
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					_confirm()
				elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and screen == "advbag":
					_bag_scrap()
				return
		if screen == "help" and e is InputEventMouseButton and e.pressed:
			_back()


func _move(d: int) -> void:
	if screen == "advbag":
		_bag_move(0, d)
		return
	if _rows() > 0:
		cursor = posmod(cursor + d, _rows())
		sfx("select")


func _train_key(k: int) -> void:
	match k:
		KEY_TAB:
			mission = (mission + 1) % Moves.CHARS[sim.p[0].ch]["combos"].size()
			start_round()
		KEY_R: start_round()
		KEY_T:
			start_round()
			dummy = 0
			cpus[1] = null
			demo_bot = Bots.Combo.new(Moves.CHARS[sim.p[0].ch]["combos"][mission])
		KEY_G:
			dummy = (dummy + 1) % 3
			cpus[1] = Bots.Cpu.new(level) if dummy == 2 else null


# ---------------------------------------------------------------- simulation

func _physics_process(_dt: float) -> void:
	if adv != null:
		return  # AdvView runs itself
	if screen == "pause" or screen == "result" and sim.over_t > 400:
		return
	if intro > 0:
		intro -= 1
		if intro == 38:
			hud.say("ลุย!", 0.7)
			sfx("bell")
		if screen == "fight":
			for i in pads.size():
				_light(i, pads[i].frame())  # keys light up during the intro but do nothing yet
		return
	var fr: Array[Sim.Frame] = []
	for i in 2:
		if cpus[i] != null:
			fr.append(cpus[i].frame(sim, i))
		elif screen == "fight" and i < pads.size() and not (mode != "versus" and i == 1):
			fr.append(pads[i].frame())
		else:
			fr.append(Sim.Frame.new())
	if screen == "fight" and mode == "train":
		_train_tick(fr)
	if screen == "fight":
		for i in 2:
			_light(i, fr[i])
	sim.tick(fr[0], fr[1])
	for e in sim.events:
		_react(e)
	sim.events.clear()
	for f in sim.p:
		var whirling: bool = f.state == Sim.THROW and f.t < int(f.grab.get("hold", 26)) and f.grab.get("lv", 0) == 4
		if (whirling or (f.state == Sim.ATK and f.move == "super" and f.ch != "drumstick" and f.t < 50)) and sim.freeze == 0 and sim.stop == 0 and f.t % 2 == 0:
			fx.super_tick(f, sim.opp(f))
	if sim.over:
		_after_ko()


func _light(i: int, f: Sim.Frame) -> void:
	if f.x != 0 or f.y != 0:
		lit[i]["move"] = 0.05
	for k in f.press:
		lit[i][k] = 0.16
	if i < pads.size():
		for k in Sim.KEYS:
			if pads[i].held.get(k, false):
				lit[i][k] = maxf(lit[i].get(k, 0.0), 0.05)


func _train_tick(fr: Array[Sim.Frame]) -> void:
	if demo_bot != null:
		fr[0] = demo_bot.frame(sim, 0)
		if demo_bot.done and sim.p[1].state == Sim.FREE:
			start_round()
			fr[0] = Sim.Frame.new()
			fr[1] = Sim.Frame.new()
			return
	if dummy == 1:
		fr[1].x = -sim.p[1].face
	for k in fr[0].press:
		var arrow := ""
		if fr[0].y != 0:
			arrow = "↓" if fr[0].y < 0 else "↑"
		elif fr[0].x != 0:
			arrow = "→" if fr[0].x > 0 else "←"
		history.push_front(arrow + KEY_TH[k])
		if history.size() > 9:
			history.pop_back()
	var route: Array = Moves.CHARS[sim.p[0].ch]["combos"][mission]
	var got := sim.p[1].log
	if sim.hurt(sim.p[1]) or not got.is_empty():
		var n := 0
		while n < got.size() and n < route.size() and got[n] == route[n]:
			n += 1
		if n == route.size() and progress < n:
			if demo_bot == null:
				cleared[mission] = true
				hud.shout("ผ่านแล้ว!", Color(0.5, 1, 0.5))
				sfx("clear")
		progress = n
	elif progress > 0 and sim.p[1].state in [Sim.FREE, Sim.GETUP]:
		progress = 0


func _after_ko() -> void:
	if screen != "fight":
		if screen in ["menu", "select", "help"] and sim.over_t > 150:
			_new_sim(CH[randi() % 2], CH[randi() % 2])
		return
	Engine.time_scale = 0.28 if sim.over_t < 26 and (sim.p[0].hp <= 0 or sim.p[1].hp <= 0) else 1.0
	if sim.over_t > 70 and not announced:
		announced = true
		if sim.winner >= 0:
			wins[sim.winner] += 1
			hud.say("%s ชนะ" % Moves.CHARS[sim.p[sim.winner].ch]["name"], 2.2)
			stage.excite(2.0)
		else:
			hud.say("เสมอ!", 2.0)
	if sim.over_t > 230:
		if maxi(wins[0], wins[1]) >= need:
			screen = "result"
			cursor = 0
		else:
			round_no += 1
			start_round()


func _react(e: Dictionary) -> void:
	var pos := Vector3(e["x"], e.get("hy", e["y"] + 1.0), 0)
	match e["k"]:
		"hit":
			var lv: int = e["lv"]
			var c: int = e["combo"]
			var att: int = 1 - int(e["id"])
			if e.get("soft", false):
				lv = 1  # quick punches of a flurry must not hide it behind flashes
			fx.hit(pos, lv, e.get("ex", false), sim.p[e["id"]].ch)
			models[e["id"]].impact(0.3 + lv * 0.2)
			shake = maxf(shake, [0.05, 0.03, 0.1, 0.17, 0.09][lv])
			# rising pitch as the combo grows
			sfx("hit%d" % clampi(lv, 1, 3) if lv < 4 else "hit2", minf(2.0, 1.0 + (c - 1) * 0.06), -2.0)
			if c > 0:
				hud.combo[e["id"]] = {"hits": c, "dmg": sim.p[e["id"]].combo_dmg, "pop": 1.0, "done": false, "left": 1.0}
				best[att] = maxi(best[att], c)
				if c == 4: hud.shout("กรอบ!")
				elif c == 7: hud.shout("กรอบนอกนุ่มใน!", Color(1, 0.55, 0.2))
				elif c == 10: hud.shout("ทอดสองรอบ!!", Color(1, 0.3, 0.15))
				if c >= 4:
					stage.excite(0.4 + c * 0.08)
		"combo_end":
			if not hud.combo[e["id"]].is_empty():
				hud.combo[e["id"]]["done"] = true
		"block":
			fx.block(pos)
			sfx("block", randf_range(0.95, 1.05), -6.0)
		"swing": sfx("swing1" if e["lv"] <= 1 else "swing2", randf_range(0.92, 1.08), -9.0)
		"jump": sfx("jump", 1.0, -10.0)
		"land": sfx("land", 1.0, -10.0)
		"dash": sfx("dash", 1.0, -10.0)
		"shot": sfx("shot", 1.0, -6.0)
		"splat":
			sfx("splat", 1.0, -5.0)
			fx.burst(pos + Vector3(0, 0, 0.3), "sauce", 16, 6.0)
		"ex":
			sfx("dash", 1.5)
			fx.flare(pos + Vector3(0, 0, 0.5), 2.6, Color(1, 0.3, 0.1), 0.3)
		"scoop":
			hud.shout("งัด x%d!" % e["n"], Color(1, 0.8, 0.25))
			sfx("jump", minf(1.8, 1.1 + e["n"] * 0.07), -4.0)
			fx.flare(Vector3(e["x"], 0.3, 0.5), 2.4, Color(1, 0.75, 0.25), 0.3)
			fx.burst(Vector3(e["x"], 0.1, 0.3), "crumb", 16, 7.0)
		"sdash":
			sfx("dash", 1.3, -1.0)
			hud.shout("ซอสแดช!", Color(1, 0.4, 0.2))
			fx.flare(pos + Vector3(0, 0, 0.4), 3.2, Color(1, 0.25, 0.08), 0.35)
			fx.burst(pos, "sauce", 22, 7.0)
		"super":
			sfx("super", 1.0, 0.0)
			hud.shout(Moves.CHARS[sim.p[e["id"]].ch]["super_name"], Color(1, 0.4, 0.15))
			fx.flare(pos + Vector3(0, 0, 0.5), 6.0, Color(1, 0.5, 0.15), 0.8)
			fx.flare(pos + Vector3(0, 0, 0.5), 4.0, Color(1, 0.8, 0.3), 0.6, 13.0)
			stage.excite(1.5)
		"burst":
			sfx("burst")
			hud.shout("ระเบิดแป้ง!", Color(0.5, 0.85, 1))
			fx.flare(pos + Vector3(0, 0, 0.5), 6.0, Color(0.4, 0.75, 1), 0.5)
			fx.burst(pos, "crumb", 40, 10.0)
			shake = 0.2
		"wall":
			sfx("wall")
			hud.shout("เด้งกำแพง!")
			fx.flare(pos + Vector3(0, 0, 0.5), 4.0, Color(1, 0.8, 0.4), 0.35)
			fx.burst(pos, "crumb", 26, 8.0)
			shake = 0.24
		"guard_break":
			sfx("break")
			hud.shout("แป้งแตก!!", Color(1, 0.35, 0.2))
			fx.burst(pos, "crumb", 60, 9.0)
			shake = 0.2
		"grab":
			sfx("land", 1.4)
			if sim.p[e["id"]].grab.get("catch", false):
				hud.shout("จับได้แล้ว!")
				sfx("block", 0.7)
		"slam":
			sfx("wall", 0.85)
			fx.flare(pos + Vector3(0, 0, 0.5), 5.0, Color(1, 0.65, 0.25), 0.4)
			fx.burst(pos, "crumb", 34, 9.0)
			shake = 0.28
			stage.excite(1.2)
		"armor":
			sfx("block", 0.6, 0.0)
			hud.shout("เกราะแป้ง!", Color(1, 0.85, 0.5))
			fx.flare(pos + Vector3(0, 0, 0.6), 3.0, Color(1, 0.8, 0.35), 0.3)
		"adash":
			sfx("dash", 1.6, -5.0)
			fx.flare(pos + Vector3(0, 0, 0.3), 2.0, Color(0.7, 0.9, 1.0), 0.25)
			fx.burst(pos, "crumb", 6, 3.0)
		"tech":
			sfx("block", 1.4)
			hud.shout("แก้ทุ่ม!", Color(0.5, 0.85, 1))
		"thud":
			sfx("land", 0.7, -3.0)
			fx.burst(Vector3(e["x"], 0.1, 0.2), "crumb", 10, 3.5)
			shake = maxf(shake, 0.06)
		"ko":
			sfx("ko", 1.0, 2.0)
			if screen == "fight":
				hud.say("สุกแล้ว!", 1.9)
			fx.burst(pos + Vector3(0, 0, 0.4), "crumb", 70, 11.0)
			fx.burst(pos + Vector3(0, 0, 0.4), "sauce", 40, 9.0)
			shake = 0.35
			stage.excite(3.0)
		"timeup":
			if screen == "fight":
				hud.say("หมดเวลา!", 1.6)
				sfx("bell")


# ---------------------------------------------------------------- picture

func _process(dt: float) -> void:
	clock += dt
	for d: Dictionary in lit:
		for k in d:
			d[k] = maxf(0.0, d[k] - dt)
	if adv != null:
		return
	if screen != "pause":
		for i in 2:
			models[i].update(dt, sim.p[i], sim)
		fx.sync_shots(sim)
	_camera(dt)


func _camera(dt: float) -> void:
	var a := sim.p[0]
	var b := sim.p[1]
	var mid := clampf((a.x + b.x) * 0.5, -4.6, 4.6)
	var sep := absf(a.x - b.x)
	var top := maxf(a.y, b.y)
	var dist := maxf(5.4, (sep * 0.5 + 1.45) / 0.72) + top * 0.5
	var look := Vector3(mid, 1.45 + top * 0.42, 0)
	var pos := Vector3(mid, 1.75 + top * 0.35, dist)
	var rate := 7.0
	var dark := 0.0
	if screen == "menu" or screen == "help":
		look = Vector3(mid - 1.9, 1.5, 0)
		pos = Vector3(mid - 1.9 + sin(clock * 0.3) * 0.8, 2.0, dist + 0.6)
	elif screen == "advsel":
		look = Vector3(0, 1.75, 0)
		pos = Vector3(0, 1.9, 6.4)
	elif screen == "select":
		look = Vector3(0, 1.75, 0)
		pos = Vector3(0, 1.9, 6.4)
	elif intro > 60 and intro < 1000:
		pos += Vector3(sin(intro * 0.03) * 1.5, 0.8, 1.5)
	for f in sim.p:
		if f.state == Sim.ATK and f.move == "super" and sim.freeze > 0:
			look = Vector3(f.x + f.face * 0.3, 1.25, 0)
			pos = Vector3(f.x + f.face * 1.7, 1.0, 3.3)
			rate = 16.0
			dark = 1.0
	if sim.over and sim.over_t < 60 and (a.hp <= 0 or b.hp <= 0):
		var v := a if a.hp <= 0 else b
		look = Vector3(v.x, 1.1 + v.y * 0.7, 0)
		pos = Vector3(v.x + sin(sim.over_t * 0.03) * 3.0, 1.2 + v.y * 0.5, 4.4)
		rate = 9.0 / Engine.time_scale * 0.5
	elif sim.over and sim.winner >= 0 and sim.over_t > 90 and screen in ["fight", "result"]:
		var w := sim.p[sim.winner]
		look = Vector3(w.x, 1.5, 0)
		pos = Vector3(w.x + w.face * 1.0, 1.5, 4.8)
		rate = 3.0
	var k := 1.0 - exp(-dt * rate)
	cam_pos = cam_pos.lerp(pos, k)
	cam_look = cam_look.lerp(look, k)
	shake = maxf(0.0, shake - dt * 0.9)
	var s := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake if screen != "pause" else Vector3.ZERO
	cam.look_at_from_position(cam_pos + s, cam_look + s * 0.6)
	stage.sun.light_energy = lerpf(stage.sun.light_energy, 0.35 if dark > 0 else 1.5, 1.0 - exp(-dt * 14.0))
	stage.env.ambient_light_energy = lerpf(stage.env.ambient_light_energy, 0.2 if dark > 0 else 0.5, 1.0 - exp(-dt * 14.0))
