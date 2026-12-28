extends SceneTree
## godot --headless --path game -s tests/test_sim.gd

var bad := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		bad += 1


func _init() -> void:
	# sections run side by side: -- routes | defence | fights:<fighter> | levels | mash:<fighter>
	var args := OS.get_cmdline_user_args()
	var all := args.is_empty()
	if all or "routes" in args:
		routes()
	if all or "defence" in args:
		defence()
	for ch: String in Moves.CHARS:
		if all or ("fights:" + ch) in args:
			fights(ch)
	if all or "levels" in args:
		levels()
	for ch: String in Moves.CHARS:
		if all or ("mash:" + ch) in args:
			masher(ch)
	print("FAILED %d" % bad if bad else "ALL PASSED")
	quit(1 if bad else 0)


func routes() -> void:
	print("combo routes")
	var want := {"nugget": [[4, 203], [7, 260], [9, 343]], "fries": [], "drumstick": [], "wing": [], "pop": []}
	for ch: String in Moves.CHARS:
		for other: String in Moves.CHARS:
			for start in [0.0, 6.0]:
				var i := 0
				for route: Array in Moves.CHARS[ch]["combos"]:
					var r := run_route(ch, other, route, start)
					var ok: bool = r[2]
					var w: Array = want[ch]
					if i < w.size():
						ok = ok and r[0] == w[i][0] and r[1] == w[i][1]
					check(ok, "%s vs %s @%d #%d hits=%d dmg=%d log=%s" % [ch, other, start, i + 1, r[0], r[1], "full" if r[2] else str(r[3])])
					i += 1


func run_route(ch: String, other: String, route: Array, x: float) -> Array:
	var sim := Sim.new(ch, other)
	sim.training = true
	sim.p[0].x = x - 1.5
	sim.p[1].x = x
	var bot := Bots.Combo.new(route)
	var best := 0
	var dmg := 0
	var log: Array = []
	for t in 900:
		sim.tick(bot.frame(sim, 0), Sim.Frame.new())
		for e in sim.events:
			if e["k"] == "combo_end" and e["hits"] > best:
				best = e["hits"]
				dmg = e["dmg"]
		if sim.p[1].log.size() > log.size():
			log = sim.p[1].log.duplicate()
		sim.events.clear()
	return [best, dmg, log == route, log]


func fr(x := 0, y := 0, press := []) -> Sim.Frame:
	var f := Sim.Frame.new()
	f.x = x
	f.y = y
	f.press = press
	return f


func duel(move: Sim.Frame, d: Sim.Frame, ticks := 40) -> Sim:
	var sim := Sim.new("nugget", "fries")
	sim.p[0].x = 0.0
	sim.p[1].x = 0.95
	for i in 3:
		sim.tick(fr(), d)
	sim.tick(move, d)
	for i in ticks:
		sim.tick(fr(0, move.y), d)
	return sim


func defence() -> void:
	print("defence")
	check(duel(fr(0, 0, ["l"]), fr(1)).p[1].hp == 1500, "stand block stops light")
	check(duel(fr(0, -1, ["l"]), fr(1)).p[1].hp < 1500, "stand block loses to low")
	check(duel(fr(0, -1, ["l"]), fr(1, -1)).p[1].hp == 1500, "crouch block stops low")
	check(duel(fr(0, 0, ["l", "h"]), fr(1), 80).p[1].hp == 1380, "throw beats block")
	var s := Sim.new("nugget", "fries")
	s.p[0].x = 0.0
	s.p[1].x = 0.95
	var broke := false
	for i in 700:
		s.tick(fr(1, 0, ["h"] if i % 40 == 0 else []), fr(1))
		for e in s.events:
			broke = broke or e["k"] == "guard_break"
		s.events.clear()
	check(broke, "blocking forever breaks the crust")
	# armour, command grab, air dash
	s = Sim.new("drumstick", "nugget")
	s.p[0].x = 0.0
	s.p[1].x = 1.0
	s.tick(fr(1, 0, ["s"]), fr())
	for i in 6:
		s.tick(fr(1), fr(0, 0, ["l"] if i == 0 else []))
	for i in 60:
		s.tick(fr(), fr())
	check(s.p[0].hp < s.p[0].max_hp and s.p[1].hp < 1500, "armoured charge eats a jab and still lands")
	s = Sim.new("drumstick", "nugget")
	s.p[0].x = 0.0
	s.p[1].x = 1.0
	for i in 90:
		s.tick(fr(0, 0, ["s"] if i == 3 else []), fr(1))
	check(s.p[1].hp == s.p[1].max_hp - int(s.p[0].moves["S"]["dmg"]), "command grab beats block")
	s = Sim.new("wing", "nugget")
	var dashes := 0
	for i in 60:
		s.tick(fr(0, 1 if i == 0 else 0, ["dash"] if i > 8 and i % 4 == 0 else []), fr())
		for e in s.events:
			dashes += int(e["k"] == "adash")
		s.events.clear()
	check(dashes == 2, "wing gets two air dashes per jump")
	scoops()
	# burst
	s = Sim.new("nugget", "fries")
	s.p[0].x = 0.0
	s.p[1].x = 1.0
	var bot := Bots.Combo.new(["L", "L", "H", "S"])
	var burst := false
	for i in 120:
		s.tick(bot.frame(s, 0), fr(0, 0, ["h", "s"] if s.p[1].combo == 2 else []))
		for e in s.events:
			burst = burst or e["k"] == "burst"
		s.events.clear()
	check(burst and not s.p[1].burst, "burst escapes once")


