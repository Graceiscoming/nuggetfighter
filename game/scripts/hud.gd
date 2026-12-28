class_name Hud
extends Control
## Everything 2D is drawn here each frame from the state in main.

const INK := Color(0.1, 0.03, 0.02)
const CREAM := Color(1.0, 0.95, 0.85)
const GOLD := Color(1.0, 0.76, 0.2)
const RED := Color(0.9, 0.13, 0.07)
const W := 1280.0

var g: Node  # main
var bold := SystemFont.new()
var plain := SystemFont.new()
var ghost := [9999.0, 9999.0]
var combo := [{}, {}]
var callout := ""
var callout_t := 0.0
var callout_col := GOLD
var big := ""
var big_t := 0.0
var big_life := 1.0
var hot: Array = []  # [Rect2, index]


func _init(main: Node) -> void:
	g = main
	for f in [bold, plain]:
		f.font_names = PackedStringArray(["Leelawadee UI", "Tahoma", "Segoe UI"])
	bold.font_weight = 700
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func say(s: String, life := 1.1) -> void:
	big = s
	big_t = 0.0
	big_life = life


func shout(s: String, col := GOLD) -> void:
	callout = s
	callout_t = 1.2
	callout_col = col


func reset() -> void:
	ghost = [9999.0, 9999.0]
	combo = [{}, {}]
	callout_t = 0.0
	big = ""


func _process(dt: float) -> void:
	callout_t = maxf(0.0, callout_t - dt)
	big_t += dt / Engine.time_scale
	for i in 2:
		if not combo[i].is_empty():
			combo[i]["pop"] = lerpf(combo[i]["pop"], 0.0, 1.0 - exp(-dt * 14.0))
			if combo[i]["done"]:
				combo[i]["left"] -= dt
				if combo[i]["left"] <= 0.0:
					combo[i] = {}
	queue_redraw()


func text(s: String, pos: Vector2, size: int, col := CREAM, align := 0, line := 6, font: Font = bold) -> void:
	# align: 0 left, 1 centre, 2 right. pos is the baseline.
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w * align * 0.5, 0)
	if line > 0:
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, line, Color(INK, col.a))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func slab(r: Rect2, col: Color, skew := 0.0) -> void:
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(skew, 0), r.position + Vector2(r.size.x + skew, 0),
		r.end, r.position + Vector2(0, r.size.y)]), col)


func _draw() -> void:
	hot.clear()
	match g.screen:
		"menu": _menu()
		"select": _select()
		"help": _help()
		"fight":
			_bars()
			_combos()
			if g.mode == "train":
				_training()
			if g.show_keys:
				_key_bar(0)
				if g.mode == "versus":
					_key_bar(1)
			_banner()
		"pause":
			_bars()
			_pause()
		"result":
			_bars()
			_result()


# ---------------------------------------------------------------- fight

