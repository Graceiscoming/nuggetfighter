extends SceneTree
## godot --headless --path game -s tests/test_adv.gd -- rules | play:<fighter>:<skill 0 or 1>[:<stage from 0>]

var bad := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		bad += 1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "rules":
			rules()
		elif a.begins_with("play:"):
			var b := a.split(":")  # play:<fighter>:<skill>
			for s in 2:
				play(b[1], int(b[2]), s + 1, int(b[3]) if b.size() > 3 else 0)
	print("FAILED %d" % bad if bad else "ALL PASSED")
	quit(1 if bad else 0)


func press(a: Adv, keys: Array, n := 1, mv := Vector2.ZERO) -> void:
	for t in n:
		var i := Adv.In.new()
		i.mv = mv
		if t == 0:
			i.press = keys
		a.tick(i)


## A quiet world with one monster in front of the player.
func lab(ch: String, kind := "dough", dist := 1.6) -> Adv:
	var a := Adv.new(ch, 3)
	a.p.pos = Vector2(26, -2)
	a.p.dir = Vector2(1, 0)
	var keep: Adv.Mob = null
	for m in a.mobs:
		if m.kind == kind and keep == null:
			keep = m
	a.mobs.assign([keep])
	keep.pos = a.p.pos + Vector2(dist, 0)
	keep.home = keep.pos
	keep.hp = 99999
	keep.max_hp = 99999
	return a


