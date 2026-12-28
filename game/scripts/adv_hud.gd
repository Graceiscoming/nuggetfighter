class_name AdvHud
extends Hud
## Health, sauce, level, quest, map and stat screen for adventure mode.

var pop := 0.0
var hurt_t := 0.0
var ghost_hp := 1.0


func _process(dt: float) -> void:
	callout_t = maxf(0.0, callout_t - dt)
	big_t += dt
	pop = lerpf(pop, 0.0, 1.0 - exp(-dt * 12.0))
	hurt_t = maxf(0.0, hurt_t - dt * 2.2)
	queue_redraw()


func _draw() -> void:
	hot.clear()
	match g.screen:
		"advsel": _advsel()
		"adv":
			_world()
			_status()
			_banner()
		"advstat":
			_stats()
		"advbag":
			_bag()
		"advpause":
			_status()
			_dim(0.6)
			text("พัก", Vector2(W / 2, 200), 64, GOLD, 1, 14)
			_items(g.adv_pause_rows(), 425, 240)
			text("เกมเซฟให้อัตโนมัติทุกครั้งที่เวลอัป จบภารกิจ และพักที่แคมป์", Vector2(W / 2, 624), 20, CREAM, 1, 6)


func _advsel() -> void:
	_dim(0.45)
	text("ผจญภัย: ตะลุยครัวนรก", Vector2(W / 2, 92), 54, GOLD, 1, 14)
	text("เดินอิสระ ตีมอนสเตอร์ เก็บเวล ปราบบอส แล้วเปิดประตูไปด่านต่อไป", Vector2(W / 2, 134), 23, CREAM, 1, 6)
	_items(g.adv_rows(), 415, 180, 62, 440)
	var c: Dictionary = Moves.CHARS[g.CH[g.pick[0]]]
	text(c["name"], Vector2(320, 520), 40, CREAM, 1, 10)
	text(c["tag"], Vector2(320, 552), 21, GOLD, 1, 6)
	var d: Dictionary = g.adv_save
	if not d.is_empty():
		text("เซฟ: เวล %d   ด่าน %d   เล่นไป %d นาที   ภารกิจ %d/%d" % ([d["lv"], int(d.get("stage", 0)) + 1, int(d.get("ticks", 0)) / 3600] + Adv.quests_done(d)), Vector2(W / 2, 600), 22, Color(0.6, 1, 0.5), 1, 6)
	text("แต่ละตัวมีเซฟของตัวเอง   ↑↓ เลื่อน   ←→ เปลี่ยน   Enter ตกลง   Esc กลับ", Vector2(W / 2, 692), 18, CREAM, 1, 5, plain)


func _screen(v: AdvView, at: Vector3) -> Vector2:
	return v.cam.unproject_position(at) if not v.cam.is_position_behind(at) else Vector2(-999, -999)


func _world() -> void:
	var v: AdvView = g.adv
	for m in v.a.mobs:
		if v.a.is_boss(m) or m.hp <= 0 or m.pos.distance_to(v.a.p.pos) > (11.0 if m.max_poise == 0.0 else 22.0):
			continue
		var s := _screen(v, Vector3(m.pos.x, m.y + m.h + 0.45, m.pos.y))
		if s.x < -100:
			continue
		var tough := m.lv - v.a.lv
		text("%s Lv.%d" % [Adv.KINDS[m.kind]["name"], m.lv], s, 15, Color(1, 0.45, 0.35) if tough >= 2 else CREAM, 1, 5)
		if m.seen < 300 or m.max_poise > 0.0:
			var w := 60.0 if m.max_poise == 0.0 else 130.0
			draw_rect(Rect2(s.x - w / 2 - 1, s.y + 4, w + 2, 8), INK)
			draw_rect(Rect2(s.x - w / 2, s.y + 5, w * m.hp / m.max_hp, 6), RED.lightened(0.1))
			if m.max_poise > 0.0:
				draw_rect(Rect2(s.x - w / 2, s.y + 13, w * (clampf(m.poise / m.max_poise, 0, 1) if m.state != "broken" else 0.0), 3), GOLD)
	for n in v.numbers:
		var t: float = n["t"]
		var s := _screen(v, n["pos"] + Vector3(0, t * 1.6, 0))
		var col: Color = n["col"]
		text(n["text"], s, int(n["size"] * (1.0 + maxf(0.0, 0.12 - t) * 5.0)), Color(col, clampf((0.9 - t) * 3.0, 0, 1)), 1, 6)