func _bars() -> void:
	var sim: Sim = g.sim
	for i in 2:
		var f := sim.p[i]
		ghost[i] = maxf(f.hp, minf(ghost[i], f.max_hp) - (0.0 if sim.hurt(f) else 9.0))
		var m := i == 1
		var sk := 16.0 if m else -16.0
		_bar(Rect2(60, 34, 510, 34), float(f.hp) / f.max_hp, ghost[i] / f.max_hp, m, sk, Color(1.0, 0.72, 0.16) if f.hp > f.max_hp * 0.28 else Color(1, 0.25, 0.1))
		# crust (guard) gauge
		_bar(Rect2(150, 76, 420, 9), f.crisp / 100.0, 0.0, m, sk * 0.3, Color(0.96, 0.88, 0.66) if f.crisp > 35 else Color(1, 0.4, 0.2))
		var c: Dictionary = Moves.CHARS[f.ch]
		var ax := W - 60 if m else 60.0
		var who: String = g.names[i]
		text("%s  %s" % [c["name"], who] if not m else "%s  %s" % [who, c["name"]], Vector2(ax, 112), 24, CREAM, 2 if m else 0)
		text("ความกรอบ", Vector2(W - 140 if m else 140.0, 86), 13, CREAM, 0 if m else 2, 4)
		for k in g.need:
			var x: float = 548.0 - k * 26.0
			var ce := Vector2(W - x if m else x, 104)
			draw_circle(ce, 9, INK)
			draw_circle(ce, 6.5, GOLD if g.wins[i] > k else Color(0.35, 0.2, 0.15))
		# sauce
		var full: bool = f.meter >= 100.0
		var col := Color(1.0, 0.3 + 0.3 * sin(g.clock * 12.0), 0.1) if full else (Color(0.95, 0.2, 0.08) if f.meter >= 50 else Color(0.62, 0.12, 0.08))
		_bar(Rect2(60, 672, 350, 20), f.meter / 100.0, 0.0, m, sk * 0.6, col)
		var mid := W - 235 if m else 235.0
		draw_line(Vector2(mid, 670), Vector2(mid, 694), CREAM, 2)
		text("ซูเปอร์พร้อม!" if full else "ซอส", Vector2(ax, 664), 18, GOLD if full else CREAM, 2 if m else 0, 5)
		text("ระเบิดแป้งพร้อม" if f.burst else "ระเบิดแป้งใช้แล้ว", Vector2(W - 412 if m else 412.0, 664), 14, Color(0.5, 0.85, 1) if f.burst else Color(0.55, 0.5, 0.48), 0 if m else 2, 4)
	var secs := ceili(sim.time_left / 60.0)
	text("∞" if g.mode == "train" else str(secs), Vector2(W / 2, 82), 54, RED.lightened(0.3) if secs <= 10 and g.mode != "train" else CREAM, 1, 12)


func _bar(r: Rect2, v: float, ghost_v: float, mirror: bool, skew: float, col: Color) -> void:
	if mirror:
		r.position.x = W - r.end.x
	slab(r.grow(4), INK, skew)
	slab(r, Color(0.25, 0.1, 0.08), skew)
	for part in [[ghost_v, Color(1, 1, 1, 0.8)], [v, col]]:
		var w: float = r.size.x * clampf(part[0], 0.0, 1.0)
		if w < 1.0:
			continue
		# bars drain toward the centre of the screen
		var q := Rect2(r.position.x if mirror else r.end.x - w, r.position.y, w, r.size.y)
		slab(q, part[1], skew)
		slab(Rect2(q.position, Vector2(q.size.x, q.size.y * 0.3)), Color(1, 1, 1, 0.22), skew * 0.3)


func _combos() -> void:
	for i in 2:
		var c: Dictionary = combo[i]
		if c.is_empty() or c["hits"] < 2:
			continue
		# shown on the attacker's side
		var x := W - 70 if i == 0 else (350.0 if g.mode == "train" and g.screen == "fight" else 70.0)
		var al := 2 if i == 0 else 0
		var a: float = clampf(c["left"] * 3.0, 0, 1)
		var size := int(76 + 46 * c["pop"])
		var col := GOLD.lerp(RED.lightened(0.15), clampf((c["hits"] - 3) / 8.0, 0, 1))
		text("%d ฮิต" % c["hits"], Vector2(x, 260), size, Color(col, a), al, 14)
		text("ดาเมจ %d" % c["dmg"], Vector2(x, 298), 26, Color(CREAM, a), al, 7)
	if callout_t > 0.0:
		var k := clampf((1.2 - callout_t) * 7.0, 0, 1)
		text(callout, Vector2(W / 2 + (210.0 if g.mode == "train" and g.screen == "fight" else 0.0), 215), int(lerpf(66, 44, k) if g.mode == "train" and g.screen == "fight" else lerpf(100, 58, k)), Color(callout_col, clampf(callout_t * 3, 0, 1)), 1, 14)


