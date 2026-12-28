class_name Sim
extends RefCounted
## The whole fight as pure 60 Hz logic, no nodes, so tests can run it headless.
## The view reads fighter state and drains `events`.

enum {FREE, AIR, ATK, LAND, DASH, SDASH, HIT, AIRHIT, BLOCK, DIZZY, DOWN, GETUP, THROW, THROWN, BURST, ADASH}

const WALL := 7.0
const MAX_SEP := 8.4
const GRAV := 0.0105
const BUFFER := 10
const ROUND_TICKS := 5940
const SCOOPS := 8  # laps of a scoop loop before the victim gets heavy again
const KEYS := ["l", "h", "s", "throw", "dash", "sup"]


class Frame:
	var x := 0
	var y := 0
	var press: Array = []


class F:
	var id := 0
	var ch := "nugget"
	var moves: Dictionary
	var x := 0.0
	var y := 0.0
	var vx := 0.0
	var vy := 0.0
	var air := false
	var face := 1
	var hp := 1000
	var max_hp := 1000
	var airdash := 0  # free air dashes left this jump
	var flurried := false  # the one air flurry of this jump is spent
	var armored := false  # armour already used up by this move
	var grab: Dictionary = {}  # the throw currently holding this fighter's victim
	var meter := 50.0
	var crisp := 100.0
	var crisp_wait := 0
	var burst := true
	var state := 0
	var t := 0
	var dur := 0
	var move := ""
	var m: Dictionary = {}
	var atk_id := 0
	var hitn := 0
	var contact := 0  # 0 none, 1 blocked, 2 hit
	var chain := 0
	var ex := false
	var inv := 0
	var crouch := false
	# input
	var ix := 0
	var iy := 0
	var buf := {"l": 0, "h": 0, "s": 0, "throw": 0, "dash": 0, "sup": 0, "run": 0}
	var age := {"l": 99, "h": 99, "s": 99, "throw": 99, "dash": 99, "sup": 99}
	var tap_dir := 0
	var tap_age := 99
	var run_dir := 0
	# combo being received
	var combo := 0
	var combo_dmg := 0
	var log: Array = []
	var juggle := 0
	var scoops := 0
	var bounced := false
	var wall := false


class Shot:
	var owner := 0
	var x := 0.0
	var y := 1.05
	var v := 0.0
	var m: Dictionary
	var ex := false
	var atk_id := 0
	var life := 110
	var dead := false


var p: Array[F] = []
var shots: Array[Shot] = []
var events: Array[Dictionary] = []
var stop := 0
var freeze := 0
var time_left := ROUND_TICKS
var over := false
var winner := -1  # -1 draw
var over_t := 0
var training := false


func _init(a := "nugget", b := "fries") -> void:
	for i in 2:
		var f := F.new()
		f.id = i
		f.ch = [a, b][i]
		f.moves = Moves.CHARS[f.ch]["moves"]
		f.max_hp = Moves.CHARS[f.ch]["hp"]
		f.hp = f.max_hp
		f.x = -1.8 if i == 0 else 1.8
		f.face = 1 if i == 0 else -1
		p.append(f)


func opp(f: F) -> F:
	return p[1 - f.id]


func hurt(f: F) -> bool:
	return f.state == HIT or f.state == AIRHIT


func ev(kind: String, f: F, extra := {}) -> void:
	var e := {"k": kind, "id": f.id, "x": f.x, "y": f.y}
	e.merge(extra, true)
	events.append(e)


func tick(a: Frame, b: Frame) -> void:
	if over:
		over_t += 1
		a = Frame.new()
		b = Frame.new()
	_read(p[0], a)
	_read(p[1], b)
	if freeze > 0:
		freeze -= 1
		return
	if stop > 0:
		stop -= 1
		return
	var old := [p[0].x, p[1].x]
	for f in p:
		_step(f)
	_separate(old)
	_collide()
	_step_shots()
	if not over and not training:
		time_left -= 1
		if time_left <= 0:
			over = true
			var left := [float(p[0].hp) / p[0].max_hp, float(p[1].hp) / p[1].max_hp]
			winner = -1 if left[0] == left[1] else (0 if left[0] > left[1] else 1)
			ev("timeup", p[0])


# ---------------------------------------------------------------- input