func _meter(r: Rect2, v: float, col: Color) -> void:
	draw_rect(r.grow(3), INK)
	draw_rect(r, Color(0.25, 0.1, 0.08))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), col)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y * 0.3)), Color(1, 1, 1, 0.2))


func _status() -> void:
	var v: AdvView = g.adv
	var a := v.a
	var p := a.p
	if hurt_t > 0.0 or p.hp < p.max_hp * 0.25:
		var k := maxf(hurt_t * 0.35, 0.12 + 0.08 * sin(g.clock * 6.0) if p.hp < p.max_hp * 0.25 else 0.0)
		for i in 5:
			draw_rect(Rect2(0, 0, W, 720).grow(-i * 14), Color(0.9, 0.05, 0.0, k * (1.0 - i * 0.2)), false, 14)
	# health, sauce, experience
	draw_circle(Vector2(66, 66), 42, INK)
	draw_circle(Vector2(66, 66), 37, RED)
	text("เวล", Vector2(66, 50), 15, CREAM, 1, 0)
	text(str(a.lv), Vector2(66, 84), 36, GOLD, 1, 0)
	var part := p.hp / p.max_hp
	ghost_hp = maxf(part, ghost_hp - 0.006)
	text(Moves.CHARS[p.ch]["name"], Vector2(118, 40), 20, CREAM, 0, 5)
	_meter(Rect2(118, 48, 300, 20), ghost_hp, Color(1, 1, 1, 0.75))
	draw_rect(Rect2(118, 48, 300 * part, 20), Color(1.0, 0.72, 0.16) if part > 0.28 else Color(1, 0.25, 0.1))
	text("%d / %d" % [p.hp, p.max_hp], Vector2(268, 64), 16, CREAM, 1, 4)
	var full := p.meter >= 100.0
	_meter(Rect2(118, 76, 240, 11), p.meter / 100.0, Color(1.0, 0.35 + 0.3 * sin(g.clock * 12.0), 0.1) if full else Color(0.85, 0.16, 0.08))
	text(("ซูเปอร์พร้อม! กด %s" % ("RT" if v.using_pad else "O") if a.knows("super") else "ซูเปอร์ปลดล็อกเวล 5") if full else "ซอส", Vector2(366, 88), 14, GOLD if full else CREAM, 0, 4)
	_meter(Rect2(118, 95, 240, 6), a.xp / a.need() if a.lv < Adv.MAX_LV else 1.0, Color(0.45, 0.9, 0.35))
	text("EXP %d/%d" % [a.xp, a.need()] if a.lv < Adv.MAX_LV else "เวลเต็ม", Vector2(366, 103), 13, Color(0.6, 1, 0.5), 0, 4)
	if a.points > 0 and g.screen == "adv":
		text("มีแต้มอัป %d แต้ม! กด Tab" % a.points, Vector2(118, 130), 20, Color(GOLD, 0.65 + 0.35 * sin(g.clock * 6.0)), 0, 6)
	_quest(v)
	_map(v)
	if p.chill > 0 and p.hp > 0:
		for i in 4:
			draw_rect(Rect2(0, 0, W, 720).grow(-i * 16), Color(0.45, 0.8, 1.0, minf(p.chill / 60.0, 1.0) * 0.28 * (1.0 - i * 0.24)), false, 16)
		text("หนาว! วิ่งช้า  แดชสลัดออกได้", Vector2(118, 156), 19, Color(0.6, 0.9, 1.0), 0, 6)
	if p.focus > 0:
		text("ดาเมจ +30%%  %.1f" % (p.focus / 60.0), Vector2(118, 182), 18, Color(0.5, 0.85, 1.0), 0, 6)
	if v.end_t > 0.0 and v.end_t < 15.0 and g.screen == "adv":
		var k := clampf(minf(15.0 - v.end_t, v.end_t), 0, 1)
		draw_rect(Rect2(330, 190, 620, 270), Color(INK, 0.86 * k))
		draw_rect(Rect2(330, 190, 620, 270), Color(GOLD, k), false, 3)
		text("ครัวนรกสงบแล้ว!", Vector2(W / 2, 252), 46, Color(GOLD, k), 1, 12)
		text("%s รอดมาได้ ไม่โดนใครกิน" % Moves.CHARS[p.ch]["name"], Vector2(W / 2, 292), 23, Color(CREAM, k), 1, 6)
		text("เวล %d    เวลาเล่น %d นาที    ตาย %d ครั้ง" % [a.lv, a.ticks / 3600, a.deaths], Vector2(W / 2, 346), 24, Color(CREAM, k), 1, 6)
		text("ล้มมอนสเตอร์ %d ตัว    คอมโบสูงสุด %d ฮิต" % [a.kills, a.best], Vector2(W / 2, 384), 24, Color(CREAM, k), 1, 6)
		text("ขอบคุณที่เล่นนะ  เดินเก็บเวลต่อได้เลย", Vector2(W / 2, 432), 20, Color(0.6, 1, 0.5, k), 1, 6)
	if a.warp > 0 and a.warp < 50:
		_meter(Rect2(W / 2 - 110, 600, 220, 12), a.warp / 50.0, Color(0.4, 0.85, 1.0))
		text("กำลังออกเดินทาง...", Vector2(W / 2, 592), 20, CREAM, 1, 6)
	if g.screen != "adv":
		return
	# running commentary
	for i in v.feed.size():
		var f: Array = v.feed[i]
		text(f[0], Vector2(W - 30, 330 + i * 27), 18, Color(f[1], clampf(f[2], 0, 1)), 2, 5)
	if v.saved_t > 0.0:
		text("เซฟแล้ว", Vector2(W - 30, 700), 15, Color(CREAM, clampf(v.saved_t, 0, 1)), 2, 4)
	if a.combo >= 2:
		var c := GOLD.lerp(RED.lightened(0.15), clampf((a.combo - 3) / 25.0, 0, 1))
		text("%d ฮิต" % a.combo, Vector2(60, 330), int(52 + 24 * pop), Color(c, clampf(a.combo_left / 30.0, 0, 1)), 0, 12)
		text("EXP +%d%%" % int(minf(a.combo, 30) / 0.6), Vector2(62, 358), 18, Color(0.6, 1, 0.5, clampf(a.combo_left / 30.0, 0, 1)), 0, 5)
	if callout_t > 0.0:
		text(callout, Vector2(W / 2, 250), int(lerpf(84, 50, clampf((1.2 - callout_t) * 7.0, 0, 1))), Color(callout_col, clampf(callout_t * 3, 0, 1)), 1, 14)
	if v.zone_t > 0.0 and not a.fighting_boss and a.warp == 0:
		text(a.zone_names[a.zone], Vector2(W / 2, 170), 46, Color(CREAM, clampf(minf(v.zone_t, 3.0 - v.zone_t + 0.2) * 2.0, 0, 1)), 1, 12)
	if v.level_t > 0.0 and (big == "" or big_t > big_life):
		var k := clampf((3.2 - v.level_t) * 5.0, 0, 1)
		var al := clampf(v.level_t * 2.0, 0, 1)
		text("เวลอัป!  %d" % a.lv, Vector2(W / 2, 480), int(lerpf(110, 62, k)), Color(GOLD, al), 1, 16)
		if v.unlock_text != "":
			text(v.unlock_text, Vector2(W / 2, 522), 28, Color(0.6, 1, 0.5, al), 1, 8)
	if a.boss != null and a.fighting_boss:
		var b := a.boss
		text("%s  Lv.%d" % [Adv.KINDS[b.kind]["name"], b.lv], Vector2(W / 2, 556), 24, CREAM, 1, 8)
		_meter(Rect2(290, 566, 700, 18), b.hp / b.max_hp, Color(0.95, 0.2, 0.08))
		_meter(Rect2(290, 590, 700, 6), clampf(b.poise / b.max_poise, 0, 1) if b.state != "broken" else 0.0, GOLD)
	if g.show_keys:
		_keys_adv(v)