func _banner() -> void:
	if big == "" or big_t > big_life:
		return
	var k := clampf(big_t * 6.0, 0, 1)
	var a := clampf((big_life - big_t) * 5.0, 0, 1)
	slab(Rect2(-40, 300, W + 80, 130), Color(INK, 0.55 * a * k), 0)
	text(big, Vector2(W / 2, 402), int(lerpf(190, 104, k)), Color(GOLD, a), 1, 20)


## Which key does what, for player i. One player: between the sauce bars. Two: above each bar.
func _key_bar(i: int) -> void:
	if i >= g.pads.size():
		return
	var sim: Sim = g.sim
	var f := sim.p[i]
	var o := sim.p[1 - i]
	var n: Dictionary = Controls.NAMES[g.pads[i].last]
	var lit: Dictionary = g.lit[i]
	var two: bool = g.mode == "versus"
	var x := 416.0 if not two else (60.0 if i == 0 else 772.0)
	var y := 654.0 if not two else 596.0
	var back: String = n["right"] if f.x >= o.x else n["left"]
	var escape := sim.hurt(f) and f.burst
	var blue := Color(0.35, 0.75, 1.0)
	var pulse := 0.65 + 0.35 * sin(g.clock * 10.0)
	# key cap, label, width, lit, glow colour (alpha 0 = none)
	var none := Color(0, 0, 0, 0)
	var cells := [
		[n["move"], "เดิน", 62, lit.get("move", 0.0) > 0.0, none],
		[back + " ค้าง", "กัน", 62, f.state == Sim.BLOCK, none],
		[n["l"], "เบา", 52, lit.get("l", 0.0) > 0.0, none],
		[n["h"], "หนัก", 52, lit.get("h", 0.0) > 0.0, none],
		[n["s"], "พิเศษ", 52, lit.get("s", 0.0) > 0.0, none],
		[n["throw"], "ทุ่ม", 52, lit.get("throw", 0.0) > 0.0, none],
		[n["dash"], "แดชลอย" if f.air and f.airdash > 0 else "ซอสแดช", 56, lit.get("dash", 0.0) > 0.0, Color(GOLD, pulse) if f.meter >= 50.0 or (f.air and f.airdash > 0) else none],
		[n["sup"], "ระเบิดแป้ง!" if escape else "ซูเปอร์", 60, lit.get("sup", 0.0) > 0.0,
			Color(blue, pulse) if escape else (Color(GOLD, pulse) if f.meter >= 100.0 else none)],
	]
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
		text(c[1], Vector2(mid, y + 45), 13, blue if escape and c[0] == n["sup"] else (Color(glow, 1.0) if glow.a > 0.0 else CREAM), 1, 4)
		x += c[2]
	# which way to guard the attack that is coming
	if o.state == Sim.ATK and f.state in [Sim.FREE, Sim.BLOCK] and absf(o.x - f.x) < 3.6 and o.t < int(o.m["s"]) + int(o.m["a"]):
		var kind: String = o.m.get("guard", "mid")
		if kind != "mid":
			var tip := "ย่อกัน!  %s + %s" % [n["down"], back] if kind == "low" else "ยืนกัน!  %s" % back
			text(tip, Vector2(W / 2 if not two else (285.0 if i == 0 else 995.0), y - 14 if two else 614.0), 26, blue, 1, 8)


