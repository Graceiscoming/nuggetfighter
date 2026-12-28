extends Node
## Dev only: drives the real game with fake key presses and saves screenshots to user://cap (needs a window).
## godot --path game -- --capture [match|keys|sheet [second]|new]

var g: Node
var n := 0


func _ready() -> void:
	g = get_parent()
	# stay out of the way of whoever is using the computer
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	g.music.stop()
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute("user://cap")
	if "advgear" in OS.get_cmdline_user_args():
		await gear_tour(OS.get_cmdline_user_args()[-1])
	elif "keys" in OS.get_cmdline_user_args():
		n = 80
		await keys_tour()
	elif "sheet" in OS.get_cmdline_user_args():
		await sheet()
	elif "pop" in OS.get_cmdline_user_args():
		n = 150
		await pop_tour()
	elif "new" in OS.get_cmdline_user_args():
		n = 100
		await new_tour()
	elif "adv" in OS.get_cmdline_user_args():
		n = 200
		await adv_tour()
	elif "adv2" in OS.get_cmdline_user_args():
		n = 300
		await fridge_tour()
	elif "adv3" in OS.get_cmdline_user_args():
		n = 400
		await grill_tour()
	elif "adv3boss" in OS.get_cmdline_user_args():
		n = 430
		await grill_boss_tour()
	elif "adv2boss" in OS.get_cmdline_user_args():
		n = 330
		await fridge_boss_tour()
	elif "advbag" in OS.get_cmdline_user_args():
		n = 500
		await bag_tour()
	elif "advcast" in OS.get_cmdline_user_args():
		n = 260
		await cast_tour()
	elif "advboss" in OS.get_cmdline_user_args():
		n = 230
		await boss_tour()
	elif "match" in OS.get_cmdline_user_args():
		n = 50
		await match_tour()
	else:
		await train_tour()
	get_tree().quit()


func snap(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("user://cap/%02d_%s.jpg" % [n, tag], 0.85)
	n += 1


func wait(ticks: int) -> void:
	for i in ticks:
		await get_tree().physics_frame


func key(k: int, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func tap(k: int) -> void:
	key(k)
	await wait(3)
	key(k, false)
	await wait(3)


func until(cond: Callable, limit := 1500) -> void:
	for i in limit:
		if cond.call():
			return
		if g.adv != null and g.adv.bot != null and i % 5 != 0:
			g.adv._physics_process(0.0)  # hurry the bot along between photos
			continue
		await get_tree().physics_frame
	print("CAPTURE TIMEOUT")


func hint(move: String) -> void:
	# freeze the enemy at the start of a move so the guard tip can be photographed
	var o: Sim.F = g.sim.p[1]
	o.state = Sim.ATK
	o.move = move
	o.m = o.moves[move]
	o.t = 2
	g.sim.stop = 30
	await wait(4)


func keys_tour() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.settings_path))
	g.load_settings()
	print("default on: ", g.show_keys)
	g.mode = "cpu"
	g.start_match()
	await wait(125)
	g.cpus[1] = null
	key(KEY_J)
	await wait(2)
	await snap("keys_1p")
	key(KEY_J, false)
	g.sim.p[0].x = -0.6
	g.sim.p[1].x = 0.6
	await wait(40)
	await hint("dL")
	await snap("tip_low")
	await wait(80)
	g.sim.p[0].x = 2.0
	g.sim.p[1].x = 0.8
	g.sim.p[0].meter = 100.0
	await wait(20)
	key(KEY_D)
	await wait(3)
	g.sim.p[1].buf["h"] = 9
	await until(func() -> bool: return g.sim.p[0].state == Sim.BLOCK, 60)
	await snap("block_right_side")
	print("blocked, hp ", g.sim.p[0].hp)
	key(KEY_D, false)
	await wait(60)
	g.sim.p[0].x = 1.8
	g.sim.p[1].x = 0.9
	for i in 90:
		if g.sim.p[0].combo >= 2:
			break
		g.sim.p[1].buf["l"] = 3
		await wait(1)
	print("being hit, combo ", g.sim.p[0].combo)
	await snap("burst_prompt")
	key(KEY_O)
	for i in 14:
		await wait(1)
	key(KEY_O, false)
	print("O bursts out: ", not g.sim.p[0].burst)
	await wait(60)
	await tap(KEY_H)
	print("H hides: ", not g.show_keys)
	await snap("hidden")
	g.show_keys = true
	g.load_settings()
	print("remembered off: ", not g.show_keys)
	await tap(KEY_ESCAPE)
	await tap(KEY_S)
	await tap(KEY_ENTER)
	print("pause menu turns on: ", g.show_keys, " still paused: ", g.screen == "pause")
	await snap("pause")
	g.mode = "versus"
	g.start_match()
	await wait(125)
	key(KEY_KP_2)
	key(KEY_A)
	await wait(2)
	await snap("keys_2p")
	key(KEY_KP_2, false)
	key(KEY_A, false)
	g.pads[0].last = "pad"
	g.mode = "train"
	g.start_match()
	g.pads[0].last = "pad"
	await wait(5)
	await snap("pad_train")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.settings_path))


