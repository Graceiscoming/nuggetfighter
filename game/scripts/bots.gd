class_name Bots
extends RefCounted


## Plays one combo route like a person would: confirm the hit, then press the next step.
class Combo:
	var steps: Array
	var i := 0
	var wait := 0
	var last_id := -1
	var press_cd := 0
	var done := false
	var reach := 1.05

	func _init(s: Array) -> void:
		steps = s

	func frame(sim: Sim, me: int) -> Sim.Frame:
		var fr := Sim.Frame.new()
		var f := sim.p[me]
		var o := sim.p[1 - me]
		if last_id < 0:
			last_id = f.atk_id
		if i < steps.size() and f.atk_id > last_id and f.move == steps[i]:
			i += 1
			wait = 0
			press_cd = 0
		last_id = f.atk_id
		wait += 1
		if i >= steps.size() or wait > 70:
			done = done or wait > 20
			return fr
		var step: String = steps[i]
		var d := absf(o.x - f.x)
		if i == 0:
			if d > reach:
				fr.x = f.face
				return fr
		else:
			if o.log.size() < i:
				if wait > 45:
					done = true
				return fr
			if step.begins_with("j") and not f.air:
				fr.y = 1
				return fr
			if (steps[i - 1] == "sdash" and d > 1.35) or (steps[i - 1] == "adash" and (d > 1.2 or absf(o.y - f.y) > 0.9)):
				return fr
			if o.air and step.begins_with("d") and f.moves[step].has("scoop"):
				# back on the ground, stay close and wait until they have nearly landed
				wait = mini(wait, 20)
				if f.air or f.state in [Sim.ATK, Sim.LAND] or _drop(o, int(f.moves[step]["s"]) + 1) > 0.9:
					fr.x = f.face if d > 0.9 and not f.air else 0
					return fr
		if step.begins_with("d"):
			fr.y = -1
		elif step.begins_with("f"):
			fr.x = f.face
		press_cd -= 1
		if press_cd <= 0:
			press_cd = 10
			var key: String = {"sdash": "dash", "adash": "dash", "super": "sup"}.get(step, step.right(1).to_lower())
			fr.press.append(key)
		return fr

	## How high someone falling will be in a few ticks.
	func _drop(o: Sim.F, ticks: int) -> float:
		var y := o.y
		var v := o.vy
		for k in ticks:
			y += v
			v -= 0.0085 * (1.0 + 0.07 * o.juggle)
		return y