func rules() -> void:
	print("adventure rules")
	var a := Adv.new("nugget", 1)
	check(not a.walkable(Vector2(0, 30)) and a.walkable(Vector2.ZERO), "edges hold")
	check(not a.walkable(Vector2(46.5, 0)) and not a.walkable(Vector2(84, 0)), "bridges closed at first")
	a.quest = 3
	check(a.walkable(Vector2(46.5, 0)) and a.walkable(Vector2(84, 0)) and a.walkable(Vector2(64.5, -21)), "bridges open with quests")
	var spots := [[Vector2(0, 0), Vector2(30, 0), Vector2(65, -3), Vector2(65, -36), Vector2(103, 5)],
		[Vector2(0, 2.5), Vector2(-2, -25), Vector2(39, -28), Vector2(39, 4), Vector2(78, -24)], [Vector2(3, 3), Vector2(31, 1), Vector2(33, -38), Vector2(74, -40), Vector2(-14, -39)]]
	for st in AdvStages.ALL.size():
		var base := Adv.new("nugget", 1)
		base.progress = [4, 4, 4]
		base.quest = 4
		base.enter(st)
		base.quest = 3
		for s: Array in base.spawns:
			var q := Vector2(s[2], s[3])
			var clear := base.walkable(q) and base.zone_of(q) >= 0
			for o: Array in base.props:
				clear = clear and q.distance_to(Vector2(o[0], o[1])) > o[2] + 0.5
			if not clear:
				check(false, "spawn %s stands free" % [s])
		# walk every route between zones with nothing in the way
		var all := true
		base.mobs.clear()
		base.boss = null
		var bot := AdvBot.new()
		for from: Vector2 in spots[st]:
			for to: Vector2 in spots[st]:
				base.p.pos = from
				base.p.vel = Vector2.ZERO
				for n in 3000:
					if base.p.pos.distance_to(to) < 1.0:
						break
					press(base, [], 1, bot.around(base, base.way(base.p.pos, to)))
				if base.p.pos.distance_to(to) >= 1.0:
					all = false
					print("    stuck from ", from, " to ", to, " at ", base.p.pos)
		check(all, "stage %d: way() leads between all zones" % (st + 1))
	# each move, for everyone, hits something and ends
	for ch: String in Moves.CHARS:
		for n in ["L", "H", "dH", "S", "fS", "dS", "super"]:
			var b := lab(ch)
			b.lv = 10
			b.p.target = b.mobs[0]
			b._start(n, Adv.In.new())
			b.mobs[0].state = "down"
			b.mobs[0].dur = 9999
			press(b, [], 160)
			check(b.mobs[0].hp < 99999 and not b.busy(), "%s %s lands and ends (%d dmg)" % [ch, n, 99999 - b.mobs[0].hp])
	var c := lab("nugget")
	c.lv = 10
	c.mobs[0].state = "down"
	c.mobs[0].dur = 9999
	for k in ["l", "l", "l", "h", "h", "s"]:
		press(c, [k], 14)
	check(c.combo >= 6, "J J J K K L chains (%d hits)" % c.combo)
	c = lab("nugget")
	press(c, ["l"], 14)
	press(c, ["s"], 14)
	check(c.p.move != "S", "specials locked at level 1")
	c = lab("nugget")
	var full := c.p.hp
	press(c, ["dash"], 4)
	check(not c.hurt(20, Vector2(30, 0)) and c.p.hp == full and c.p.meter > 0, "dash dodges and feeds the sauce")
	var once := c.p.meter
	c.hurt(20, Vector2(30, 0))
	check(c.p.meter == once, "one reward per dash")
	c = lab("nugget")
	check(c.hurt(20, Vector2(30, 0)) and c.p.hp == full - 20, "a blow lands")
	check(not c.hurt(20, Vector2(30, 0)), "no second blow right after")
	press(c, ["heal"], 60)
	press(c, ["heal"], 2)
	check(c.p.hp == full and c.potions == 2, "potion heals")
	c = lab("nugget")
	c.hurt(99999, Vector2(30, 0))
	press(c, [], 400)
	check(c.p.hp == c.p.max_hp and c.p.pos.distance_to(Adv.CAMP) < 4 and c.deaths == 1, "defeat sends you home healed")
	c = lab("nugget", "giant", 2.4)
	c.mobs[0].poise = 40
	press(c, ["l"], 20)
	press(c, ["h"], 30)
	check(c.mobs[0].state == "broken", "big ones can be broken")
	# save and load
	c = Adv.new("wing", 2)
	c.gain(900)
	c.spend("vit")
	c.gear = {"cheese": {"k": "cheese", "lv": 3, "rare": 1, "v": 8.0}}
	c.quest = 2
	c._refit()
	var d := Adv.new("wing", 2)
	d.from_dict(c.to_dict())
	check(d.to_dict() == c.to_dict() and d.p.max_hp == c.p.max_hp and d.power() == c.power(), "save round trip (level %d)" % d.lv)
	# stages, portals and old saves
	c = Adv.new("nugget", 2)
	c.enter(1)
	check(c.stage == 0 and c.portals().is_empty(), "stage 2 is locked at first")
	c.from_dict({"v": 1, "lv": 9.0, "xp": 100.0, "points": 2.0, "quest": 4.0, "count": 0.0, "stats": {"str": 8.0}, "gear": {}})
	check(c.lv == 9 and c.quest == 4 and c.last_stage() == 1 and c.stage == 0, "a save from the first version still works")
	c.p.pos = c.portals()[0][0]
	press(c, [], 60)
	var trip := c.events.filter(func(x: Dictionary) -> bool: return x["k"] == "travel")
	check(trip.size() == 1 and trip[0]["to"] == 1, "standing in the portal travels once")
	c.enter(1)
	c.quest = 2
	c.count = 0
	d = Adv.new("nugget", 2)
	d.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(d.stage == 1 and d.quest == 2 and d.progress == [4, 2, 0], "stage and progress are saved")
	d.enter(0)
	check(d.quest == 4 and d.progress == [4, 2, 0], "going back keeps progress")
	# dying to a boss after killing its helpers must not leave a second boss behind
	for st in 3:
		c = Adv.new("nugget", 5)
		c.from_dict({"lv": 12, "progress": [[3], [4, 3], [4, 4, 3]][st], "stage": st})
		c.p.pos = c.arena + Vector2(-8, 0)
		press(c, [], 5)
		c.boss.hp = c.boss.max_hp * 0.6
		for n in 400:
			c.p.inv = 9
			press(c, [], 1)
			if c.mobs.any(func(m: Adv.Mob) -> bool: return m.spawn < 0):
				break
		var helpers := c.mobs.filter(func(m: Adv.Mob) -> bool: return m.spawn < 0)
		for m: Adv.Mob in helpers:
			m.hp = 0
			c._kill(m, Vector2(1, 0))
		c.p.inv = 0
		c.p.state = Sim.FREE
		c.hurt(99999, c.boss.pos, true)
		press(c, [], 1500)
		var bosses := c.mobs.filter(func(m: Adv.Mob) -> bool: return c.is_boss(m))
		check(helpers.size() == 3 and c.deaths == 1 and bosses.size() == 1 and bosses[0] == c.boss, "stage %d: still one boss after a defeat" % (st + 1))
		c._strike(bosses[0], c.moves["H"], Vector2(1, 0))
		check(c.boss.hp < c.boss.max_hp, "stage %d: the boss on the health bar is the one being hit" % (st + 1))
	# stage 3: fuses, thrusts, fire, second wind
	c = Adv.new("nugget", 6)
	c.from_dict({"lv": 22, "progress": [4, 4, 0], "stage": 2})
	check(c.stage == 2 and c.portals().size() == 1, "stage 3 opens after stage 2")
	c.mobs = c.mobs.slice(0, 2)
	c.p.pos = Vector2(29, 0)
	c.mobs[0].pos = Vector2(30.5, 0)
	c.mobs[1].pos = Vector2(31.5, 0.8)
	c._set_state(c.mobs[1], "rest", 900)
	c.mobs[1].awake = true
	c._set_state(c.mobs[0], "chase")
	var sound := c.mobs[1].hp
	press(c, [], 45)
	check(c.mobs[0].state == "wind" and c.hazards.size() == 1, "coal lights its fuse")
	press(c, [], 45)
	check(c.p.hp < c.p.max_hp and c.mobs[1].hp < sound, "the blast hurts player and monsters")
	c.hazards.clear()
	c.mobs = c.mobs.slice(0, 1)
	c.p.pos = Vector2(29, 0)
	c.p.vel = Vector2.ZERO
	c._ready_up()
	c.mobs[0].pos = Vector2(30.5, 0)
	c._set_state(c.mobs[0], "chase")
	press(c, [], 45)
	c._strike(c.mobs[0], c.moves["L"], Vector2(1, 0))
	press(c, [], 4)
	check(c.hazards.is_empty(), "a blow puts the fuse out")
	c.mobs.clear()
	c.p.hp = c.p.max_hp
	c.p.inv = 0
	c._flames(c.p.pos, 3.0, 100)
	press(c, [], 60)
	var burnt := c.p.max_hp - c.p.hp
	check(burnt > 0 and burnt < c.p.max_hp * 0.2, "standing in fire hurts a little")
	c.hazards.clear()
	c.p.inv = 0
	c.hurt(99999, c.p.pos + Vector2(1, 0))
	check(c.p.hp > 0 and not c.p.guts, "second wind saves once")
	press(c, [], 200)
	c.p.inv = 0
	c.hurt(99999, c.p.pos + Vector2(1, 0))
	check(c.p.hp <= 0, "but not twice")
	# frozen armour, shots, chill, slippery ice
	c = Adv.new("nugget", 3)
	c.from_dict({"lv": 9, "progress": [4, 0], "stage": 1})
	var ice := c.mobs[0]
	var hp := ice.hp
	c._strike(ice, c.moves["L"], Vector2(1, 0))
	check(ice.shell and hp - ice.hp < 40 and ice.state != "hurt", "light blows clink off the ice")
	c._strike(ice, c.moves["H"], Vector2(1, 0))
	check(not ice.shell and ice.state == "hurt", "a heavy blow cracks it")
	c = Adv.new("nugget", 3)
	c.mobs.clear()
	c.p.pos = Vector2(30, 0)  # away from the healing bowl
	c.stage = 1
	c.p.inv = 0
	var foe := Adv.Mob.new()
	foe.kind = "pea"
	foe.pos = c.p.pos + Vector2(4, 0)
	c._shoot(foe, Vector2(-1, 0), 0.15, 10)
	press(c, [], 40)
	check(c.p.hp < c.p.max_hp and c.p.chill > 0, "ice shots hurt and chill")
	c = Adv.new("nugget", 3)
	c.mobs.clear()
	foe.pos = c.p.pos + Vector2(4, 0)
	c._shoot(foe, Vector2(-1, 0), 0.15, 10)
	press(c, [], 8)
	press(c, ["l"], 14)
	check(c.shots.is_empty() and c.bolts.size() == 1 and c.p.hp == c.p.max_hp, "a punch bats the shot back")
	c = Adv.new("nugget", 3)
	c.mobs.clear()
	c._freeze(c.p.pos, 9)
	press(c, [], 40, Vector2(0, 1))
	var y := c.p.pos.y
	press(c, [], 20)
	check(c.p.pos.y - y > 0.7, "ice is slippery")
	var e := Adv.new("wing", 2)
	e.from_dict({})
	check(e.lv == 1 and e.quest == 0, "empty save starts fresh")