## Short rounds keep the tour under a minute.
func _weaken() -> void:
	for f in g.sim.p:
		f.hp = 420


func train_tour() -> void:
	await wait(90)
	await snap("menu")
	for i in 3:
		await tap(KEY_S)
	await tap(KEY_ENTER)
	await wait(10)
	await snap("help")
	await tap(KEY_ESCAPE)
	g.cursor = 2
	await tap(KEY_ENTER)
	await wait(40)
	await snap("select")
	g.cursor = 2
	await tap(KEY_ENTER)
	await wait(40)
	await snap("train")
	g.mission = 1
	# a human-style combo with raw keys: J J S+K, hold W, J J K L
	key(KEY_D)
	await until(func() -> bool: return absf(g.sim.p[0].x - g.sim.p[1].x) < 1.0)
	key(KEY_D, false)
	await tap(KEY_J)
	await wait(4)
	await tap(KEY_J)
	await wait(5)
	key(KEY_S)
	await tap(KEY_K)
	key(KEY_S, false)
	key(KEY_W)
	await until(func() -> bool: return g.sim.p[0].air, 60)
	key(KEY_W, false)
	for k in [KEY_J, KEY_J, KEY_K, KEY_L]:
		await tap(k)
		await wait(6)
	await snap("keys_combo")
	await wait(25)
	print("keyboard combo log: ", g.sim.p[1].log, " best ", g.best[0], " cleared ", g.cleared)
	await until(func() -> bool: return g.sim.p[1].state == Sim.FREE)
	g.mission = 2
	await tap(KEY_T)
	for want in [3, 5, 6, 8, 9]:
		await until(func() -> bool: return g.sim.p[1].combo >= want, 400)
		await snap("demo_hit%d" % want)
	g.mission = 3
	await tap(KEY_T)
	await until(func() -> bool: return g.sim.freeze > 5 and g.sim.p[0].move == "super", 400)
	await wait(22)
	await snap("super_freeze")
	await until(func() -> bool: return g.sim.p[1].combo >= 7, 400)
	await snap("super_nugget")
	# fries super and a block
	g.pick = [1, 0]
	g.start_match()
	g.mission = 3
	await tap(KEY_T)
	await until(func() -> bool: return g.sim.p[1].combo >= 8, 500)
	await snap("super_fries")
	g.mission = 0
	await tap(KEY_T)
	await until(func() -> bool: return g.sim.p[1].combo >= 4, 400)
	await snap("fries_thrust")


# the popcorn chicken's scoop loop, move by move, and its super
func pop_tour() -> void:
	g.mode = "train"
	g.pick = [4, 0]
	g.start_match()
	g.mission = 4
	await tap(KEY_T)
	for want in [3, 6, 7, 8, 9, 11]:
		await until(func() -> bool: return g.sim.p[1].combo >= want, 600)
		await wait(4)
		await snap("pop_hit%d" % want)
	g.mission = 0
	await tap(KEY_T)
	for want in [4, 5, 7, 8]:
		await until(func() -> bool: return g.sim.p[1].combo >= want, 600)
		await wait(4)
		await snap("pop_ground%d" % want)
	g.mission = 3
	await tap(KEY_T)
	await until(func() -> bool: return g.sim.p[1].combo >= 9, 500)
	await snap("pop_super")
	g.pick = [4, 4]
	g._show_picks()
	g.screen = "select"
	await wait(30)
	await snap("pop_select")
	g.screen = "help"
	await wait(3)
	await snap("pop_help")