func _training() -> void:
	var routes: Array = Moves.CHARS[g.sim.p[0].ch]["combos"]
	var r: Array = routes[g.mission]
	var y := 150.0
	var gap := 30.0 if r.size() < 12 else 26.0
	# long routes scroll along with the player
	var rows := mini(r.size(), 14)
	var top := clampi(g.progress - 6, 0, r.size() - rows)
	slab(Rect2(50, y - 6, 270, 74 + rows * gap), Color(INK, 0.78))
	text("โจทย์ %d/%d %s" % [g.mission + 1, routes.size(), "✔" if g.cleared.get(g.mission, false) else ""], Vector2(66, y + 26), 24, GOLD, 0, 0)
	for i in range(top, top + rows):
		var on: bool = i < g.progress
		var yy := y + 58 + (i - top) * gap
		if i == g.progress:
			slab(Rect2(56, yy - 21, 258, 28), Color(RED, 0.55))
		text(("✔ " if on else "%d. " % (i + 1)) + Moves.STEP_TH[r[i]], Vector2(70, yy), 20, Color(0.5, 1, 0.5) if on else CREAM, 0, 0)
		if r[i] == "jL" and i > 0 and r[i - 1] in ["dH", "dS"]:
			text("กด ↑ ค้างไว้ก่อน", Vector2(190, yy), 15, GOLD, 0, 0, plain)
		elif r[i] == "dS" and i > 0 and r[i - 1] in ["S", "jS"]:
			text("รอใกล้ถึงพื้น", Vector2(190, yy), 15, GOLD, 0, 0, plain)
	text("Tab โจทย์ถัดไป   T ดูตัวอย่าง   G คู่ซ้อม: %s   R เริ่มใหม่   Esc เมนู" % g.DUMMY[g.dummy], Vector2(W / 2, 640), 18, CREAM, 1, 5, plain)
	if g.demo_bot != null:
		text("กำลังสาธิต", Vector2(W / 2, 604), 28, GOLD if fmod(g.clock, 0.8) < 0.5 else CREAM, 1, 8)
	var hist: Array = g.history
	for i in hist.size():
		text(hist[i], Vector2(W - 60, 330 + i * 26), 20, Color(CREAM, 1.0 - i * 0.09), 2, 5)


# ---------------------------------------------------------------- menus

func _dim(a := 0.62) -> void:
	draw_rect(Rect2(0, 0, W, 720), Color(0.08, 0.02, 0.02, a))


func _items(rows: Array, x: float, y: float, step := 58.0, width := 430.0) -> void:
	for i in rows.size():
		var r := Rect2(x, y + i * step, width, step - 10)
		var on: bool = i == g.cursor
		slab(r, RED if on else Color(INK, 0.75), 14)
		if on:
			slab(Rect2(r.position, Vector2(10, r.size.y)), GOLD, 14)
		text(rows[i], r.position + Vector2(34, r.size.y * 0.5 + 10), 28, CREAM, 0, 0)
		hot.append([r, i])


func _menu() -> void:
	draw_rect(Rect2(0, 0, 580, 720), Color(0.08, 0.02, 0.02, 0.6))
	text("NUGGET", Vector2(66, 170), 118, GOLD, 0, 22)
	text("FIGHTER", Vector2(66, 268), 118, RED.lightened(0.12), 0, 22)
	text("ศึกชิ้นสุดท้ายในกล่อง", Vector2(72, 316), 28, CREAM, 0, 8)
	_items(g.MENU, 66, 340, 54)
	text("↑↓ เลือก   Enter / J ตกลง   F11 เต็มจอ   M เพลง   H ปุ่มบนจอ", Vector2(66, 692), 17, CREAM, 0, 5, plain)


func _select() -> void:
	_dim(0.55)
	text("เลือกตัว", Vector2(W / 2, 96), 60, GOLD, 1, 14)
	var rows: Array = g.select_rows()
	for i in 2:
		var ch: String = g.CH[g.pick[i]]
		var c: Dictionary = Moves.CHARS[ch]
		var x := 320.0 if i == 0 else 960.0
		text(c["name"], Vector2(x, 520), 40, CREAM, 1, 10)
		text(c["tag"], Vector2(x, 552), 21, GOLD, 1, 6)
	_items(rows, 415, 180, 62, 440)
	text("↑↓ เลื่อน   ←→ เปลี่ยน   Enter ตกลง   Esc กลับ", Vector2(W / 2, 692), 18, CREAM, 1, 5, plain)