func _quest(v: AdvView) -> void:
	var a := v.a
	var done: bool = a.quest >= a.quests.size()
	var s := ("จบด่าน %d แล้ว! ตามลูกศรไปประตูแสง" if a.stage + 1 < AdvStages.ALL.size() else "จบครบ %d ด่านแล้ว! เดินเล่นเก็บเวลต่อได้") % (a.stage + 1) if done else "%s  %d/%d" % [a.quests[a.quest]["text"], a.count, a.quests[a.quest]["n"]]
	var w := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40
	slab(Rect2(W / 2 - w / 2, 22, w, 62), Color(INK, 0.7), 10)
	text("ภารกิจ", Vector2(W / 2, 44), 15, GOLD, 1, 0)
	text(s, Vector2(W / 2, 73), 22, Color(0.6, 1, 0.5) if v.quest_flash > 0.0 and fmod(v.quest_flash, 0.5) > 0.25 else CREAM, 1, 0)


func _map(v: AdvView) -> void:
	var a := v.a
	var box := Rect2(W - 262, 22, 240, 146)
	draw_rect(box, Color(INK, 0.66))
	var all := Rect2(a.arena - Vector2.ONE * Adv.ARENA_R, Vector2.ONE * Adv.ARENA_R * 2.0)
	for n: String in a.land:
		var r: Array = a.land[n]
		all = all.expand(Vector2(r[0], r[1])).expand(Vector2(r[2], r[3]))
	var k := minf(222.0 / all.size.x, 128.0 / all.size.y)
	var o := box.get_center() - all.get_center() * k
	var cols := {"camp": Color(0.72, 0.45, 0.22), "flour": Color(0.62, 0.68, 0.74), "spice": Color(0.8, 0.35, 0.25), "sink": Color(0.4, 0.62, 0.5),
		"butter": Color(0.85, 0.68, 0.25), "frost": Color(0.55, 0.75, 0.9), "veg": Color(0.35, 0.6, 0.35), "dairy": Color(0.7, 0.72, 0.8),
		"mat": Color(0.65, 0.52, 0.28), "coals": Color(0.42, 0.38, 0.38), "grill": Color(0.62, 0.25, 0.18), "pan": Color(0.7, 0.55, 0.3)}
	for n: String in a.land:
		var r: Array = a.land[n]
		if a.open(n):
			draw_rect(Rect2(o + Vector2(r[0], r[1]) * k, Vector2(r[2] - r[0], r[3] - r[1]) * k), cols.get(n, Color(0.85, 0.65, 0.35)))
	draw_circle(o + a.arena * k, Adv.ARENA_R * k, [Color(0.45, 0.15, 0.1), Color(0.6, 0.3, 0.45), Color(0.55, 0.35, 0.18)][a.stage])
	for w: Array in a.portals():
		draw_circle(o + w[0] * k, 4.0, Color(0.4, 0.85, 1.0), false, 2.0)
	for m in a.mobs:
		if m.hp > 0:
			var big := m.max_poise > 0.0
			if big or m.pos.distance_to(a.p.pos) < 30.0:
				draw_circle(o + m.pos * k, 4.5 if big else 2.0, GOLD if big else Color(1, 0.2, 0.1))
	var at := o + a.p.pos * k
	var d := a.p.dir
	draw_colored_polygon(PackedVector2Array([at + d * 8, at + d.rotated(2.5) * 6, at + d.rotated(-2.5) * 6]), Color.WHITE)
	draw_rect(box, Color(CREAM, 0.4), false, 1.5)