# the longest routes of drumstick and wing, played by the demo bot
func new_tour() -> void:
	g.mode = "train"
	for job in [[2, 0, [3]], [2, 2, [4]], [2, 3, [3]], [3, 2, [8, 10, 12]], [3, 3, [7, 12]]]:
		g.pick = [job[0], 1]
		g.start_match()
		g.mission = job[1]
		await tap(KEY_T)
		for want in job[2]:
			await until(func() -> bool: return g.sim.p[1].combo >= want, 400)
			await snap("c%d_m%d_hit%d" % [job[0], job[1], want])
		if job[1] == 3 and job[0] == 2:
			await until(func() -> bool: return g.sim.p[0].state == Sim.THROW and g.sim.p[0].t > 20, 200)
			await snap("whirl")
	g.pick = [2, 3]
	g._show_picks()
	g.screen = "select"
	await wait(30)
	await snap("select")
	g.screen = "help"
	await wait(3)
	await snap("help")


# adventure: real key presses first, then a bot, with stops at the sights
func adv_tour() -> void:
	for f in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AdvView.save_path("nugget") + f))
	g.cursor = 3
	await tap(KEY_ENTER)
	await wait(30)
	await snap("advsel")
	await tap(KEY_ENTER)
	await wait(50)
	await snap("camp")
	var v: AdvView = g.adv
	var x: float = v.a.p.pos.x
	key(KEY_W)
	await wait(70)
	await snap("run")
	key(KEY_W, false)
	print("W runs forward: ", v.a.p.pos.x - x > 4.0)
	await tap(KEY_SPACE)
	await wait(4)
	print("space jumps: ", v.a.p.air)
	await wait(50)
	await tap(KEY_ESCAPE)
	await wait(5)
	await snap("pause")
	await tap(KEY_ESCAPE)
	print("resumed: ", g.screen)
	v.bot = AdvBot.new(1, 2)
	for job in [["mob", 5], ["combo", 12], ["air", 0], ["q", 1], ["spice", 0], ["q", 2], ["giant", 0], ["q", 3]]:
		match job[0]:
			"mob", "combo": await until(func() -> bool: return v.a.combo >= job[1], 2500)
			"air": await until(func() -> bool: return v.a.p.air and v.a.p.move != "", 2500)
			"q": await until(func() -> bool: return v.a.quest >= job[1], 7000)
			"spice": await until(func() -> bool: return v.a.zone == 2 and v.a.combo > 3, 3000)
			"giant": await until(func() -> bool: return v.a.mobs.any(func(m: Adv.Mob) -> bool: return m.kind == "giant" and m.state == "act"), 3000)
		await wait(5)
		await snap("%s%d" % job)
	print("fps ", Engine.get_frames_per_second())


# adventure moves of every fighter
func cast_tour() -> void:
	for c in g.CH.size():
		g.pick[0] = c
		g.start_adv(true)
		var v: AdvView = g.adv
		v.a.lv = 10
		v.a._refit()
		v.a.p.pos = Vector2(28, -1)
		v.cam_at = Vector3(28, 1, -1)
		v.yaw = -0.5
		for m in v.a.mobs:
			if m.kind == "dough" and m.spawn < 6:
				m.pos = Vector2(29.3 + m.spawn % 2 * 0.8, -2.0 + m.spawn * 0.5)
				m.max_hp = 9000
				m.hp = 9000
		await wait(25)
		for move in ["H", "S", "fS", "super"]:
			v.a.p.pos = Vector2(28, -1)
			v.a.p.dir = Vector2(1, 0)
			v.a.p.inv = 500
			v.a._start(move, Adv.In.new())
			await wait(int(v.a.p.m["s"]) + (14 if move == "super" else 3))
			await snap("%s_%s" % [g.CH[c], move])
			await wait(60)
		g.to_menu()
		await wait(3)