func _read(f: F, i: Frame) -> void:
	if stop == 0 and freeze == 0:  # presses made during hitstop stay valid until time resumes
		for k in f.buf:
			f.buf[k] = maxi(0, f.buf[k] - 1)
	for k in f.age:
		f.age[k] += 1
	f.tap_age += 1
	if i.x != f.ix and i.x != 0:
		if f.tap_dir == i.x and f.tap_age <= 13:
			f.buf["run"] = 5
			f.run_dir = i.x
		f.tap_dir = i.x
		f.tap_age = 0
	f.ix = i.x
	f.iy = i.y
	if i.press.is_empty():
		return
	for k in i.press:
		f.buf[k] = BUFFER
		f.age[k] = 0
	var near := func(a: String, b: String) -> bool: return f.age[a] <= 3 and f.age[b] <= 3
	if near.call("h", "s") and ((hurt(f) and f.burst) or f.meter >= 100.0):
		_chord(f, "sup", "h", "s")
	elif near.call("l", "s") and f.air and f.airdash > 0:
		_chord(f, "dash", "l", "s")
	elif near.call("l", "s") and f.state == ATK and f.contact > 0 and f.meter >= 50.0:
		_chord(f, "dash", "l", "s")
	elif near.call("l", "h") and not (f.state == ATK and f.t > 4) and not f.air:
		_chord(f, "throw", "l", "h")


func _chord(f: F, to: String, a: String, b: String) -> void:
	f.buf[a] = 0
	f.buf[b] = 0
	f.buf[to] = BUFFER


# ---------------------------------------------------------------- fighter step

func _go(f: F, s: int, dur := 0) -> void:
	f.state = s
	f.t = 0
	f.dur = dur


func _ready_up(f: F) -> void:
	_go(f, AIR if f.air else FREE)
	f.contact = 0
	f.chain = 0
	f.ex = false
	f.move = ""


func _end_combo(f: F) -> void:
	if f.combo > 0:
		ev("combo_end", f, {"hits": f.combo, "dmg": f.combo_dmg})
	f.combo = 0
	f.combo_dmg = 0
	f.log = []
	f.juggle = 0
	f.scoops = 0
	f.bounced = false
	f.wall = false
	if training:
		f.hp = f.max_hp