func _keys_adv(v: AdvView) -> void:
	var a := v.a
	var pad := v.using_pad
	var none := Color(0, 0, 0, 0)
	var pulse := 0.65 + 0.35 * sin(g.clock * 10.0)
	var special := "ท่าพิเศษ" if a.knows("S") else "เวล 3"
	var sup := "ซูเปอร์" if a.knows("super") else "เวล 5"
	var cells := [
		["ก้าน" if pad else "WASD", "เดิน", 72, false, none],
		["ก้านขวา" if pad else "Q E", "หมุนกล้อง", 72, false, none],
		["X" if pad else "J", "เบา", 58, v.held.get("l", false), none],
		["Y" if pad else "K", "หนัก", 58, v.held.get("h", false), none],
		["B" if pad else "L", special, 66, v.held.get("s", false), none],
		["A" if pad else "Space", "กระโดด", 72, v.held.get("jump", false), none],
		["RB" if pad else "I", "แดชหลบ", 66, v.held.get("dash", false), none],
		["RT" if pad else "O", sup, 66, v.held.get("sup", false), Color(GOLD, pulse) if a.p.meter >= 100.0 and a.knows("super") else none],
		["LB" if pad else "U", "ดื่มซอส x%d" % a.potions, 82, v.held.get("heal", false), Color(0.4, 1, 0.4, pulse) if a.potions > 0 and a.p.hp < a.p.max_hp * 0.4 else none],
		["Back" if pad else "B", "กระเป๋า", 66, false, Color(GOLD, pulse) if a.news else none],
		["Back" if pad else "Tab", "อัปเวล", 66, false, Color(GOLD, pulse) if a.points > 0 else none],
	]
	var total := 0.0
	for c in cells:
		total += c[2]
	var x := (W - total) * 0.5
	var y := 654.0
	for c in cells:
		var r := Rect2(x + 2, y, c[2] - 6, 28)
		var on: bool = c[3]
		var glow: Color = c[4]
		if glow.a > 0.0:
			draw_rect(r.grow(3), glow)
		draw_rect(r, GOLD if on else Color(INK, 0.72))
		draw_rect(r, Color(CREAM, 0.95 if on else 0.45), false, 1.5)
		var mid := r.get_center().x
		text(c[0], Vector2(mid, y + 20), 17 if c[0].length() < 3 else 14, INK if on else CREAM, 1, 0)
		text(c[1], Vector2(mid, y + 45), 13, Color(glow, 1.0) if glow.a > 0.0 else CREAM, 1, 4)
		x += c[2]