# one fighter with every weapon: --capture advgear <fighter>
func gear_tour(ch: String) -> void:
	g.pick[0] = g.CH.find(ch)
	g.start_adv(true)
	var v: AdvView = g.adv
	g.adv_hud.modulate.a = 0.0
	v.a.lv = 10
	v.a._refit()
	v.a.mobs.clear()
	v.a.respawns.clear()
	var sheet_of := Image.create(8 * 300, 3 * 330, false, Image.FORMAT_RGB8)
	var at := 0
	for w: String in Adv.WEAPONS:
		v.a.gear["weapon"] = {"k": w, "lv": 3, "rare": 2, "v": 5.0}
		v.a._arm()
		for move in ["idle", "run", "L", "H", "dH", "S", "jH", "super"]:
			var p := v.a.p
			p.pos = Vector2(28, -1)
			p.dir = Vector2(1, 0)
			p.air = move == "jH"
			p.y = 0.8 if p.air else 0.0
			p.vy = 0.05
			p.inv = 0
			v.a._ready_up()
			v.yaw = -0.2
			v.pitch = 0.2
			v.zoom = 6.5
			v.cam_at = Vector3(28.6, 1.1, 1)
			if move == "run":
				p.running = true
			await wait(14)
			if not move in ["idle", "run"]:
				v.a._start(move, Adv.In.new())
				await wait(int(p.m["s"]) + (12 if move == "super" else 3))
			v.zoom = 6.5
			await wait(1)
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			var side := shot.get_height() * 0.8
			shot = shot.get_region(Rect2i(int((shot.get_width() - side) / 2), int(side * 0.1), int(side), int(side * 1.1)))
			shot.resize(300, 330)
			sheet_of.blit_rect(shot, Rect2i(0, 0, 300, 330), Vector2i(at % 8 * 300, at / 8 * 330))
			at += 1
			await wait(3)
			if v.a.busy():
				v.a._ready_up()
	sheet_of.save_jpg("user://cap/gear_%s.jpg" % ch, 0.9)


# the bag, with real key presses
func bag_tour() -> void:
	g.pick[0] = 0
	g._adv_pick()
	g.start_adv(true)
	await wait(20)
	var a: Adv = g.adv.a
	a.gain(6000)
	a.mobs.clear()
	for q in [["fork", 0, 4.2], ["salt", 1, 8.1], ["cheese", 0, 5.0], ["knives", 1, 6.4], ["spatula", 3, 14.8], ["salt", 2, 12.5], ["salt", 0, 3.1], ["pepper", 2, 11.0], ["mayo", 1, 7.7], ["cheese", 0, 2.0]]:
		a.take({"k": q[0], "lv": 7, "rare": q[1], "v": q[2]})
	await wait(20)
	await snap("hud")
	await tap(KEY_B)
	print("bag open: ", g.screen == "advbag")
	await snap("bag")
	await tap(KEY_S)
	await wait(4)
	await snap("bag_spatula")
	await tap(KEY_K)
	print("asks before scrapping a legend: ", a.bag.size() == 5)
	await wait(4)
	await snap("bag_sure")
	await tap(KEY_J)
	print("spatula worn: ", a.gear["weapon"]["k"] == "spatula")
	await tap(KEY_D)
	await tap(KEY_D)
	print("wraps to the worn column: ", g.cursor < 7)
	g.cursor = 5
	await tap(KEY_ENTER)
	print("tidied: ", a.gear["salt"]["v"] == 12.5 and a.bag.size() == 2)
	await wait(4)
	await snap("bag_tidy")
	await tap(KEY_B)
	await wait(10)
	print("back to the game: ", g.screen == "adv", "  held: ", g.adv.in_hand)
	await snap("bag_back")
	await tap(KEY_TAB)
	await wait(4)
	await snap("stats2")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await wait(4)
	await snap("pause2")