func _step(f: F) -> void:
	var o := opp(f)
	f.t += 1
	f.inv = maxi(0, f.inv - 1)
	f.crisp_wait = maxi(0, f.crisp_wait - 1)
	if f.crisp_wait == 0 and f.state != DIZZY:
		f.crisp = minf(100.0, f.crisp + 0.15)
	if training:
		f.meter = 100.0
		f.burst = true
	# defensive burst
	if hurt(f) and f.buf["sup"] > 0 and f.burst and f.hp > 0:
		f.burst = false
		f.buf["sup"] = 0
		_end_combo(f)
		_go(f, BURST, 46)
		f.move = "burst"
		f.atk_id += 1
		f.contact = 0
		f.vx = 0.0
		f.vy = 0.0
		freeze = 10
		ev("burst", f)
		return
	match f.state:
		FREE:
			f.vx = 0.0
			f.face = 1 if o.x >= f.x else -1
			f.crouch = f.iy < 0
			if over or _act(f):
				return
			if f.buf["run"] > 0:
				f.buf["run"] = 0
				_go(f, DASH, 15 if f.run_dir == f.face else 18)
				f.vx = f.run_dir * (0.17 if f.run_dir == f.face else 0.13)
				ev("dash", f)
			elif f.iy > 0:
				_jump(f, f.ix * 0.075)
			elif f.ix != 0 and not f.crouch:
				var c: Dictionary = Moves.CHARS[f.ch]
				f.x += f.ix * (c["walk"] if f.ix == f.face else c["back"])
		DASH:
			f.x += f.vx
			if f.t > 3 and f.run_dir == f.face and _act(f):
				return
			if f.t >= f.dur:
				_ready_up(f)
		SDASH:
			var d := absf(o.x - f.x)
			f.face = 1 if o.x >= f.x else -1
			if d > 0.95:
				f.x += f.face * minf(0.26, d - 0.9)
			if (d < 1.4 or f.t >= 9) and _act(f):
				return
			if f.t >= f.dur:
				_ready_up(f)
		AIR:
			if _fall(f, GRAV):
				_go(f, LAND, 2)
				ev("land", f)
			elif f.buf["run"] > 0 and f.airdash > 0:
				f.buf["run"] = 0
				_air_dash(f, f.run_dir)
			else:
				_act(f)
		ADASH:
			# flies level; steers onto a launched opponent so the chain can go on
			if hurt(o) and f.run_dir == f.face:
				var gap := absf(o.x - f.x) - 0.85
				f.x += f.face * clampf(gap, 0.0, 0.2)
				f.y += clampf(o.y - f.y, -0.09, 0.09)
			else:
				f.x += f.run_dir * 0.19
			f.y = maxf(f.y, 0.05)
			if f.t >= 3 and _act(f):
				return
			if f.t >= f.dur:
				f.vy = 0.02
				f.vx = f.run_dir * 0.06
				_ready_up(f)
		ATK:
			_step_attack(f, o)
		LAND, BLOCK, GETUP:
			if f.state == BLOCK:
				_slide(f, o)
			if f.t >= f.dur:
				if f.state == GETUP:
					f.inv = 6
				_ready_up(f)
		HIT:
			_slide(f, o)
			if f.t >= f.dur:
				_end_combo(f)
				_ready_up(f)
		DIZZY:
			if f.t >= f.dur:
				f.crisp = 100.0
				_ready_up(f)
		AIRHIT:
			var g := 0.0085 * (1.0 + 0.07 * f.juggle)
			var landed := _fall(f, g)
			if f.wall and not f.bounced and absf(f.x) >= WALL - 0.01:
				f.bounced = true
				f.wall = false
				f.x = clampf(f.x, -WALL, WALL)
				f.vx = -signf(f.x) * 0.055
				f.vy = 0.17
				f.y = maxf(f.y, 0.05)
				f.air = true
				landed = false
				stop = 8
				ev("wall", f)
			if landed:
				ev("thud", f)
				_end_combo(f)
				_go(f, DOWN, 26)
		DOWN:
			if f.hp > 0 and f.t >= f.dur:
				_go(f, GETUP, 14)
		THROW:
			if f.t >= int(f.grab.get("hold", 26)) + 18:
				_ready_up(f)
		THROWN:
			f.x = clampf(o.x + o.face * 0.75, -WALL, WALL)
			f.y = clampf((f.t - 8) * 0.07, 0.0, 1.0)
			var hold: int = o.grab.get("hold", 26)
			var special: bool = o.grab.get("catch", false)
			if hold > 40:  # the super whirls the victim around overhead
				f.x = clampf(o.x + o.face * cos(f.t * 0.45) * 1.1, -WALL, WALL)
			if not special and f.t <= 9 and f.buf["throw"] > 0:
				f.y = 0.0
				for q in p:
					_go(q, BLOCK, 14)
					q.vx = -q.face * 0.1
				ev("tech", f)
			elif f.t >= hold:
				f.air = true
				f.combo += 1
				var dmg := roundi(float(o.grab["dmg"]) * (_scale(f.combo)) * (1.4 if o.ex else 1.0))
				_damage(o, f, dmg, "throw")
				f.vx = o.face * 0.11
				f.vy = 0.08
				f.juggle = 99
				_go(f, AIRHIT)
				stop = 10
				ev("hit", f, {"dmg": dmg, "lv": 3, "combo": f.combo, "hy": f.y + 0.8})
				if special:
					ev("slam", f)
		BURST:
			if f.air and _fall(f, GRAV) :
				f.air = false
			if f.t >= f.dur:
				_ready_up(f)


func _jump(f: F, vx: float) -> void:
	f.air = true
	f.vx = vx
	f.vy = 0.2
	f.y = 0.01
	f.crouch = false
	f.flurried = false
	f.airdash = Moves.CHARS[f.ch].get("airdash", 0)
	_ready_up(f)
	ev("jump", f)


func _air_dash(f: F, dir: int) -> void:
	f.airdash -= 1
	f.run_dir = dir
	f.atk_id += 1
	_ready_up(f)
	f.move = "adash"
	_go(f, ADASH, 11)
	if hurt(opp(f)):
		opp(f).log.append("adash")
	ev("adash", f)