func play(ch: String, skill: int, s: int, st := 0) -> void:
	var a := Adv.new(ch, s)
	if st == 1:  # what a player typically brings from stage 1
		a.from_dict({"lv": 9, "points": 16, "progress": [4, 0], "stage": 1, "gear": {"salt": {"k": "salt", "lv": 6, "rare": 1, "v": 10.0}, "cheese": {"k": "cheese", "lv": 5, "rare": 1, "v": 9.5}}})
	if st == 2:
		a.from_dict({"lv": 16, "points": 30, "progress": [4, 4, 0], "stage": 2, "gear": {"salt": {"k": "salt", "lv": 14, "rare": 1, "v": 17.0}, "cheese": {"k": "cheese", "lv": 13, "rare": 1, "v": 16.0}, "pepper": {"k": "pepper", "lv": 12, "rare": 1, "v": 15.0}}})
	var bot := AdvBot.new(skill, s)
	var log := []
	var boss_deaths := 0
	var ouch := 0
	while a.quest < 4 and a.ticks < 60 * 60 * 25:
		a.tick(bot.frame(a))
		for e in a.events:
			if e["k"] == "quest":
				log.append("q%d %.1fm L%d" % [e["n"], a.ticks / 3600.0, a.lv])
			elif e["k"] == "ouch":
				ouch += 1
			elif e["k"] == "defeat" and a.fighting_boss:
				boss_deaths += 1
		a.events.clear()
		if not a.walkable(a.p.pos, 0.0):
			check(false, "%s left the ground at %s" % [ch, a.p.pos])
			return
	if a.quest < 4:  # what is it stuck on?
		print("    player ", a.p.pos, " y ", a.p.y, " state ", a.p.state, " move ", a.p.move, " hp ", a.p.hp, " fighting ", a.fighting_boss, " quest ", a.quest, " count ", a.count)
		for m in a.mobs:
			if m.pos.distance_to(a.p.pos) < 40.0:
				print("    ", m.kind, " ", m.pos, " y ", m.y, " ", m.state, " ", m.act, " t ", m.t, "/", m.dur, " hp ", m.hp, "/", m.max_hp, " juggle ", m.juggle, " shell ", m.shell)
	check(a.quest == 4, "%s skill %d seed %d: %s | hurt %d deaths %d (boss %d) kills %d best %d hp %d x%.2f gear %d" % [ch, skill, s, ", ".join(log), ouch, a.deaths, boss_deaths, a.kills, a.best, a.p.max_hp, a.power(), a.gear.size()])