func _slot_name(k: String) -> String:
	return "อาวุธ" if k == "weapon" else Adv.GEAR[k][0]


func _cell(r: Rect2, i: int, q: Dictionary, empty: String) -> void:
	var on: bool = g.cursor == i
	draw_rect(r, Color(RED, 0.8) if on else Color(INK, 0.8))
	draw_rect(r, GOLD if on else Color(CREAM, 0.25), false, 3.0 if on else 1.5)
	hot.append([r, i])
	if q.is_empty():
		text(empty, r.position + Vector2(18, 36), 20, Color(CREAM, 0.4), 0, 0)
		return
	var col := AdvView.rare_col(q["rare"])
	draw_rect(Rect2(r.position, Vector2(7, r.size.y)), col)
	text(Adv.title_of(q), r.position + Vector2(18, 25), 21, col, 0, 4)
	text("%s   %s" % [Adv.boost_of(q), Adv.RARITY[q["rare"]]], r.position + Vector2(18, 48), 16, CREAM, 0, 0)


func _bag() -> void:
	_dim(0.82)
	var a: Adv = g.adv.a
	var pad: bool = g.adv.using_pad
	text("กระเป๋า", Vector2(W / 2, 74), 48, GOLD, 1, 12)
	text("ใส่อยู่", Vector2(90, 112), 24, GOLD, 0, 6)
	text("ในกระเป๋า %d/%d" % [a.bag.size(), Adv.BAG], Vector2(500, 112), 24, RED.lightened(0.3) if a.bag.size() >= Adv.BAG else GOLD, 0, 6)
	for i in g.BAG_SLOTS.size():
		var k: String = g.BAG_SLOTS[i]
		_cell(Rect2(90, 126 + i * 64, 340, 58), i, a.gear.get(k, {}), "%s: ว่าง" % _slot_name(k))
	for i in 2:
		var r := Rect2(90, 456 + i * 48, 340, 42)
		var at: int = g.BAG_SLOTS.size() + i
		draw_rect(r, RED if g.cursor == at else Color(INK, 0.8))
		draw_rect(r, GOLD if g.cursor == at else Color(CREAM, 0.25), false, 2.0)
		text(["จัดเครื่องปรุงให้เลย", "กลับไปเล่น"][i], r.get_center() + Vector2(0, 8), 21, CREAM, 1, 0)
		hot.append([r, at])
	for i in Adv.BAG:
		var q: Dictionary = a.bag[i] if i < a.bag.size() else {}
		var r := Rect2(500 + i / 6 * 352, 126 + i % 6 * 64, 340, 58)
		_cell(r, g.BAG_AT + i, q, "")
		if not q.is_empty() and a.beats(q):
			text("▲", r.position + Vector2(322, 36), 20, Color(0.5, 1, 0.5), 1, 4)
	_bag_note(a, Rect2(90, 562, 1102, 90))
	text(("A ใส่ / ถอด   X ย่อยเป็น EXP   Start กลับ" if pad else "WASD เลือก   Enter / J ใส่ หรือถอด   K ย่อยเป็น EXP   B / Esc กลับไปเล่น"), Vector2(W / 2, 692), 18, CREAM, 1, 5, plain)