## Moves an airborne fighter, returns true on touching the ground.
func _fall(f: F, g: float) -> bool:
	f.x += f.vx
	f.y += f.vy
	f.vy -= g
	if f.y <= 0.0 and f.vy < 0.0:
		f.y = 0.0
		f.vy = 0.0
		f.vx = 0.0
		f.air = false
		return true
	return false


## Knockback. At the wall the attacker is pushed away instead.
func _slide(f: F, o: F) -> void:
	var nx := f.x + f.vx
	if absf(nx) > WALL and not o.air and o.state != SDASH:
		o.x -= nx - signf(nx) * WALL
	f.x = clampf(nx, -WALL, WALL)
	f.vx *= 0.85


# ---------------------------------------------------------------- attacks

## Starts the oldest buffered action that is legal right now.
func _act(f: F) -> bool:
	if over:
		return false
	if f.buf["sup"] > 0 and not f.air and f.meter >= 100.0 and _can(f, "super"):
		f.meter -= 100.0
		_start(f, "super", "sup")
		freeze = 42
		ev("super", f)
		return true
	if f.buf["dash"] > 0 and f.state == ATK and f.contact > 0 and not f.air and f.meter >= 50.0:
		f.buf["dash"] = 0
		f.meter -= 50.0
		f.atk_id += 1
		_ready_up(f)
		f.move = "sdash"
		_go(f, SDASH, 18)
		if hurt(opp(f)):
			opp(f).log.append("sdash")
			opp(f).vx *= 0.25  # so the dash can catch someone sent flying
		freeze = 6
		ev("sdash", f)
		return true
	if f.buf["dash"] > 0 and f.air and f.airdash > 0 and (f.state == AIR or (f.state == ATK and f.contact == 2 and not f.m.has("rise"))):
		f.buf["dash"] = 0
		_air_dash(f, -f.face if f.ix == -f.face and f.state == AIR else f.face)
		return true
	if f.buf["throw"] > 0 and not f.air and _can(f, "throw"):
		_start(f, "throw", "throw")
		return true
	var order := ["l", "h", "s"]
	order.sort_custom(func(a: String, b: String) -> bool: return f.age[a] > f.age[b])
	for k: String in order:
		if f.buf[k] == 0:
			continue
		var n := k.to_upper()
		if f.air:
			n = "j" + n
		elif f.iy < 0:
			n = "d" + n
		elif k == "s" and f.ix == f.face:
			n = "fS"
		if _can(f, n):
			_start(f, n, k)
			return true
	return false


func _can(f: F, n: String) -> bool:
	if n == "jS" and f.flurried:
		return false
	if f.state != ATK:
		return true
	if n == "throw" or n == "super":
		if f.t <= 4 and f.contact == 0 and f.m["lv"] <= 2:
			return true  # first button of a two-button press came out early
	if f.contact == 0 or n == "throw":
		return false
	var lv: int = f.moves[n]["lv"]
	var cur: int = f.m["lv"]
	return lv > cur or (lv == 1 and cur == 1 and f.chain < 3)


func _start(f: F, n: String, key: String) -> void:
	f.buf[key] = 0
	if f.state != ATK:
		f.chain = 0
	f.m = f.moves[n]
	f.move = n
	if f.m["lv"] == 1:
		f.chain += 1
	f.atk_id += 1
	f.hitn = 0
	f.contact = 0
	f.ex = false
	f.armored = false
	f.crouch = n.begins_with("d") and n != "dS"
	f.inv = f.m.get("inv", 0)
	_go(f, ATK)
	if n == "jS":
		f.flurried = f.m.has("hits")
		f.vy = maxf(f.vy, 0.03)
	ev("swing", f, {"lv": f.m["lv"]})


