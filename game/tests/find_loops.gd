extends SceneTree
## Hunts for endless combos: a beam search that tries every button and direction every few ticks and
## keeps the branches with the longest (hits) or strongest (dmg) running combo. The victim never bursts.
## godot --headless --path game -s tests/find_loops.gd -- <fighter> <hits|dmg> <start x> [free]
## free = endless sauce, the worst case.

const BEAM := 26
const STEP := 4
var names := {}


func copy(o: Object, into: Object) -> Object:
	var key: String = "F" if o is Sim.F else ("Shot" if o is Sim.Shot else "Sim")
	if not names.has(key):
		names[key] = []
		for d in o.get_property_list():
			if d["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not d["name"] in ["p", "shots", "events", "moves", "m", "grab"]:
				names[key].append(d["name"])
	for n: String in names[key]:
		var v: Variant = o.get(n)
		into.set(n, v.duplicate() if v is Dictionary or v is Array else v)
	return into


func clone(s: Sim) -> Sim:
	var c := Sim.new(s.p[0].ch, s.p[1].ch)
	copy(s, c)
	for i in 2:
		copy(s.p[i], c.p[i])
		c.p[i].m = s.p[i].m
		c.p[i].grab = s.p[i].grab
	for q in s.shots:
		var n := Sim.Shot.new()
		copy(q, n)
		n.m = q.m
		c.shots.append(n)
	return c


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ch := args[0]
	var by_dmg := args[1] == "dmg"
	var free_meter := args.size() > 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var start := Sim.new(ch, "nugget")
	start.p[0].x = float(args[2])
	start.p[1].x = float(args[2]) + 1.2
	start.p[0].meter = 100.0
	start.p[1].burst = false
	start.p[1].hp = 1000000
	var beam: Array = [[0.0, start]]
	var best := [0, 0, []]
	var top_dmg := 0
	var t0 := Time.get_ticks_msec()
	var level := 0
	while not beam.is_empty() and Time.get_ticks_msec() - t0 < 50000:
		level += 1
		var seen := {}
		for item: Array in beam:
			for b in ["", "l", "h", "s", "dash", "sup"]:
				for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var s := clone(item[1])
					var a := s.p[0]
					var o := s.p[1]
					var had := o.combo
					var alive := true
					for k in STEP:
						var f := Sim.Frame.new()
						f.x = d.x * a.face
						f.y = d.y
						if k == 0 and b != "":
							f.press.append(b)
						if free_meter:
							a.meter = 100.0
						s.time_left = 3000
						s.tick(f, Sim.Frame.new())
						s.events.clear()
						if o.combo < had:
							alive = false
							break
						had = o.combo
					if not alive or (o.combo == 0 and level > 12):
						continue
					if o.combo > best[0]:
						best = [o.combo, o.combo_dmg, o.log.duplicate()]
					top_dmg = maxi(top_dmg, o.combo_dmg)
					var key := "%d %s %d %d %d %d %d %d %d" % [a.state, a.move, a.t / 3, o.state, o.combo, o.juggle, roundi((o.x - a.x) * 4), roundi(o.y * 3), int(a.meter / 25)]
					var score := (o.combo_dmg * 0.1 if by_dmg else float(o.combo)) + rng.randf() * 1.5 - o.juggle * 0.3 + a.meter * 0.01
					if not seen.has(key) or seen[key][0] < score:
						seen[key] = [score, s]
		beam = seen.values()
		beam.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		beam = beam.slice(0, BEAM)
	print("%s %s x=%s%s: %s after %.1f s of fight | longest %d hits (%d dmg) | strongest %d dmg | %s" % [ch, args[1], args[2], " FREE" if free_meter else "",
		"ENDED" if beam.is_empty() else "STILL GOING", level * STEP / 60.0, best[0], best[1], top_dmg, " ".join(best[2])])
	quit()