## What the thing under the cursor does, and how it compares.
func _bag_note(a: Adv, r: Rect2) -> void:
	draw_rect(r, Color(INK, 0.85))
	draw_rect(r, Color(CREAM, 0.3), false, 1.5)
	var at := r.position + Vector2(20, 34)
	var i: int = g.cursor
	var inside: bool = i >= g.BAG_AT
	var q := {}
	if inside and i - g.BAG_AT < a.bag.size():
		q = a.bag[i - g.BAG_AT]
	elif i < g.BAG_SLOTS.size():
		q = a.gear.get(g.BAG_SLOTS[i], {})
	elif i == g.BAG_SLOTS.size():
		text("ใส่เครื่องปรุงชิ้นที่ดีที่สุดให้ แล้วย่อยชิ้นที่แย่กว่าเป็น EXP  (ไม่ยุ่งกับอาวุธ)", at, 21, CREAM, 0, 0)
	if q.is_empty():
		return
	var weapon := Adv.WEAPONS.has(q["k"])
	var line := "%s  เวล %d" % [Adv.title_of(q), q["lv"]]
	if weapon:
		line += "   " + Adv.WEAPONS[q["k"]]["note"]
	text(line, at, 22, AdvView.rare_col(q["rare"]), 0, 0)
	if not inside:
		if a.bag.size() >= Adv.BAG:
			text("กระเป๋าเต็ม ถอดไม่ได้", at + Vector2(0, 34), 19, RED.lightened(0.3), 0, 0)
		return
	if g.bag_sure == i - g.BAG_AT:
		text("ของ%s! กดย่อยอีกครั้งเพื่อยืนยัน" % Adv.RARITY[q["rare"]], at + Vector2(0, 34), 20, RED.lightened(0.3), 0, 0)
		return
	var worn: Dictionary = a.gear.get(Adv.slot_of(q), {})
	var diff := float(q["v"]) - float(worn.get("v", 0.0))
	text("เทียบกับที่ใส่อยู่ %+.1f%%     ย่อยได้ %d EXP" % [diff, Adv.worth(q)], at + Vector2(0, 34), 19, Color(0.5, 1, 0.5) if diff > 0 else CREAM, 0, 0)
	if weapon:
		var w: Dictionary = Adv.WEAPONS[q["k"]]
		text("แรง x%.2f   ไกล +%.1f   กว้าง x%.1f   เร็ว x%.2f   ทำเสียหลัก x%.1f" % [w["dmg"], w["reach"], w["wide"], 1.0 / w["slow"], w["stagger"]], at + Vector2(480, 34), 19, GOLD, 0, 0)


