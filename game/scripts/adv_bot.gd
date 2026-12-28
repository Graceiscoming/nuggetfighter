class_name AdvBot
extends RefCounted
## Plays adventure mode for tests and screenshots.
## skill 0 = new player: slow hands, often stands still, seldom dodges. 1 = decent player.

var skill := 1
var rng := RandomNumberGenerator.new()
var plan: Array = []
var wait := 0
var keep_weapon := false  # tests: play on with the weapon it was given


func _init(level := 1, seed_value := 1) -> void:
	skill = level
	rng.seed = seed_value


func frame(a: Adv) -> Adv.In:
	var i := Adv.In.new()
	var p := a.p
	while a.points > 0:
		a.spend(Adv.STATS[(a.lv + a.points) % 4])
	if not a.bag.is_empty():
		_dress(a)
	if p.hp <= 0:
		return i
	wait = maxi(0, wait - 1)
	if p.hp < p.max_hp * 0.4 and a.potions > 0 and not a.busy():
		i.press.append("heal")
	# get out of marked spots, jump over rings
	for z in a.hazards:
		if z.kind in ["slick", "line"]:
			if z.kind == "line" and skill and z.delay - z.t < 16:
				var o := p.pos - z.owner.pos
				if o.dot(z.owner.dir) > 0.0 and absf(o.cross(z.owner.dir)) < 1.2:
					i.mv = Vector2(-z.owner.dir.y, z.owner.dir.x)
					return i
			continue
		if z.owner != null and z.t < 30:
			continue  # time enough to put the fuse out
		if z.kind == "fire":
			if skill and p.pos.distance_to(z.pos) < z.r + 0.2:
				i.mv = (p.pos - z.pos).normalized() if p.pos.distance_to(z.pos) > 0.1 else Vector2(1, 0)
				return i
			continue
		var d := p.pos.distance_to(z.pos)
		if z.kind == "ring":
			if d - z.r > 0.0 and d - z.r < 1.4 and not p.air and rng.randf() < (0.3 if skill else 0.05):
				i.press.append("jump")
				return i
		elif z.t < z.delay and d < z.r + 0.5:
			i.mv = (p.pos - z.pos).normalized() if d > 0.1 else Vector2(1, 0)
			if z.delay - z.t < 14 and rng.randf() < (0.3 if skill else 0.03):
				i.press.append("dash")
			if skill:
				return i
			i.mv = Vector2.ZERO
	if skill:
		for v: Array in AdvStages.ALL[a.stage].get("vents", []):
			var c := p.pos - Vector2(v[0], v[1])
			if a.vent(v) > 0 and c.length() < v[2] + 0.3:
				i.mv = c.normalized() if c.length() > 0.1 else Vector2(1, 0)
				return i
	for z in a.shots:
		var d := p.pos - z.pos
		if d.length() < 2.0 and d.dot(z.vel) > 0.0 and rng.randf() < (0.25 if skill else 0.03):
			i.press.append("dash" if rng.randf() < 0.5 else "l")
			i.mv = Vector2(-z.vel.y, z.vel.x).normalized() if i.press[0] == "dash" else -z.vel.normalized() * 0.2
			return i
	var near: Adv.Mob = null
	var nd := 7.0 if not a.fighting_boss else 40.0
	for m in a.mobs:
		if m.hp <= 0 or m.y > 3.0:
			continue
		var d := m.pos.distance_to(p.pos) - m.r
		if m.state == "act" and m.act in ["", "roll"] and m.kind != "pea" and d < 1.6 and skill and rng.randf() < 0.15:
			i.press.append("dash")
			i.mv = Vector2(-(m.pos - p.pos).y, (m.pos - p.pos).x).normalized()
			return i
		if d < nd and a.zone_of(m.pos) == a.zone_of(p.pos):
			nd = d
			near = m
	if near == null:
		if a.quest >= a.quests.size():
			return i
		var to := a.way(p.pos, a.goal())
		if p.hp < p.max_hp * 0.35 and a.potions == 0:
			to = a.way(p.pos, Adv.CAMP)
		i.mv = around(a, to)
		return i
	if nd > 1.3 + float(a.moves["L"].get("reach", 0.0)):
		i.mv = around(a, near.pos)
		return i
	i.mv = (near.pos - p.pos).normalized() * 0.05
	if wait > 0:
		return i
	wait = 6 if skill else rng.randi_range(12, 45)
	if p.meter >= 100.0 and a.knows("super") and not p.air:
		i.press.append("sup")
	elif p.move == "dH" and p.contact and near.max_poise == 0.0 and not a.knows("dS"):
		i.press.append("jump")
	elif p.air:
		i.press.append(["l", "l", "h", "s"][rng.randi() % 4])
	elif p.move == "L" and p.chain >= 3 or p.move == "H":
		i.press.append("h" if p.move == "L" or rng.randf() < 0.6 else "s")
	elif p.move == "dH":
		i.press.append("s")
	elif near.shell:
		i.press.append("h")
	else:
		i.press.append("l")
	return i


func _dress(a: Adv) -> void:
	a.tidy()
	for n in range(a.bag.size() - 1, -1, -1):
		if keep_weapon or not a.beats(a.bag[n]):
			a.scrap(n)
		else:
			a.wear(n)


## Straight at the point, stepping sideways around anything solid.
func around(a: Adv, to: Vector2) -> Vector2:
	var d := (to - a.p.pos).normalized()
	for q: Array in a.props:
		var c := Vector2(q[0], q[1]) - a.p.pos
		if c.length() < q[2] + 1.2 and c.normalized().dot(d) > 0.3:
			var side := Vector2(-c.y, c.x).normalized()
			return (side if side.dot(d) >= 0 else -side)
	return d