## The popcorn chicken's loop: endless in training, SCOOPS laps in a match, and no lap for an early press.
func scoops() -> void:
	for job in [[true, "dH", "jH"], [false, "dH", "jH"], [true, "dS", "jS"], [false, "dS", "jS"]]:
		var train: bool = job[0]
		var s := Sim.new("pop", "nugget")
		s.training = train
		s.p[0].x = -0.5
		s.p[1].x = 0.5
		var route := ["L", "L"]
		for k in 30:
			route.append_array([job[1], "jL", "jL", job[2]])
		var bot := Bots.Combo.new(route)
		var laps := 0
		var hits := 0
		var dmg := 0
		for t in 4000:
			s.tick(bot.frame(s, 0), fr())
			for e in s.events:
				if e["k"] == "scoop":
					laps = e["n"]
				if e["k"] == "combo_end" and hits == 0:
					hits = e["hits"]
					dmg = e["dmg"]
			s.events.clear()
		check(laps == (29 if train else Sim.SCOOPS), "%s loop %s: %d laps, %d hits, %d dmg" % [job[1], "training" if train else "match", laps, hits, dmg])


func fights(first: String) -> void:
	print("cpu fights, " + first)
	for b: String in Moves.CHARS:
		var won := 0
		var lost := 0
		var ticks := 0
		var worst := 0
		var worst_dmg := 0
		var n := 0
		for lv in [1, 2]:
			for k in 20:
				var swap := k % 2 == 1
				var sim := Sim.new(b if swap else first, first if swap else b)
				var c1 := Bots.Cpu.new(lv, 100 + k)
				var c2 := Bots.Cpu.new(lv, 900 + k)
				var t := 0
				while not sim.over and t < 9000:
					sim.tick(c1.frame(sim, 0), c2.frame(sim, 1))
					t += 1
					for f in sim.p:
						worst = maxi(worst, f.combo)
						worst_dmg = maxi(worst_dmg, f.combo_dmg)
						if absf(f.x) > Sim.WALL + 0.01 or is_nan(f.x) or f.y < -0.01 or f.y > 7.0:
							check(false, "out of bounds %s %f %f state %d" % [f.ch, f.x, f.y, f.state])
							return
					sim.events.clear()
				n += 1
				ticks += t
				if not sim.over:
					check(false, "fight never ended")
				if sim.winner >= 0:
					if (sim.winner == 1) == swap:
						won += 1
					else:
						lost += 1
		var fair: bool = b == first or (won >= 11 and lost >= 11)
		check(fair, "%s vs %s: %d-%d, average %.1f s, longest combo %d hits, biggest %d dmg" % [first, b, won, lost, ticks / 60.0 / n, worst, worst_dmg])


func levels() -> void:
	print("cpu levels")
	var by_level := [0, 0]
	for k in 40:
		var sim := Sim.new("nugget", "nugget")
		var c1 := Bots.Cpu.new(0, 5 + k)
		var c2 := Bots.Cpu.new(2, 55 + k)
		while not sim.over:
			sim.tick(c1.frame(sim, 0), c2.frame(sim, 1))
			sim.events.clear()
		if sim.winner >= 0:
			by_level[sim.winner] += 1
	check(by_level[1] > by_level[0] * 2, "hard beats easy %s" % [by_level])


## Random inputs against a dummy that never escapes, looking for endless combos.
func masher(ch: String) -> void:
	print("infinite search")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var top := 0
	var top_dmg := 0
	var top_log := []
	for run in 40:
		var sim := Sim.new(ch, "nugget")
		sim.p[0].x = 5.0 if run % 2 else 0.0
		sim.p[1].x = 6.5 if run % 2 else 1.2
		sim.p[0].meter = 100.0
		for t in 2000:
			var o := sim.p[1]
			var me := sim.p[0]
			var f := fr()
			if absf(o.x - me.x) > 1.1:
				f.x = me.face
			if rng.randf() < 0.35:
				f.y = [-1, 0, 1][rng.randi() % 3]
			if rng.randf() < 0.3:
				f.press.append(["l", "l", "h", "s", "dash"][rng.randi() % 5])
			o.hp = o.max_hp
			o.burst = false
			sim.time_left = 3000
			sim.tick(f, fr())
			sim.events.clear()
			if o.combo > top:
				top = o.combo
				top_dmg = o.combo_dmg
				top_log = o.log.duplicate()
	# the popcorn chicken may do 8 laps of five-hit flurries (about 90 hits), so its damage is what matters
	check(top <= (100 if ch == "pop" else 45) and top_dmg < 700, "%s best random combo %d hits %d dmg %s" % [ch, top, top_dmg, top_log])