# adventure, from a level 7 save on the boss's doorstep
func boss_tour() -> void:
	var made := Adv.new("wing", 1)
	made.gain(1700)
	made.quest = 3
	made.gear = {"salt": {"k": "salt", "lv": 5, "rare": 2, "v": 12.4}, "mayo": {"k": "mayo", "lv": 4, "rare": 0, "v": 5.5}}
	var file := FileAccess.open(AdvView.save_path("wing"), FileAccess.WRITE)
	file.store_string(JSON.stringify(made.to_dict()))
	file.close()
	g.pick[0] = 3
	g._adv_pick()
	await tap(KEY_ENTER)
	await wait(20)
	var v: AdvView = g.adv
	print("continues at level ", v.a.lv)
	v.a.p.pos = Vector2(80, 0)
	v.cam_at = Vector3(80, 1, 0)
	await wait(20)
	await snap("bridge")
	await tap(KEY_TAB)
	await wait(5)
	await snap("stats")
	await tap(KEY_J)
	print("point spent: ", v.a.stats["str"] == 1)
	await tap(KEY_TAB)
	v.bot = AdvBot.new(1, 2)
	await until(func() -> bool: return v.a.fighting_boss, 3000)
	await wait(60)
	await snap("boss_in")
	for act in ["rain", "ring", "leap", "spray"]:
		await until(func() -> bool: return v.a.boss.act == act and v.a.boss.state == "act" and v.a.boss.t > 30 or v.a.quest > 3, 2500)
		await snap("boss_" + act)
	await until(func() -> bool: return v.a.p.move == "super" and v.a.p.t > 14 or v.a.quest > 3, 2500)
	await snap("super")
	await until(func() -> bool: return v.a.quest > 3, 9000)
	await wait(40)
	await snap("win")
	var lv: int = v.a.lv
	g.to_menu()
	await wait(20)
	await snap("menu_after")
	g._adv_pick()
	await wait(10)
	await snap("saved")
	print("saved level matches: ", int(g.adv_save["lv"]) == lv, " quests ", Adv.quests_done(g.adv_save))


# stage 2, entered with a save from before there were stages
func fridge_tour() -> void:
	var file := FileAccess.open(AdvView.save_path("fries"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"v": 1, "lv": 9, "xp": 100, "points": 0, "quest": 4, "count": 0, "ticks": 30000, "stats": {"str": 8, "vit": 6, "agi": 2, "sau": 2},
		"gear": {"salt": {"k": "salt", "lv": 6, "rare": 1, "v": 10.0}, "cheese": {"k": "cheese", "lv": 5, "rare": 1, "v": 9.5}}}))
	file.close()
	g.pick[0] = 1
	g._adv_pick()
	await wait(5)
	await snap("oldsave")
	await tap(KEY_ENTER)
	await wait(40)
	await snap("portal")
	var hero: Adv = g.adv.a
	hero.p.pos = Vector2(-5.2, 0)
	await wait(30)
	await snap("warping")
	await wait(60)
	var v: AdvView = g.adv
	print("travelled to stage ", v.a.stage + 1, " same hero ", v.a == hero, " saved stage ", AdvView.read_save("fries")["stage"])
	await snap("camp")
	await wait(120)
	v.bot = AdvBot.new(1, 2)
	for job in [["combo", 8], ["crack", 0], ["q", 1], ["pea", 0], ["q", 2], ["milk", 0], ["q", 3]]:
		match job[0]:
			"combo": await until(func() -> bool: return v.a.combo >= job[1], 3000)
			"crack": await until(func() -> bool: return v.a.mobs.any(func(m: Adv.Mob) -> bool: return m.kind == "ice" and m.state == "act" and m.pos.distance_to(v.a.p.pos) < 5.0), 3000)
			"q": await until(func() -> bool: return v.a.quest >= job[1], 9000)
			"pea": await until(func() -> bool: return v.a.zone == 2 and v.a.shots.size() > 1, 5000)
			"milk": await until(func() -> bool: return v.a.mobs.any(func(m: Adv.Mob) -> bool: return m.kind == "milk" and m.state == "act"), 5000)
		await wait(5)
		await snap("%s%d" % job)
	print("fps ", Engine.get_frames_per_second(), " quest ", v.a.quest)