class Cpu:
	var lvl := 1  # 0 easy, 1 normal, 2 hard
	var rng := RandomNumberGenerator.new()
	var combo: Combo = null
	var plan := ""
	var plan_t := 0
	var seen := -1
	var guard := false
	var burst_roll := -1

	func _init(level: int, seed_value := 0) -> void:
		lvl = level
		if seed_value != 0:
			rng.seed = seed_value
		else:
			rng.randomize()

	func frame(sim: Sim, me: int) -> Sim.Frame:
		var fr := Sim.Frame.new()
		var f := sim.p[me]
		var o := sim.p[1 - me]
		var d := absf(o.x - f.x)
		if sim.over:
			return fr
		if sim.hurt(f):
			combo = null
			plan = ""
			if f.combo >= 4 and f.burst and f.combo != burst_roll:
				burst_roll = f.combo
				if rng.randf() < [0.0, 0.05, 0.12][lvl]:
					fr.press.append("sup")
			return fr
		if o.atk_id != seen:
			seen = o.atk_id
			guard = rng.randf() < [0.22, 0.5, 0.78][lvl]
		var danger: bool = o.state == Sim.ATK and o.t >= [12, 7, 4][lvl] and d < 3.6
		for s in sim.shots:
			if s.owner != me and absf(s.x - f.x) < 2.2:
				danger = true
		if combo == null and guard and (danger or f.state == Sim.BLOCK):
			fr.x = -f.face
			var g: String = o.m.get("guard", "mid") if o.state == Sim.ATK else "mid"
			if g == "low" or (g == "mid" and rng.randf() < 0.02):
				fr.y = -1
			plan = ""
			return fr
		if combo != null:
			var out := combo.frame(sim, me)
			if combo.done or (combo.i >= 3 and f.contact == 1) or (combo.i == 0 and d > combo.reach + 1.4):
				combo = null
				plan = "retreat" if rng.randf() < 0.4 else ""
				plan_t = 18
			return out
		plan_t -= 1
		if plan == "" or plan_t <= 0:
			_choose(sim, f, o, d)
		match plan:
			"in":
				fr.x = f.face
				if d < 1.2:
					plan_t = 0
			"run":
				# double tap forward
				fr.x = f.face if plan_t % 4 < 2 else 0
			"retreat":
				fr.x = -f.face
			"jump":
				fr.x = f.face
				fr.y = 1 if not f.air else 0
				if f.air and f.vy < -0.02 and d < 1.8 and f.state == Sim.AIR:
					fr.press.append("h")
					plan = "wait"
			"throw":
				if d < 1.1:
					fr.press.append("throw")
					plan = "wait"
					plan_t = 12
				else:
					fr.x = f.face
			"S", "fS", "dS", "dL", "dH", "super":
				if plan == "fS":
					fr.x = f.face
				if plan.begins_with("d"):
					fr.y = -1
				fr.press.append("sup" if plan == "super" else plan.right(1).to_lower())
				plan = "wait"
				plan_t = [40, 26, 16][lvl]
		return fr

	func _choose(sim: Sim, f: Sim.F, o: Sim.F, d: float) -> void:
		var r := rng.randf()
		var c: Dictionary = Moves.CHARS[f.ch]
		plan_t = rng.randi_range(12, 30)
		if o.state in [Sim.DOWN, Sim.GETUP]:
			plan = "wait" if d < 1.6 else "in"
			plan_t = 10
			return
		if rng.randf() < [0.4, 0.15, 0.04][lvl]:
			plan = "wait"
			return
		if f.meter >= 100.0 and d < 2.0 and r < 0.15:
			plan = "super"
			return
		if d > 3.2:
			plan = "S" if r < 0.25 and c["poke"] != "" else ("run" if r < 0.55 else "in")
			if plan == "run":
				plan_t = 8
		elif d > 1.7 and f.ch == "fries" and r < 0.55:
			# long arms: poke, or hook them in and start a combo from there
			if lvl > 0 and f.meter >= 50.0 and r < 0.15:
				combo = Combo.new(["fS", "sdash", "dH", "jL", "jH", "jS"])
				combo.reach = 3.0
			else:
				plan = "S" if r < 0.4 else "fS"
		elif d > 1.5:
			if r < 0.5:
				plan = "in"
			elif r < 0.62:
				plan = "jump"
				plan_t = 50
			elif r < 0.8:
				plan = c["poke"] if c["poke"] != "" and d > 2.2 else c["mid"]
			else:
				plan = "retreat"
		elif o.air and r < 0.4 * lvl:
			plan = c["anti"] if c["anti"] != "" else "in"
		elif r < 0.18:
			plan = "throw"
		elif r < 0.30 and f.ch == "drumstick":
			plan = "S"  # command grab
		elif r < 0.27:
			plan = "dL"
		elif r < 0.36:
			plan = "retreat"
		else:
			var routes: Array = Moves.CHARS[f.ch]["combos"]
			var pick := 0
			if lvl > 0:
				pick = rng.randi_range(0, 1)
				if f.meter >= 100.0 and rng.randf() < 0.5:
					pick = 3
				elif f.meter >= 50.0 and rng.randf() < 0.4 * lvl:
					pick = 2
			var steps: Array = routes[pick].duplicate()
			if lvl == 0:
				steps = steps.slice(0, rng.randi_range(1, 3))
			elif lvl == 1:
				steps = steps.slice(0, rng.randi_range(3, steps.size()))
			combo = Combo.new(steps)