func _step_attack(f: F, o: F) -> void:
	var m := f.m
	var s: int = m["s"]
	if m.has("mv") and f.t >= m["mv"][0] and f.t < m["mv"][1] and f.contact != 1:
		if absf(o.x - f.x) > 0.8 or f.move == "super":
			f.x += f.face * float(m["mv"][2])
	if m["lv"] == 3 and not f.ex and f.t < s and f.buf["s"] > 0 and f.meter >= 50.0:
		f.buf["s"] = 0
		f.ex = true
		f.meter -= 50.0
		ev("ex", f)
	if f.t == s:
		if m.has("shot"):
			var sh := Shot.new()
			sh.owner = f.id
			sh.x = f.x + f.face * 0.8
			sh.v = f.face * float(m["shot"]) * (1.3 if f.ex else 1.0)
			sh.m = m
			sh.ex = f.ex
			sh.atk_id = f.atk_id
			shots.append(sh)
			ev("shot", f)
		if m.has("rise"):
			f.air = true
			f.y = 0.01
			f.vy = m["rise"]
			f.vx = f.face * 0.02
	if f.air:
		if m.get("slam", false) and f.t >= s and f.contact == 0:
			f.vy = minf(f.vy, -0.1)
		if _fall(f, GRAV):
			_ready_up(f)
			_go(f, LAND, 16 if m.has("rise") else (8 if m.get("slam", false) else 4))
			ev("land", f)
			return
	if f.contact == 2 and m.get("launcher", false) and f.iy > 0 and not f.air:
		# chase the launched opponent into the air
		_jump(f, clampf((o.x - f.face * 0.7 - f.x) / 12.0, -0.12, 0.12))
		f.vy = 0.215
		return
	if _act(f):
		return
	var hits: int = m.get("hits", 1)
	var gap: int = m.get("gap", 0)
	if f.hitn < hits - 1 and f.t >= s + f.hitn * gap + int(m["a"]):
		f.hitn += 1
	if f.t >= s + (hits - 1) * gap + int(m["a"]) + int(m["r"]):
		_ready_up(f)


func _hittable(v: F) -> bool:
	return v.inv == 0 and v.juggle < 18 and v.hp > 0 and v.state not in [DOWN, GETUP, THROW, THROWN, BURST]


func _overlap(x0: float, x1: float, y0: float, y1: float, v: F) -> bool:
	var h := 1.1 if v.crouch and not v.air else 1.75
	return x1 > v.x - 0.4 and x0 < v.x + 0.4 and y1 > v.y and y0 < v.y + h


func _reaches(a: F, v: F) -> bool:
	if a.state == BURST:
		return a.contact == 0 and a.t >= 4 and a.t <= 10 and _hittable(v) and absf(a.x - v.x) < 2.4
	if a.state != ATK or a.m.has("shot") or not _hittable(v):
		return false
	var m := a.m
	var from: int = int(m["s"]) + a.hitn * int(m.get("gap", 0))
	if a.hitn >= int(m.get("hits", 1)) or a.t < from or a.t >= from + int(m["a"]):
		return false
	var b: Array = m["box"]
	var xa: float = a.x + a.face * float(b[0])
	var xb: float = a.x + a.face * float(b[1])
	if not _overlap(minf(xa, xb), maxf(xa, xb), a.y + float(b[2]), a.y + float(b[3]), v):
		return false
	if m.get("grab", false):
		if m.get("catch", false) and hurt(v):
			return true
		return not v.air and v.state not in [HIT, AIRHIT, BLOCK]
	return true


func _collide() -> void:
	var r := [_reaches(p[0], p[1]), _reaches(p[1], p[0])]
	var snap := []
	for f in p:
		snap.append({"m": f.m, "n": f.move, "ex": f.ex, "hitn": f.hitn, "burst": f.state == BURST})
	for i in 2:
		if not r[i]:
			continue
		var a := p[i]
		var v := p[1 - i]
		var c: Dictionary = snap[i]
		if c["burst"]:
			_burst_hit(a, v)
		elif c["m"].get("grab", false):
			if a.state == ATK:
				a.hitn = 1
				a.grab = c["m"]
				a.air = false
				a.y = 0.0
				if not hurt(v):
					_end_combo(v)
				v.log.append(c["n"])
				v.air = false
				v.wall = false
				_go(a, THROW)
				_go(v, THROWN)
				v.vx = 0.0
				v.crouch = false
				ev("grab", a)
		else:
			a.hitn = int(c["hitn"]) + 1
			_hit(a, v, c["m"], c["n"], c["ex"], c["hitn"], a.x)