func _keys(x: float, y: float) -> void:
	var rows := [["", "ผู้เล่น 1", "ผู้เล่น 2", "จอย"], ["เดิน / ย่อ / กระโดด", "A D / S / W", "ลูกศร", "ปุ่มทิศ / ก้าน"], ["เบา", "J", "Num 1", "X"], ["หนัก", "K", "Num 2", "Y"], ["พิเศษ", "L", "Num 3", "B"],
		["ทุ่ม (เบา+หนัก)", "U", "Num 4", "LB"], ["ซอสแดช (เบา+พิเศษ)", "I", "Num 5", "RB"], ["ซูเปอร์ / ระเบิดแป้ง (หนัก+พิเศษ)", "O", "Num 6", "RT"]]
	for i in rows.size():
		var yy := y + i * 29
		if i % 2 == 1:
			draw_rect(Rect2(x - 10, yy - 21, 800, 29), Color(1, 1, 1, 0.06))
		for k in 4:
			text(rows[i][k], Vector2(x + [0, 380, 540, 670][k], yy), 19, GOLD if i == 0 or k == 0 else CREAM, 0, 0)


func _help() -> void:
	_dim(0.86)
	text("วิธีเล่น", Vector2(W / 2, 74), 50, GOLD, 1, 12)
	_keys(240, 118)
	var lines := [
		"ต่อคอมโบ: เบา → หนัก → พิเศษ → ซูเปอร์  ตีโดนแล้วกดท่าที่แรงกว่าต่อได้เลย (เบาต่อกันได้ 3 ครั้ง)",
		"งัดลอย: ↓+หนัก พอโดนแล้วกด ↑ ค้าง จะกระโดดตามไปตีต่อกลางอากาศ",
		"ท่าพิเศษ: กดเฉยๆ / →+พิเศษ / ↓+พิเศษ   กดพิเศษซ้ำเร็วๆ = ใช้ซอสครึ่งหลอดให้แรงขึ้น",
		"ซอสแดช: ตอนตีโดน กดเพื่อพุ่งเข้าไปต่อคอมโบใหม่ (ครึ่งหลอด)   ซูเปอร์ใช้เต็มหลอด",
		"การ์ด: กดถอยหลัง   ท่าต่ำต้องย่อกัน ท่ากระโดดต้องยืนกัน   กันมากๆ แป้งจะแตก",
		"โดนคอมโบอยู่: กดปุ่มซูเปอร์ = ระเบิดแป้งหนี ใช้ได้ยกละครั้ง",
		"กดทิศเดียวกัน 2 ครั้งเร็วๆ = วิ่ง / ถอยเร็ว      H = เปิด/ปิดปุ่มบนจอ",
		"วิงซ์: กดซอสแดชตอนลอย = แดชกลางอากาศฟรี 2 ครั้ง      น่องบิ๊ก: พิเศษ = จับทุ่ม กันไม่ได้ จับกลางคอมโบได้",
		"ไก่ป๊อบ: พิเศษ = รัวหมัด ใช้ได้ทั้งบนพื้นและกลางอากาศ   ↓+พิเศษ = ยกลอย ศัตรูใกล้ถึงพื้นก็ยกซ้ำวนได้ (แมตช์ละ 8 รอบต่อคอมโบ)",
	]
	for i in lines.size():
		text(lines[i], Vector2(110, 380 + i * 33), 20, CREAM, 0, 0)
	text("Esc / Enter กลับ", Vector2(W / 2, 694), 19, GOLD, 1, 0)


func _pause() -> void:
	_dim(0.75)
	text("พัก", Vector2(W / 2, 145), 64, GOLD, 1, 14)
	_items(g.pause_rows(), 425, 172)
	_keys(240, 430)


func _result() -> void:
	_dim(0.35)
	var w: int = 0 if g.wins[0] > g.wins[1] else 1
	text("%s ชนะ!" % Moves.CHARS[g.sim.p[w].ch]["name"], Vector2(W / 2, 220), 92, GOLD, 1, 20)
	text("%s   %d - %d" % [g.names[w], g.wins[0], g.wins[1]], Vector2(W / 2, 272), 32, CREAM, 1, 8)
	text("คอมโบยาวสุด   %d ฮิต  |  %d ฮิต" % [g.best[0], g.best[1]], Vector2(W / 2, 314), 24, CREAM, 1, 6)
	_items(g.RESULT, 425, 350)