func fridge_boss_tour() -> void:
	g.pick[0] = 0
	g._adv_pick()
	g.start_adv(true)
	g.adv.a.gain(6000)
	g.adv.a.progress = [4, 3]
	g.adv.a.quest = 4
	g.travel(1)
	await wait(5)
	var v: AdvView = g.adv
	v.a.p.pos = Vector2(58, -30)
	v.cam_at = Vector3(58, 1, -30)
	v.yaw = -PI / 2
	await wait(30)
	await snap("bridge2")
	v.bot = AdvBot.new(1, 3)
	await until(func() -> bool: return v.a.fighting_boss, 3000)
	await wait(75)
	await snap("ib_in")
	for act in ["rain", "burst", "leap", "roll", "ring"]:
		await until(func() -> bool: return v.a.boss.act == act and v.a.boss.state == "act" and v.a.boss.t > 28 or v.a.quest > 3, 3000)
		await snap("ib_" + act)
	print("boss level ", v.a.boss.lv, " hero ", v.a.lv, " hp left ", v.a.boss.hp / v.a.boss.max_hp)
	await until(func() -> bool: return v.a.quest > 3, 9000)
	await wait(200)
	await snap("ib_win")
	await tap(KEY_TAB)
	await wait(4)
	await snap("ib_stats")
	print("stage 2 done: ", v.a.quest == 4, " still in stage ", g.adv.a.stage + 1, " fps ", Engine.get_frames_per_second())


# stage 3, walking in from the fridge
func grill_tour() -> void:
	g.pick[0] = 3
	g._adv_pick()
	g.start_adv(true)
	g.adv.a.from_dict({"lv": 17, "points": 32, "progress": [4, 4], "stage": 1, "gear": {"salt": {"k": "salt", "lv": 15, "rare": 2, "v": 20.0}, "cheese": {"k": "cheese", "lv": 15, "rare": 2, "v": 20.0}}})
	g.travel(1)
	await wait(5)
	var hero: Adv = g.adv.a
	hero.p.pos = hero.portals()[1][0] + Vector2(-1, 0)
	await wait(90)
	var v: AdvView = g.adv
	print("travelled to stage ", v.a.stage + 1, " same hero ", v.a == hero)
	await wait(130)
	await snap("camp")
	v.bot = AdvBot.new(1, 4)
	for job in [["combo", 6], ["fuse", 0], ["vent", 0], ["q", 1], ["line", 0], ["stuck", 0], ["q", 2], ["moo", 0], ["q", 3]]:
		match job[0]:
			"combo": await until(func() -> bool: return v.a.combo >= job[1], 3000)
			"fuse": await until(func() -> bool: return v.a.mobs.any(func(m: Adv.Mob) -> bool: return m.kind == "coal" and m.state == "wind" and m.t > 35), 4000)
			"vent": await until(func() -> bool: return AdvStages.ALL[2]["vents"].any(func(w: Array) -> bool: return v.a.vent(w) == 2 and v.a.p.pos.distance_to(Vector2(w[0], w[1])) < 7.0), 4000)
			"q": await until(func() -> bool: return v.a.quest >= job[1], 9000)
			"line": await until(func() -> bool: return v.a.hazards.any(func(z: Adv.Hazard) -> bool: return z.kind == "line" and z.t > 30), 5000)
			"stuck": await until(func() -> bool: return v.a.mobs.any(func(m: Adv.Mob) -> bool: return v.a.stuck(m) and m.t > 10), 5000)
			"moo": await until(func() -> bool: return v.a.mobs.any(func(m: Adv.Mob) -> bool: return m.kind == "moo" and m.state == "act" and m.act == "spit" and m.t > 60) or v.a.quest > 2, 5000)
		await wait(3)
		await snap("%s%d" % job)
	print("fps ", Engine.get_frames_per_second(), " quest ", v.a.quest)


func grill_boss_tour() -> void:
	g.pick[0] = 2
	g._adv_pick()
	g.start_adv(true)
	g.adv.a.gain(34000)
	g.adv.a.progress = [4, 4, 3]
	g.adv.a.quest = 4
	g.travel(2)
	await wait(5)
	var v: AdvView = g.adv
	v.a.p.pos = Vector2(8, -45)
	v.cam_at = Vector3(8, 1, -45)
	v.yaw = PI / 2
	await wait(30)
	await snap("bridge3")
	v.bot = AdvBot.new(1, 3)
	await until(func() -> bool: return v.a.fighting_boss, 3000)
	await wait(75)
	await snap("cb_in")
	for act in ["flip", "knives", "sweep", "flambe", "leap"]:
		await until(func() -> bool: return v.a.boss.act == act and v.a.boss.state == "act" and v.a.boss.t > 28 or v.a.quest > 3, 3000)
		await snap("cb_" + act)
	print("boss level ", v.a.boss.lv, " hero ", v.a.lv, " hp left ", v.a.boss.hp / v.a.boss.max_hp)
	await until(func() -> bool: return v.a.quest > 3, 9000)
	await wait(330)
	await snap("cb_win")
	await tap(KEY_TAB)
	await wait(4)
	await snap("cb_stats")
	print("stage 3 done: ", v.a.quest == 4, " still in stage ", g.adv.a.stage + 1, " fps ", Engine.get_frames_per_second())