func _guards(v: F, guard: String, from_x: float) -> bool:
	if v.air or (v.state != FREE and v.state != BLOCK):
		return false
	var away := 1 if v.x >= from_x else -1
	if v.state == FREE and v.ix != away:
		return false
	var low := v.iy < 0
	return not (guard == "low" and not low) and not (guard == "high" and low)


func _burst_hit(a: F, v: F) -> void:
	if _guards(v, "mid", a.x):
		a.contact = 1
		_go(v, BLOCK, 8)
		v.vx = signf(v.x - a.x) * 0.02
		ev("block", v, {"hy": 1.1, "lv": 3})
		return
	a.contact = 2
	_end_combo(v)
	v.air = true
	v.y = maxf(v.y, 0.05)
	v.vx = signf(v.x - a.x) * 0.15
	v.vy = 0.12
	v.juggle = 99
	_go(v, AIRHIT)
	ev("hit", v, {"dmg": 0, "lv": 3, "combo": 0, "hy": v.y + 0.9})


func _hit(a: F, v: F, m: Dictionary, n: String, ex: bool, hitn: int, from_x: float) -> void:
	var dir := 1 if v.x >= from_x else -1
	if n in ["fS", "S"] or absf(v.x - from_x) < 0.3:
		dir = a.face
	var lv: int = m["lv"]
	var power := 1.4 if ex else 1.0
	var last := hitn >= int(m.get("hits", 1)) - 1
	if _guards(v, m.get("guard", "mid"), from_x):
		if a.contact == 0:
			a.contact = 1
		v.crouch = v.iy < 0
		_go(v, BLOCK, m["bs"])
		v.vx = dir * maxf(0.05, minf(float(m["kb"]), 0.1))
		v.crisp -= float(m["dmg"]) * 0.25 * power
		v.crisp_wait = 90
		if lv >= 3 and not training:
			v.hp = maxi(1, v.hp - int(m["dmg"] * 0.1))
		a.meter = minf(100.0, a.meter + 2.0)
		v.meter = minf(100.0, v.meter + 2.0)
		stop = 5 if lv == 1 else 8
		ev("block", v, {"hy": v.y + (0.4 if m.get("guard", "") == "low" else 1.1), "lv": lv})
		if v.crisp <= 0.0:
			v.crisp = 0.0
			_go(v, DIZZY, 100)
			v.crouch = false
			stop = 18
			ev("guard_break", v)
		return
	a.contact = 2
	if v.state == ATK and v.m.get("armor", false) and not v.armored and v.t < int(v.m["s"]) + int(v.m["a"]) and lv < 4 and v.hp > int(m["dmg"]):
		v.armored = true
		v.hp -= roundi(float(m["dmg"]) * 0.5)
		stop = 10
		ev("armor", v, {"hy": v.y + 1.0})
		return
	if v.state == DIZZY:
		v.crisp = 100.0
	if not hurt(v):
		_end_combo(v)
	v.ex = false
	v.combo += 1
	var scale := _scale(v.combo, 0.2 if v.scoops > 0 else 0.3)
	var dmg := roundi(float(m["dmg"]) * scale * power)
	if hitn == 0:
		v.log.append(n)
	var was_air := v.air
	_damage(a, v, dmg, n)
	v.crouch = false
	v.face = -dir
	v.wall = false
	if m.get("hits", 1) > 1 and not last:
		# multi-hit supers hold the victim in place
		v.air = true
		v.y = maxf(v.y, 0.1)
		v.vy = 0.045
		v.vx = clampf((a.x + a.face * 1.2 - v.x) * 0.05, -0.08, 0.08) if m.has("mv") else 0.0
		if a.air and not m.has("rise"):  # an air flurry keeps both of them up, level with each other
			a.vy = 0.045
			v.vy = clampf(0.045 + (a.y - v.y) * 0.06, 0.0, 0.1)
		_go(v, AIRHIT)
	elif m.get("slam", false) and was_air:
		v.juggle += 1
		v.vy = -0.3
		v.vx = dir * 0.05
		_go(v, AIRHIT)
	elif m.has("launch") or was_air or v.hp <= 0:
		if was_air and m.get("scoop", false) and (training or v.scoops < SCOOPS):
			v.scoops += 1
			v.juggle = 0
			ev("scoop", v, {"n": v.scoops})
		var first := v.juggle == 0
		v.juggle += 1
		v.air = true
		v.y = maxf(v.y, 0.05)
		if m.has("launch"):
			v.vy = float(m["launch"]) if first or m.get("wall", false) or n == "super" else 0.13
			v.vx = dir * float(m["kb"])
			v.wall = m.get("wall", false)
		else:
			v.vy = float(m.get("pop", 0.085)) if not v.hp <= 0 else 0.14
			v.vx = dir * 0.03
		if a.air and not m.has("rise"):
			a.vy = -0.05 if m.has("pop") else maxf(a.vy, 0.06)
			a.vx = v.vx
		_go(v, AIRHIT)
	else:
		_go(v, HIT, maxi(8, int(m["hs"]) + (8 if ex else 0) - maxi(0, v.combo - 5) * 2))
		v.vx = dir * float(m["kb"])
		if m.get("pull", false):
			var gap := absf(v.x - a.x) - 1.0
			v.vx = -dir * maxf(0.0, gap) * 0.152
	stop = [0, 6, 10, 11, 5][lv] if last else 3
	if v.hp <= 0:
		stop = 22
	ev("hit", v, {"dmg": dmg, "lv": lv, "combo": v.combo, "hy": clampf(v.y + 1.0, 0.4, 3.5), "ex": ex, "n": n, "soft": lv == 3 and not last})