func _stats() -> void:
	_dim(0.8)
	var a: Adv = g.adv.a
	text("ตัวละคร  เวล %d" % a.lv, Vector2(W / 2, 108), 46, GOLD, 1, 12)
	text("แต้มเหลือ %d" % a.points, Vector2(330, 160), 28, Color(0.6, 1, 0.5) if a.points > 0 else CREAM, 1, 7)
	_items(g.adv_stat_rows(), 90, 176, 54, 480)
	text("ค่าพลัง", Vector2(640, 160), 26, GOLD, 0, 6)
	var rows := ["เลือด  %d" % a.p.max_hp, "ดาเมจ  x%.2f" % a.power(), "คริติคอล  %d%%" % int(a.crit() * 100), "ล้มมอนสเตอร์  %d ตัว" % a.kills, "คอมโบสูงสุด  %d ฮิต" % a.best]
	for i in rows.size():
		text(rows[i], Vector2(640, 196 + i * 30), 21, CREAM, 0, 5)
	text("ของที่ใส่อยู่", Vector2(930, 160), 26, GOLD, 0, 6)
	var i := 0
	for k: String in g.BAG_SLOTS:
		var has := a.gear.has(k)
		text(("%s  %s (%s)" % [Adv.title_of(a.gear[k]), Adv.boost_of(a.gear[k]), Adv.RARITY[a.gear[k]["rare"]]]) if has else "%s  ยังไม่มี" % _slot_name(k), Vector2(930, 196 + i * 30), 18, AdvView.rare_col(a.gear[k]["rare"]) if has else Color(CREAM, 0.5), 0, 5)
		i += 1
	text("คอมโบ", Vector2(640, 400), 26, GOLD, 0, 6)
	var tips := [["J J J K", 0], ["J J J K K → Space → J J K L  งัดลอยแล้วตามไปทุบ", 2], ["J J J K L  จบด้วยท่าพิเศษ", 3], ["วิ่ง + L  พุ่งเข้าใส่", 4], ["O  ซูเปอร์ (ซอสเต็มหลอด)", 5], ["J J J K K L  สวนขึ้นฟ้า", 6]]
	for j in tips.size():
		var ok: bool = a.lv >= tips[j][1]
		text(("" if ok else "[เวล %d] " % tips[j][1]) + tips[j][0], Vector2(640, 434 + j * 29), 19, CREAM if ok else Color(CREAM, 0.45), 0, 5)
	var perks := [[8, "แดชถี่ขึ้นเท่าตัว"], [10, "คอมโบเกิน 10 ฮิต ดาเมจ +15%"], [12, "ซูเปอร์แรงขึ้น 40%"], [14, "พกซอสได้ 5 ขวด"],
		[16, "คอมโบเกิน 20 ฮิต ดูดเลือด"], [18, "หลบสวยแล้วดาเมจ +30% 3 วิ"], [20, "ซอส 1 ขวดฟื้นเลือด 70%"], [22, "ฮึดสู้ รอดตาย 1 ครั้งต่อการพัก"]]
	for j in perks.size():
		var got: bool = a.lv >= perks[j][0]
		text(("" if got else "[เวล %d] " % perks[j][0]) + perks[j][1], Vector2(110, 514 + j * 21), 17, CREAM if got else Color(CREAM, 0.45), 0, 5)
	text("↑↓ เลือก   Enter / J อัป   Tab / Esc กลับไปเล่น", Vector2(W / 2, 692), 18, CREAM, 1, 5, plain)