# full match, cpu against cpu
func match_tour() -> void:
	await wait(10)
	g.pick = [0, 1]
	g.mode = "cpu"
	g.level = 2
	g.start_match()
	await wait(60)
	await snap("round")
	g.cpus[0] = Bots.Cpu.new(2, 3)
	_weaken()
	for r in 3:
		for i in 3:
			await wait(170)
			if not g.sim.over:
				await snap("fight")
		await until(func() -> bool: return g.sim.over, 4000)
		await wait(16)
		await snap("ko")
		await until(func() -> bool: return g.sim.over_t > 130 or g.screen == "result", 900)
		await snap("win")
		await until(func() -> bool: return g.screen == "result" or not g.sim.over, 900)
		if g.screen == "result":
			break
		await wait(3)
		g.cpus[0] = Bots.Cpu.new(2, 40 + r)
		_weaken()
	await wait(20)
	await snap("result")
	print("fps ", Engine.get_frames_per_second(), " screen ", g.screen, " wins ", g.wins)


## Contact sheets: every move and reaction on both fighters, frozen, facing each way.
func sheet() -> void:
	g.show_keys = false
	var shots := ["idle", "L", "dL", "H", "dH", "S", "fS", "dS", "jL", "jH", "jS", "throw", "super", "hit", "air", "down", "block", "dizzy", "win", "bites"]
	var base := 3 if "third" in OS.get_cmdline_user_args() else (2 if "second" in OS.get_cmdline_user_args() else 0)
	n = base * 10
	for side in 2:
		g.pick = [base + side, base + 1 - side]
		g.mode = "versus"
		var img := Image.create(1920, 1350, false, Image.FORMAT_RGB8)
		for i in shots.size():
			g.start_match()
			g.intro = 0
			g.hud.big = ""
			var tag: String = shots[i]
			for f: Sim.F in g.sim.p:
				f.x = -1.9 if f.id == 0 else 1.9
				if f.moves.has(tag):
					f.state = Sim.ATK
					f.move = tag
					f.m = f.moves[tag]
					f.t = int(f.m["s"]) + 2
					if tag.begins_with("j"):
						f.air = true
						f.y = 0.8
				match tag:
					"hit": f.state = Sim.HIT
					"air":
						f.state = Sim.AIRHIT
						f.y = 0.9
					"down":
						f.state = Sim.DOWN
						f.hp = 0
					"block": f.state = Sim.BLOCK
					"dizzy": f.state = Sim.DIZZY
					"bites": f.hp = 200 if f.id == 0 else 500
				f.face = 1 if f.id == 0 else -1
			if tag == "win":
				g.sim.over = true
				g.sim.over_t = 60
				g.sim.winner = 0
			g.sim.stop = 999
			await wait(26)
			await RenderingServer.frame_post_draw
			var pic := get_viewport().get_texture().get_image()
			pic.convert(Image.FORMAT_RGB8)
			var part := pic.get_region(Rect2i(0, pic.get_height() / 6, pic.get_width(), pic.get_height() * 7 / 10))
			part.resize(480, 270)
			img.blit_rect(part, Rect2i(0, 0, 480, 270), Vector2i(i % 4 * 480, i / 4 * 270))
		img.save_jpg("user://cap/sheet%d.jpg" % (base + side), 0.88)
	for c in [base, base + 1]:
		for tag in ["hurt", "down"]:
			g.pick = [c, c]
			g.start_match()
			g.intro = 0
			g.hud.big = ""
			for f: Sim.F in g.sim.p:
				f.x = -0.9 if f.id == 0 else 0.9
				f.hp = 200
				if tag == "down":
					f.state = Sim.DOWN
			g.sim.stop = 999
			await wait(45)
			await snap("mirror%d_%s" % [c, tag])
	print("fps ", Engine.get_frames_per_second())