## Combo damage falls 10% per hit from the third on, down to 30% (20% once scooped, laps are for show).
func _scale(hit_no: int, least := 0.3) -> float:
	return 1.0 if hit_no <= 2 else maxf(least, 1.0 - 0.1 * (hit_no - 2))


func _damage(a: F, v: F, dmg: int, _n: String) -> void:
	v.hp = maxi(0, v.hp - dmg)
	if training:
		v.hp = maxi(1, v.hp)
	v.combo_dmg += dmg
	if a.move != "super":
		a.meter = minf(100.0, a.meter + dmg * 0.10)
	v.meter = minf(100.0, v.meter + dmg * 0.06)
	if v.hp <= 0 and not over:
		over = true
		winner = a.id
		ev("ko", v)
	elif v.hp <= 0 and over and winner == v.id:
		winner = -1  # double KO


func _step_shots() -> void:
	for s in shots:
		s.x += s.v
		s.life -= 1
		if s.life <= 0 or absf(s.x) > WALL + 1.5:
			s.dead = true
		if s.dead:
			continue
		for q in shots:
			if q != s and not q.dead and q.owner != s.owner and absf(q.x - s.x) < 0.5:
				q.dead = true
				s.dead = true
				ev("splat", p[s.owner], {"x": s.x, "hy": s.y})
		var a := p[s.owner]
		var v := opp(a)
		if not s.dead and _hittable(v) and _overlap(s.x - 0.3, s.x + 0.3, s.y - 0.25, s.y + 0.25, v):
			s.dead = true
			var keep := a.contact
			_hit(a, v, s.m, "S", s.ex, 0, s.x - signf(s.v))
			if a.atk_id != s.atk_id or a.state != ATK:
				a.contact = keep  # the thrower already moved on, no cancel from this hit
			ev("splat", a, {"x": s.x, "hy": s.y})
	shots = shots.filter(func(s: Shot) -> bool: return not s.dead)


func _separate(old: Array) -> void:
	var a := p[0]
	var b := p[1]
	var solid := true
	for f in p:
		if f.state in [DOWN, THROWN, THROW]:
			solid = false
	var d := b.x - a.x
	if solid and absf(d) < 0.75 and absf(a.y - b.y) < 1.2:
		var push := (0.75 - absf(d)) * 0.5
		var s := signf(d) if d != 0.0 else float(a.face)
		a.x -= s * push
		b.x += s * push
	for i in 2:
		var f := p[i]
		var o := p[1 - i]
		if absf(f.x - o.x) > MAX_SEP and absf(f.x - o.x) > absf(float(old[i]) - o.x):
			f.x = old[i]
	for i in 2:
		var f := p[i]
		var o := p[1 - i]
		if absf(f.x) > WALL:
			f.x = clampf(f.x, -WALL, WALL)
			if solid and absf(a.x - b.x) < 0.75 and absf(a.y - b.y) < 1.2:
				o.x = f.x - signf(f.x) * 0.75
