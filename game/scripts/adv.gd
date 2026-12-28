class_name Adv
extends RefCounted
## Adventure mode rules: free roaming, monsters, levels, loot, quests and the boss. No nodes, 60 ticks a second.
## Ground positions are Vector2(x, z) in metres, heights are separate. Speeds are metres per tick.

const GRAV := 0.0085
const KEYS := ["l", "h", "s", "jump", "dash", "sup", "heal"]
const MAX_LV := 30
const JUGGLE := 14

const ARENA_R := 17.0
const CAMP := Vector2(0, 0)
const KINDS := {
	"dough": {"name": "ก้อนแป้ง", "hp": 210.0, "dmg": 26.0, "spd": 0.045, "r": 0.55, "h": 1.1, "xp": 12.0, "aggro": 9.0},
	"chilli": {"name": "พริกซิ่ง", "hp": 190.0, "dmg": 34.0, "spd": 0.060, "r": 0.45, "h": 1.6, "xp": 16.0, "aggro": 12.0},
	"giant": {"name": "แป้งยักษ์", "hp": 2400.0, "dmg": 40.0, "spd": 0.040, "r": 1.3, "h": 2.6, "xp": 110.0, "aggro": 13.0, "poise": 650.0},
	"ice": {"name": "น้ำแข็งก้อน", "hp": 240.0, "dmg": 37.0, "spd": 0.050, "r": 0.6, "h": 1.2, "xp": 15.0, "aggro": 10.0},
	"pea": {"name": "ถั่วแช่แข็ง", "hp": 210.0, "dmg": 31.0, "spd": 0.055, "r": 0.5, "h": 1.1, "xp": 17.0, "aggro": 13.0},
	"milk": {"name": "นมบูดยักษ์", "hp": 3900.0, "dmg": 52.0, "spd": 0.040, "r": 1.3, "h": 3.4, "xp": 120.0, "aggro": 14.0, "poise": 750.0},
	"icecream": {"name": "ไอติมยักษ์", "hp": 12500.0, "dmg": 55.0, "spd": 0.036, "r": 1.7, "h": 4.6, "xp": 330.0, "aggro": 99.0, "poise": 1250.0, "boss": true},
	"coal": {"name": "ถ่านระเบิด", "hp": 270.0, "dmg": 56.0, "spd": 0.066, "r": 0.5, "h": 1.0, "xp": 17.0, "aggro": 11.0},
	"skewer": {"name": "ไม้เสียบจอมแทง", "hp": 310.0, "dmg": 60.0, "spd": 0.055, "r": 0.5, "h": 1.9, "xp": 20.0, "aggro": 12.0},
	"moo": {"name": "หมูกระทะคลั่ง", "hp": 5800.0, "dmg": 70.0, "spd": 0.042, "r": 1.4, "h": 2.6, "xp": 130.0, "aggro": 14.0, "poise": 850.0},
	"chef": {"name": "เชฟตะหลิว", "hp": 17000.0, "dmg": 74.0, "spd": 0.044, "r": 1.6, "h": 4.8, "xp": 350.0, "aggro": 99.0, "poise": 1350.0, "boss": true},
	"boss": {"name": "หม้อทอดคลั่ง", "hp": 6600.0, "dmg": 36.0, "spd": 0.034, "r": 1.8, "h": 3.6, "xp": 320.0, "aggro": 99.0, "poise": 1150.0, "boss": true},
}
## What each boss does, in turn, and who it calls: kinds, level, health and damage factors
const PATTERN := {
	"boss": ["leap", "rain", "ring", "leap", "spray"],
	"icecream": ["roll", "rain", "burst", "leap", "roll", "ring"],
	"chef": ["leap", "flip", "knives", "sweep", "flambe"],
}
const HELPERS := {
	"boss": [["dough", "dough", "chilli"], 5, 1.6, 1.3],
	"icecream": [["ice", "ice", "pea"], 12, 2.6, 2.1],
	"chef": [["coal", "coal", "skewer"], 19, 3.6, 2.7],
}
const VENT_CYCLE := 380
const VENT_WARN := 210  # the grate starts to glow
const VENT_ON := 280  # flames until the end of the cycle
const UNLOCK := {"dH": 2, "S": 3, "fS": 4, "super": 5, "dS": 6}
const UNLOCK_TH := {2: "ปลดล็อก  K K = งัดลอย", 3: "ปลดล็อก  L = ท่าพิเศษ", 4: "ปลดล็อก  วิ่ง + L = พุ่งพิเศษ", 5: "ปลดล็อก  O = ซูเปอร์!", 6: "ปลดล็อก  K K L = ท่าสวนฟ้า",
	8: "ปลดล็อก  แดชถี่ขึ้นเท่าตัว", 10: "ปลดล็อก  คอมโบเกิน 10 ฮิต ดาเมจ +15%", 12: "ปลดล็อก  ซูเปอร์แรงขึ้น 40%", 14: "ปลดล็อก  พกซอสได้ 5 ขวด",
	16: "ปลดล็อก  คอมโบเกิน 20 ฮิต ตีแล้วดูดเลือด", 18: "ปลดล็อก  หลบสวยแล้วดาเมจ +30% 3 วิ", 20: "ปลดล็อก  ซอส 1 ขวดฟื้นเลือด 70%", 22: "ปลดล็อก  ฮึดสู้! รอดตาย 1 ครั้งต่อการพัก"}
const STATS := ["str", "vit", "agi", "sau"]
const STAT_TH := {"str": ["แรง", "ดาเมจ +5%"], "vit": ["ถึก", "เลือด +7%"], "agi": ["ไว", "วิ่งเร็ว +2%  คริ +2%"], "sau": ["ซอส", "ซอสเพิ่มไว +10%"]}
const GEAR := {"salt": ["เกลือ", "ดาเมจ"], "cheese": ["ชีส", "เลือด"], "pepper": ["พริกไทย", "คริ"], "mayo": ["มายองเนส", "ซอส"]}
## What a weapon does to every move but the super. slow stretches the wind-up and (above 1) the recovery, stagger wears down big ones.
const WEAPONS := {
	"fork": {"name": "ส้อมยักษ์", "note": "ตีไกล แต่วงแคบ", "dmg": 1.05, "reach": 0.7, "wide": 0.65, "slow": 1.0, "stagger": 1.0},
	"spatula": {"name": "ตะหลิวเหล็ก", "note": "ตีกว้าง บอสเสียหลักไว แต่ช้า", "dmg": 1.08, "reach": 0.3, "wide": 1.35, "slow": 1.25, "stagger": 1.6},
	"knives": {"name": "มีดคู่", "note": "ตีไว คอมโบง่าย แต่เบา", "dmg": 0.95, "reach": 0.15, "wide": 1.0, "slow": 0.75, "stagger": 0.8},
}
const BAG := 12
const RARITY := ["ธรรมดา", "ดี", "หายาก", "ตำนาน"]


class In:
	var mv := Vector2.ZERO  # world direction, length 0-1
	var press: Array = []


class Mob:
	var id := 0
	var kind := ""
	var lv := 1
	var spawn := 0
	var home := Vector2.ZERO
	var pos := Vector2.ZERO
	var y := 0.0
	var vel := Vector2.ZERO
	var vy := 0.0
	var dir := Vector2(-1, 0)
	var hp := 1.0
	var max_hp := 1.0
	var dmg := 1.0
	var r := 0.5
	var h := 1.0
	var state := "idle"  # idle chase wind act rest hurt air down dead broken
	var t := 0
	var dur := 0
	var juggle := 0
	var struck := false  # this attack already landed
	var last_hit := -1
	var poise := 0.0
	var max_poise := 0.0
	var act := ""
	var goal := Vector2.ZERO
	var from := Vector2.ZERO
	var step := 0
	var awake := false
	var phase := 0
	var shell := false  # frozen armour, only heavy blows crack it
	var seen := 0  # ticks since it was last hit, for the health bar


class P:
	var ch := "nugget"
	var pos := Vector2.ZERO
	var y := 0.0
	var vel := Vector2.ZERO
	var vy := 0.0
	var dir := Vector2(1, 0)
	var air := false
	var hp := 300.0
	var max_hp := 300.0
	var meter := 0.0
	var state := 0
	var t := 0
	var dur := 0
	var move := ""  # attack in progress, empty when none
	var m: Dictionary = {}
	var hitn := 0
	var contact := false
	var chain := 0
	var inv := 0
	var dash_cd := 0
	var airdash := 0
	var running := false
	var chill := 0  # ticks of slowed running left
	var heat := 0  # ticks spent standing in fire
	var focus := 0  # ticks of extra damage left after a clean dodge
	var guts := true  # may still survive one deadly blow
	var dodged := false  # one reward per dash
	var target: Mob = null
	var buf := {}


class Hazard:
	var kind := "circle"  # circle, ring, bolt, slick, fire, line
	var pos := Vector2.ZERO
	var r := 1.0
	var t := 0
	var delay := 0
	var life := 0
	var dmg := 0.0
	var hit := false
	var vel := Vector2.ZERO
	var y := 1.0
	var slick := false  # leaves ice behind
	var fire := false  # leaves flames behind
	var owner: Mob = null  # called off when this monster is stopped while winding up
	var quiet := false  # no oil drop falling from above


class Loot:
	var kind := ""  # heart, sauce, gear
	var pos := Vector2.ZERO
	var t := 0
	var gear: Dictionary = {}
	var told := false  # already said that the bag is full


var stage := 0
var land: Dictionary
var arena: Vector2
var zones: Array
var zone_names: Array
var doors: Array
var props: Array
var spawns: Array
var quests: Array
var progress := [0, 0, 0]  # finished quests per stage
var counts := [0, 0, 0]
var warp := 0  # ticks spent standing in a portal
var p := P.new()
var moves: Dictionary
var mobs: Array[Mob] = []
var hazards: Array[Hazard] = []
var loot: Array[Loot] = []
var bolts: Array[Hazard] = []  # the player's sauce shots
var shots: Array[Hazard] = []  # flying at the player
var events: Array[Dictionary] = []
var respawns: Array = []  # [spawn index, ticks left]
var rng := RandomNumberGenerator.new()
var lv := 1
var xp := 0.0
var points := 0
var stats := {"str": 0, "vit": 0, "agi": 0, "sau": 0}
var gear := {}  # worn: "weapon" or a seasoning -> {k, lv, rare, v}
var bag: Array = []  # the same things, not worn
var news := false  # something in the bag has not been looked at
var potions := 3
var quest := 0
var count := 0
var kills := 0
var deaths := 0
var best := 0
var ticks := 0
var combo := 0
var combo_left := 0
var stop := 0
var boss: Mob = null
var fighting_boss := false
var zone := 0
var next_id := 0
var atk_id := 0


func _init(ch := "nugget", seed_value := 0, at_stage := 0) -> void:
	p.ch = ch
	if seed_value:
		rng.seed = seed_value
	else:
		rng.randomize()
	moves = moves_for(ch)
	for k: String in KEYS:
		p.buf[k] = 0
	enter(at_stage)


## Sets the player down at the camp of a stage with everything there back in place.
func enter(i: int) -> void:
	progress[stage] = quest
	counts[stage] = count
	stage = clampi(i, 0, last_stage())
	quest = progress[stage]
	count = counts[stage]
	var d: Dictionary = AdvStages.ALL[stage]
	land = d["land"]
	arena = d["arena"]
	zones = d["zones"]
	zone_names = d["zone_names"]
	doors = d["doors"]
	props = d["props"]
	spawns = d["spawns"]
	quests = d["quests"]
	mobs.clear()
	hazards.clear()
	loot.clear()
	bolts.clear()
	shots.clear()
	respawns.clear()
	boss = null
	fighting_boss = false
	zone = 0
	warp = 0
	for k in spawns.size():
		_spawn(k)
	p.max_hp = _max_hp()
	p.hp = p.max_hp
	potions = max_potions()
	p.pos = d["start"]
	p.dir = d["dir"]
	p.vel = Vector2.ZERO
	p.chill = 0
	p.guts = true


## Furthest stage that has been opened: each boss opens the next one.
func last_stage() -> int:
	var n := 0
	while n < AdvStages.ALL.size() - 1 and int(progress[n]) >= (AdvStages.ALL[n]["quests"] as Array).size():
		n += 1
	return n


## [finished, all] quests over every stage of a save.
static func quests_done(d: Dictionary) -> Array:
	var n := 0
	var all := 0
	for x: Variant in d.get("progress", [d.get("quest", 0)]):
		n += int(x)
	for s: Dictionary in AdvStages.ALL:
		all += (s["quests"] as Array).size()
	return [n, all]


func max_potions() -> int:
	return 5 if lv >= 14 else 3


## Ways to other stages: [place, stage]
func portals() -> Array:
	var out := []
	if stage > 0:
		out.append([Vector2(-6.5, 0), stage - 1])
	if quest >= quests.size() and stage + 1 < AdvStages.ALL.size():
		out.append([Vector2(6.5, 0) if stage > 0 else Vector2(-6.5, 0), stage + 1])
		if boss == null or boss.hp <= 0:
			out.append([arena, stage + 1])
	return out


## The fight moves, with grabs turned into swings that hit a crowd.
static func moves_for(ch: String) -> Dictionary:
	var out: Dictionary = (Moves.CHARS[ch]["moves"] as Dictionary).duplicate(true)
	out.erase("throw")
	if ch == "drumstick":
		out["S"].merge({"grab": false, "dmg": 130, "kb": 0.16, "launch": 0.16, "box": [-0.3, 2.0, 0.0, 2.2], "r": 20}, true)
		out["super"].merge({"grab": false, "dmg": 55, "hits": 8, "gap": 6, "box": [-2.6, 2.6, 0.0, 3.0], "launch": 0.18, "kb": 0.12, "a": 3}, true)
	for n: String in out:
		var m: Dictionary = out[n]
		m["wide"] = 2.4 if n == "super" else (1.6 if m["box"][0] < -0.35 else (1.1 if m["lv"] >= 2 else 0.8))
		m["box"][1] = float(m["box"][1]) + 0.3
	return out


## Rebuilds the moves for the weapon in hand. A swing under way keeps its old numbers.
func _arm() -> void:
	moves = moves_for(p.ch)
	if not gear.has("weapon"):
		return
	var w: Dictionary = WEAPONS[gear["weapon"]["k"]]
	for n: String in moves:
		if n == "super":
			continue
		var m: Dictionary = moves[n]
		m["dmg"] = float(m["dmg"]) * w["dmg"]
		m["stagger"] = w["stagger"]
		m["wide"] = float(m["wide"]) * w["wide"]
		var s := maxi(2, roundi(int(m["s"]) * float(w["slow"])))
		if m.has("mv"):  # the lunge still ends with the blow
			m["mv"][1] = maxi(int(m["mv"][0]), int(m["mv"][1]) + s - int(m["s"]))
		m["s"] = s
		m["r"] = roundi(int(m["r"]) * maxf(1.0, w["slow"]))  # quick weapons keep the full time to press the next key
		if not m.has("shot"):
			m["arm"] = m["box"][1]  # how far the fist goes; the weapon does the rest
			m["reach"] = w["reach"]
			m["box"][1] = float(m["box"][1]) + w["reach"]


# ---------------------------------------------------------------- things to wear

static func slot_of(q: Dictionary) -> String:
	return "weapon" if WEAPONS.has(q["k"]) else String(q["k"])


static func title_of(q: Dictionary) -> String:
	return WEAPONS[q["k"]]["name"] if WEAPONS.has(q["k"]) else GEAR[q["k"]][0]


static func boost_of(q: Dictionary) -> String:
	return "%s +%.1f%%" % ["ดาเมจ" if WEAPONS.has(q["k"]) else GEAR[q["k"]][1], q["v"]]


## Higher number than what is worn in its place.
func beats(q: Dictionary) -> bool:
	var s := slot_of(q)
	return not gear.has(s) or float(q["v"]) > float(gear[s]["v"])


## A seasoning no better than the one worn. Weapons play differently, so they are never useless.
func useless(q: Dictionary) -> bool:
	return not WEAPONS.has(q["k"]) and not beats(q)


func wear(i: int) -> bool:
	if i < 0 or i >= bag.size():
		return false
	var q: Dictionary = bag[i]
	var s := slot_of(q)
	if gear.has(s):
		bag[i] = gear[s]
	else:
		bag.remove_at(i)
	gear[s] = q
	_refit()
	_arm()
	return true


func take_off(s: String) -> bool:
	if not gear.has(s) or bag.size() >= BAG:
		return false
	bag.append(gear[s])
	gear.erase(s)
	_refit()
	_arm()
	return true


static func worth(q: Dictionary) -> float:
	return 5.0 + int(q["lv"]) * 3.0


func scrap(i: int) -> bool:
	if i < 0 or i >= bag.size():
		return false
	gain(worth(bag[i]))
	bag.remove_at(i)
	return true


## Wears the best seasonings and scraps the rest. Weapons are left for the player to choose.
func tidy() -> void:
	for i in bag.size():
		if not WEAPONS.has(bag[i]["k"]) and beats(bag[i]):
			wear(i)
			tidy()
			return
	for i in range(bag.size() - 1, -1, -1):
		if useless(bag[i]):
			scrap(i)


## Where something picked up ends: worn, bag, xp, or "" when there is no room for it.
func take(q: Dictionary) -> String:
	if not gear.has(slot_of(q)):
		gear[slot_of(q)] = q
		_refit()
		_arm()
		return "worn"
	if bag.size() >= BAG:
		if useless(q):
			gain(worth(q))
			return "xp"
		var old := bag.find_custom(useless)
		if old < 0:
			return ""
		scrap(old)
	bag.append(q)
	news = true
	return "bag"


func _has_weapon() -> bool:
	return gear.has("weapon") or bag.any(func(q: Dictionary) -> bool: return WEAPONS.has(q["k"])) or loot.any(func(l: Loot) -> bool: return l.kind == "gear" and WEAPONS.has(l.gear["k"]))


func _roll(at_lv: int, rare: int, weapon: bool) -> Dictionary:
	if weapon:
		return {"k": WEAPONS.keys()[rng.randi() % WEAPONS.size()], "lv": at_lv, "rare": rare, "v": snappedf(1.0 + at_lv * 0.4 + rare * 3.0 + rng.randf() * 1.5, 0.1)}
	return {"k": GEAR.keys()[rng.randi() % GEAR.size()], "lv": at_lv, "rare": rare, "v": snappedf(2.0 + at_lv * 0.8 + rare * 3.0 + rng.randf() * 1.5, 0.1)}


## An item from a save file, or empty when it is not one this version knows.
static func _item(d: Variant) -> Dictionary:
	if not d is Dictionary or not (GEAR.has(d.get("k")) or WEAPONS.has(d.get("k"))):
		return {}
	return {"k": d["k"], "lv": int(d.get("lv", 1)), "rare": clampi(int(d.get("rare", 0)), 0, RARITY.size() - 1), "v": float(d.get("v", 0.0))}


# ---------------------------------------------------------------- numbers

func need() -> float:
	return roundf(55.0 * pow(lv, 1.5))


func gear_of(k: String) -> float:
	return gear[k]["v"] * 0.01 if gear.has(k) else 0.0


func power() -> float:
	return (1.0 + 0.11 * (lv - 1)) * (1.0 + 0.05 * stats["str"] + gear_of("salt") + gear_of("weapon"))


func _max_hp() -> float:
	return roundf(Moves.CHARS[p.ch]["hp"] / 5.0 * (1.0 + 0.10 * (lv - 1)) * (1.0 + 0.07 * stats["vit"] + gear_of("cheese")))


func crit() -> float:
	return minf(0.6, 0.05 + 0.02 * stats["agi"] + gear_of("pepper"))


func speed() -> float:
	return (0.075 + 0.7 * float(Moves.CHARS[p.ch]["walk"])) * (1.0 + 0.02 * mini(stats["agi"], 15)) * (0.62 if p.chill > 0 else 1.0)


func knows(n: String) -> bool:
	return lv >= int(UNLOCK.get(n, 0))


func spend(stat: String) -> bool:
	if points <= 0:
		return false
	points -= 1
	stats[stat] += 1
	_refit()
	return true


func _refit() -> void:
	var old := p.max_hp
	p.max_hp = _max_hp()
	p.hp = clampf(p.hp + maxf(0.0, p.max_hp - old), 0.0, p.max_hp)


func gain(v: float) -> void:
	if lv >= MAX_LV:
		return
	xp += v
	while lv < MAX_LV and xp >= need():
		xp -= need()
		lv += 1
		points += 2
		_refit()
		if p.hp > 0:
			p.hp = p.max_hp
		ev("level", p.pos, 1.0, {"lv": lv, "unlock": UNLOCK_TH.get(lv, "")})


func to_dict() -> Dictionary:
	progress[stage] = quest
	counts[stage] = count
	return {"v": 2, "stage": stage, "progress": progress.duplicate(), "counts": counts.duplicate(), "lv": lv, "xp": xp, "points": points, "stats": stats.duplicate(), "gear": gear.duplicate(true), "bag": bag.duplicate(true),
		"kills": kills, "deaths": deaths, "best": best, "ticks": ticks}


func from_dict(d: Dictionary) -> void:
	lv = clampi(int(d.get("lv", 1)), 1, MAX_LV)
	xp = float(d.get("xp", 0.0))
	points = maxi(0, int(d.get("points", 0)))
	for s: String in STATS:
		stats[s] = maxi(0, int((d.get("stats", {}) as Dictionary).get(s, 0)))
	gear = {}
	for q: Variant in (d.get("gear", {}) as Dictionary).values():
		var it := _item(q)
		if not it.is_empty():
			gear[slot_of(it)] = it
	bag = []
	for q: Variant in d.get("bag", []):
		var it := _item(q)
		if not it.is_empty() and bag.size() < BAG:
			bag.append(it)
	_arm()
	# saves from before there were stages hold a single quest and count
	var done: Array = d.get("progress", [d.get("quest", 0)])
	var some: Array = d.get("counts", [d.get("count", 0)])
	for i in progress.size():
		progress[i] = clampi(int(done[i]) if i < done.size() else 0, 0, (AdvStages.ALL[i]["quests"] as Array).size())
		counts[i] = maxi(0, int(some[i]) if i < some.size() else 0)
	quest = progress[stage]
	count = counts[stage]
	kills = int(d.get("kills", 0))
	deaths = int(d.get("deaths", 0))
	best = int(d.get("best", 0))
	ticks = int(d.get("ticks", 0))
	enter(int(d.get("stage", 0)))


func ev(k: String, pos: Vector2, y := 1.0, extra := {}) -> void:
	var e := {"k": k, "pos": Vector3(pos.x, y, pos.y)}
	e.merge(extra, true)
	events.append(e)


# ---------------------------------------------------------------- ground

func on_ice(q: Vector2) -> bool:
	for a: Array in AdvStages.ALL[stage]["slicks"]:
		if q.distance_to(Vector2(a[0], a[1])) < a[2]:
			return true
	for z in hazards:
		if z.kind == "slick" and q.distance_to(z.pos) < z.r:
			return true
	return false


func is_boss(m: Mob) -> bool:
	return KINDS[m.kind].has("boss")


func open(n: String) -> bool:
	return quest >= int(land[n][4])


func walkable(q: Vector2, edge := 0.4) -> bool:
	if q.distance_to(arena) < ARENA_R - edge:
		return true
	if fighting_boss:
		return false
	for n: String in land:
		var a: Array = land[n]
		if q.x > a[0] + edge and q.x < a[2] - edge and q.y > a[1] + edge and q.y < a[3] - edge and open(n):
			return true
	return false


## Slides along edges and around props.
func step_to(q: Vector2, d: Vector2, r := 0.4) -> Vector2:
	var to := q + d
	for a: Array in props:
		var c := Vector2(a[0], a[1])
		var gap: float = a[2] + r
		if to.distance_to(c) < gap:
			to = c + (to - c).normalized() * gap
	if walkable(to):
		return to
	if walkable(Vector2(to.x, q.y)):
		return Vector2(to.x, q.y)
	if walkable(Vector2(q.x, to.y)):
		return Vector2(q.x, to.y)
	return q


func zone_of(q: Vector2) -> int:
	if q.distance_to(arena) <= ARENA_R:
		return 4
	for i in zones.size():
		var a: Array = land[zones[i]]
		if q.x >= a[0] and q.x <= a[2] and q.y >= a[1] and q.y <= a[3]:
			return i
	return -1


func _hop(z: int, to: int) -> int:
	if z >= 3:
		return 2
	if z == 2:
		return to if to > 2 else 1
	return z + 1 if to > z else z - 1


## Next point to walk to on the way to `to` (used by the guide arrow and the test bot).
func way(from: Vector2, to: Vector2) -> Vector2:
	var goal_zone := zone_of(to)
	for d: Array in doors:
		var a: Array = land[d[4]]
		if from.x >= a[0] and from.x <= a[2] and from.y >= a[1] and from.y <= a[3]:
			var z := zone_of(from)
			if z == goal_zone:
				return to
			return d[3] if _hop(d[0], goal_zone) == d[1] and goal_zone != d[0] else d[2]
	var here := zone_of(from)
	if here == goal_zone or here < 0 or goal_zone < 0:
		return to
	var next := _hop(here, goal_zone)
	for d: Array in doors:
		if (d[0] == here and d[1] == next) or (d[1] == here and d[0] == next):
			var near: Vector2 = d[2] if d[0] == here else d[3]
			var far: Vector2 = d[3] if d[0] == here else d[2]
			# lined up with the bridge and at its foot, or already past it
			var along := (far - near).normalized()
			var off := from - near
			return far if off.dot(along) > -1.0 and absf(off.cross(along)) < 1.0 else near
	return to


## Where the current quest wants the player to be.
func goal() -> Vector2:
	if quest >= quests.size():
		var near := CAMP
		for w: Array in portals():
			if w[1] > stage and (near == CAMP or p.pos.distance_to(w[0]) < p.pos.distance_to(near)):
				near = w[0]
		return near
	var best_d := INF
	var at := CAMP
	for m in mobs:
		if m.kind == quests[quest]["kind"] and m.hp > 0 and walkable(m.home):
			var z := zone_of(m.home)
			var d := m.pos.distance_to(p.pos) + (0.0 if z == quests[quest]["zone"] else 200.0)
			if d < best_d:
				best_d = d
				at = m.pos
	if best_d == INF:  # all of them are respawning
		var a: Array = land[zones[mini(int(quests[quest]["zone"]), 3)]]
		return Vector2((a[0] + a[2]) * 0.5, (a[1] + a[3]) * 0.5)
	return at


# ---------------------------------------------------------------- tick

func tick(i: In) -> void:
	for k: String in KEYS:
		p.buf[k] = 10 if k in i.press else maxi(0, p.buf[k] - (1 if stop == 0 else 0))
	ticks += 1
	if stop > 0:
		stop -= 1
		return
	combo_left -= 1
	if combo_left <= 0:
		combo = 0
	_player(i)
	for m in mobs:
		_mob(m)
	mobs = mobs.filter(func(m: Mob) -> bool: return not (m.state == "dead" and m.t > 40))
	_crowding()
	_hazards()
	_heat()
	_bolts()
	_shots()
	_loot()
	for q: Array in respawns:
		q[1] -= 1
		var s: Array = spawns[q[0]]
		if q[1] <= 0 and p.pos.distance_to(Vector2(s[2], s[3])) > (45.0 if KINDS[s[0]].has("boss") else 12.0):
			_spawn(q[0])
			q[1] = -999
	respawns = respawns.filter(func(q: Array) -> bool: return q[1] != -999)
	var z := zone_of(p.pos)
	if z >= 0 and z != zone:
		zone = z
		ev("zone", p.pos, 1.0, {"zone": z})
	if zone == 0 and (potions < max_potions() or p.hp < p.max_hp or not p.guts) and p.hp > 0 and p.pos.distance_to(CAMP) < 3.0:
		potions = max_potions()
		p.guts = true
		p.hp = p.max_hp
		ev("rest", p.pos)
	var inside := false
	for w: Array in portals():
		if p.hp > 0 and p.pos.distance_to(w[0]) < 1.4:
			inside = true
			warp += 1
			if warp == 50:  # never reached by whoever stood there when it opened (see _kill)
				ev("travel", p.pos, 1.0, {"to": w[1]})
	if not inside:
		warp = 0


func _spawn(i: int) -> void:
	var s: Array = spawns[i]
	var k: Dictionary = KINDS[s[0]]
	var m := Mob.new()
	next_id += 1
	m.id = next_id
	m.kind = s[0]
	m.lv = s[1]
	m.spawn = i
	m.home = Vector2(s[2], s[3])
	m.pos = m.home
	m.max_hp = roundf(k["hp"] * (1.0 + 0.24 * (m.lv - 1)))
	m.hp = m.max_hp
	m.dmg = k["dmg"] * (1.0 + 0.13 * (m.lv - 1))
	m.r = k["r"]
	m.h = k["h"]
	m.max_poise = k.get("poise", 0.0) * (1.0 + 0.11 * (m.lv - 1))
	m.poise = m.max_poise
	m.shell = m.kind == "ice"
	m.seen = 9999
	m.dir = Vector2.from_angle(rng.randf() * TAU)
	mobs.append(m)
	if is_boss(m):
		boss = m


# ---------------------------------------------------------------- player

func _go(s: int, dur := 0) -> void:
	p.state = s
	p.t = 0
	p.dur = dur


func _ready_up() -> void:
	p.move = ""
	p.chain = 0
	_go(Sim.AIR if p.air else Sim.FREE)


func busy() -> bool:
	return p.move != ""


func _player(i: In) -> void:
	p.t += 1
	p.inv = maxi(0, p.inv - 1)
	p.dash_cd = maxi(0, p.dash_cd - 1)
	p.chill = maxi(0, p.chill - 1)
	p.focus = maxi(0, p.focus - 1)
	p.running = false
	if p.hp <= 0:
		_fall()
		if p.t > 170 and not p.air:
			_revive()
		return
	if p.buf["heal"] > 0 and potions > 0 and p.hp < p.max_hp and p.state not in [Sim.HIT, Sim.AIRHIT, Sim.DOWN]:
		p.buf["heal"] = 0
		potions -= 1
		p.hp = minf(p.max_hp, p.hp + p.max_hp * (0.7 if lv >= 20 else 0.45))
		ev("heal", p.pos, 1.2)
	_act(i)
	if busy():
		_attack(i)
	else:
		match p.state:
			Sim.FREE:
				if i.mv.length() > 0.1:
					p.dir = Vector2.from_angle(rotate_toward(p.dir.angle(), i.mv.angle(), 0.24))
					var want := i.mv.limit_length() * speed()
					p.vel = p.vel.lerp(want, 0.045) if on_ice(p.pos) else want
					p.running = true
				else:
					p.vel *= 0.975 if on_ice(p.pos) else 0.6
			Sim.AIR:
				p.vel = p.vel.lerp(i.mv.limit_length() * speed(), 0.09)
				if i.mv.length() > 0.1:
					p.dir = Vector2.from_angle(rotate_toward(p.dir.angle(), i.mv.angle(), 0.12))
			Sim.DASH, Sim.ADASH:
				p.vel = p.dir * (0.27 if p.t < 11 else 0.13)
				if p.state == Sim.ADASH:
					p.vy = 0.0
				if p.t >= p.dur:
					p.vel *= 0.4
					_ready_up()
			Sim.LAND:
				p.vel *= 0.7
				if p.t >= 4:
					_ready_up()
			Sim.HIT:
				p.vel *= 0.86
				if p.t >= p.dur:
					_ready_up()
			Sim.DOWN:
				p.vel *= 0.8
				if p.t >= 20:
					_go(Sim.GETUP)
			Sim.GETUP:
				if p.t >= 12:
					_ready_up()
	_fall()


func _fall() -> void:
	p.pos = step_to(p.pos, p.vel)
	if not p.air:
		return
	p.y += p.vy
	p.vy -= GRAV
	if p.y <= 0.0 and p.vy <= 0.0:
		p.y = 0.0
		p.vy = 0.0
		p.air = false
		ev("land", p.pos, 0.1)
		if p.state == Sim.AIRHIT or p.hp <= 0:
			p.move = ""
			_go(Sim.DOWN)
			ev("thud", p.pos, 0.1)
		elif p.m.get("slam", false) and busy():
			_burst_hit()
			_ready_up()
		else:
			p.move = ""
			p.chain = 0
			_go(Sim.LAND)


## A slam landing shakes whatever stands close.
func _burst_hit() -> void:
	atk_id += 1
	ev("slam", p.pos, 0.2)
	for m in mobs:
		if m.hp > 0 and m.y < 1.0 and m.pos.distance_to(p.pos) < 2.4 + m.r:
			_strike(m, {"dmg": 45, "lv": 3, "hs": 26, "kb": 0.05, "launch": 0.13}, (m.pos - p.pos).normalized())


func _can(n: String) -> bool:
	if not moves.has(n) or not knows(n):
		return false
	if p.state in [Sim.FREE, Sim.AIR, Sim.LAND] and not busy():
		return true
	if not busy():
		return p.state in [Sim.DASH, Sim.ADASH] and p.t > 8
	var a := int(p.m["lv"])
	var b := int(moves[n]["lv"])
	var past: bool = p.t >= int(p.m["s"]) + 2  # swings flow into the next one even on thin air, just later
	var late: bool = p.t >= int(p.m["s"]) + int(p.m["a"]) + 4
	if not (p.contact and past) and not (late and a <= 2):
		return false
	if b > a:
		return true
	if a == 1 and b == 1:
		return p.chain < 3 or p.air
	return p.move == "H" and n == "dH"


func _act(i: In) -> void:
	var free: bool = p.state in [Sim.FREE, Sim.LAND, Sim.AIR] and not busy()
	if p.state in [Sim.HIT, Sim.AIRHIT, Sim.DOWN, Sim.GETUP]:
		return
	if p.buf["sup"] > 0 and p.meter >= 100.0 and not p.air and _can("super"):
		p.buf["sup"] = 0
		p.meter = 0.0
		p.inv = 90
		ev("super", p.pos, 1.2)
		stop = 26
		_start("super", i)
		return
	if p.buf["dash"] > 0 and (free or (busy() and p.move != "super" and (p.contact or p.t > int(p.m["s"]) + int(p.m["a"])))) and p.dash_cd == 0:
		if not p.air or p.airdash > 0:
			p.buf["dash"] = 0
			if i.mv.length() > 0.1:
				p.dir = i.mv.normalized()
			if p.air:
				p.airdash -= 1
			p.move = ""
			p.chill = 0  # shakes the frost off
			p.dash_cd = (17 if lv >= 8 else 34) if not p.air else 14
			p.inv = maxi(p.inv, 15)
			p.dodged = false
			_go(Sim.ADASH if p.air else Sim.DASH, 17)
			ev("dash", p.pos, p.y + 0.9)
			return
	if p.buf["jump"] > 0 and not p.air and (free or (p.m.get("launcher", false) and busy() and p.contact) or (p.state == Sim.DASH and p.t > 6)):
		p.buf["jump"] = 0
		var chase: bool = busy() and p.m.get("launcher", false)
		p.move = ""
		p.air = true
		p.vy = 0.215 if chase else 0.19
		p.y = 0.01
		p.airdash = 2 if p.ch == "wing" else 1
		if chase and p.target != null:
			p.vel = (p.target.pos - p.pos).limit_length(1.5) * 0.03
		_go(Sim.AIR)
		ev("jump", p.pos, 0.1)
		return
	if p.buf["s"] > 0:
		var n := "jS" if p.air else ("dS" if knows("dS") and (p.move == "dH" or _can_scoop()) else ("fS" if i.mv.length() > 0.1 and knows("fS") else "S"))
		if _can(n):
			p.buf["s"] = 0
			_start(n, i)
			return
	if p.buf["h"] > 0:
		var n := "jH" if p.air else ("dH" if knows("dH") and (p.move == "H" or _can_scoop()) else "H")
		if _can(n):
			p.buf["h"] = 0
			_start(n, i)
			return
	if p.buf["l"] > 0 and _can("jL" if p.air else "L"):
		p.buf["l"] = 0
		_start("jL" if p.air else "L", i)


## The popcorn chicken's heavy scoops up anything falling close by, straight away.
func _can_scoop() -> bool:
	if not moves["dH"].get("scoop", false):
		return false
	for v in mobs:
		if v.hp > 0 and v.state == "air" and v.y < 1.6 and v.pos.distance_to(p.pos) < 2.0 + v.r:
			return true
	return false


func _aim(i: In) -> Mob:
	var want := i.mv.normalized() if i.mv.length() > 0.1 else p.dir
	var found: Mob = null
	var score := 5.2
	for m in mobs:
		if m.hp <= 0:
			continue
		var to := m.pos - p.pos
		var d := to.length() - m.r
		var s := d + (1.0 - to.normalized().dot(want)) * 1.4
		if s < score:
			score = s
			found = m
	return found


func _start(n: String, i: In) -> void:
	p.target = _aim(i)
	if p.target != null and p.target.pos.distance_to(p.pos) > 0.05:
		p.dir = (p.target.pos - p.pos).normalized()
	elif i.mv.length() > 0.1:
		p.dir = i.mv.normalized()
	p.chain = p.chain + 1 if n == "L" else 0
	p.move = n
	p.m = moves[n]
	p.hitn = 0
	p.contact = false
	atk_id += 1
	_go(Sim.ATK)
	# the drumstick's super borrows the spinning throw pose
	if n == "super" and p.ch == "drumstick":
		p.state = Sim.THROW
	ev("swing", p.pos, 1.0, {"lv": int(p.m["lv"])})


func _attack(_i: In) -> void:
	var m := p.m
	var s := int(m["s"])
	var hits := int(m.get("hits", 1))
	var gap := int(m.get("gap", 0))
	var reach := float(m.get("reach", 0.0))
	var last := s + (hits - 1) * gap + int(m["a"])
	var room := 9.0
	if p.target != null and p.target.hp > 0:
		var to := p.target.pos - p.pos
		room = to.length() - p.target.r - 0.55
		if p.move == "super" and to.length() > 0.1:
			p.dir = Vector2.from_angle(rotate_toward(p.dir.angle(), to.angle(), 0.05))
	if not p.air:
		p.vel = p.vel * 0.93 if on_ice(p.pos) else Vector2.ZERO
		if m.has("mv") and p.t >= int(m["mv"][0]) and p.t <= int(m["mv"][1]) and room > 0.0:
			p.vel = p.dir * minf(float(m["mv"][2]) * 1.15, room)
		elif p.t <= s and room > 0.7 + reach and room < 2.6 + reach:
			p.vel = p.dir * minf(0.13, (room - reach - 0.6) / maxf(1.0, s - p.t + 1.0))  # step in to reach the target
	else:
		p.vel *= 0.96
	if m.has("rise") and p.t == s:
		p.air = true
		p.y = 0.01
		p.vy = float(m["rise"])
		p.airdash = 1
	if m.get("slam", false) and p.t == s:
		p.vy = -0.2
	if m.has("shot"):
		if p.t == s:
			var b := Hazard.new()
			b.kind = "bolt"
			b.pos = p.pos + p.dir * 0.8
			b.vel = p.dir * 0.3
			b.life = 48
			b.r = 0.55
			bolts.append(b)
			ev("shot", b.pos, 1.1)
			p.contact = true
	elif p.t >= s and p.t < last:
		p.hitn = 0 if hits == 1 else mini(hits - 1, (p.t - s) / gap)
		if hits == 1 or (p.t - s) % gap < int(m["a"]):
			_sweep()
	if p.t >= last + int(m["r"]) * (0.75 if int(m["lv"]) < 4 else 0.6):
		_ready_up()


func _sweep() -> void:
	var m := p.m
	var box: Array = m["box"]
	var side := Vector2(-p.dir.y, p.dir.x)
	var key := atk_id * 100 + p.hitn
	for v in mobs:
		if v.hp <= 0 or v.last_hit == key or v.juggle >= JUGGLE:
			continue
		var d := v.pos - p.pos
		var fx := d.dot(p.dir)
		if fx + v.r < box[0] or fx - v.r > box[1] or absf(d.dot(side)) > float(m["wide"]) + v.r:
			continue
		if v.y + v.h < p.y + box[2] or v.y > p.y + box[3]:
			continue
		v.last_hit = key
		_strike(v, m, p.dir)
	# bat shots back where they came from
	for z in shots:
		var d := z.pos - p.pos
		if not z.hit and d.dot(p.dir) > -0.3 and d.dot(p.dir) < float(box[1]) + 0.5 and absf(d.dot(side)) < float(m["wide"]) + 0.3 and p.y < 1.5:
			z.hit = true
			var b := Hazard.new()
			b.kind = "bolt"
			b.pos = z.pos
			b.vel = -z.vel.normalized() * 0.32
			b.life = 60
			b.r = 0.6
			b.dmg = 70.0
			bolts.append(b)
			p.contact = true
			p.meter = minf(100.0, p.meter + 4.0)
			ev("parry", z.pos, 1.0)


func _strike(v: Mob, m: Dictionary, dir: Vector2) -> void:
	var lvl := int(m["lv"])
	var is_crit := rng.randf() < crit()
	var dmg := float(m["dmg"]) * power() * rng.randf_range(0.93, 1.07) * (1.7 if is_crit else 1.0) * (1.5 if v.state == "broken" or stuck(v) else 1.0)
	if lv >= 10 and combo >= 10:
		dmg *= 1.15
	if p.focus > 0:
		dmg *= 1.3
	if lv >= 12 and p.move == "super":
		dmg *= 1.4
	var cracked := v.shell and lvl >= 2
	if v.shell and not cracked:
		dmg *= 0.35
	dmg = maxf(1.0, roundf(dmg))
	p.contact = true
	combo += 1
	combo_left = 130
	best = maxi(best, combo)
	if lv >= 16 and combo >= 20 and p.hp > 0:
		p.hp = minf(p.max_hp, p.hp + p.max_hp * 0.004)
	if p.move != "super":
		p.meter = minf(100.0, p.meter + float(m["dmg"]) * 0.055 * (1.0 + 0.1 * stats["sau"] + gear_of("mayo")))
	v.hp = maxf(0.0, v.hp - dmg)
	v.seen = 0
	v.awake = true
	var multi: bool = m.get("hits", 1) > 1
	var final: bool = not multi or p.hitn >= int(m["hits"]) - 1
	stop = maxi(stop, ([0, 3, 6, 6, 3][lvl] if final else 2))
	ev("hit", v.pos, v.y + v.h * 0.6, {"dmg": int(dmg), "lv": lvl, "crit": is_crit, "id": v.id, "combo": combo, "big": v.max_poise > 0.0, "shell": v.shell and not cracked})
	if cracked:
		v.shell = false
		ev("crack", v.pos, v.h * 0.6)
	if p.air and not m.has("rise") and v.y > 0.3 and not m.get("slam", false):
		p.vy = -0.05 if m.has("pop") and final else maxf(p.vy, 0.06)
	if v.max_poise > 0.0 and v.hp > 0:
		if v.state != "broken":
			v.poise -= dmg * float(m.get("stagger", 1.0))
			if v.poise <= 0.0:
				v.state = "broken"
				v.t = 0
				v.act = ""
				v.vel = Vector2.ZERO
				ev("break", v.pos, v.h)
		return
	v.dir = -dir
	var kb := float(m["kb"])
	if v.hp <= 0:
		_kill(v, dir)
		return
	if v.shell:
		v.vel = Vector2.ZERO
		return  # light blows just clink off the ice
	if m.get("pull", false):
		v.vel = -dir * maxf(0.0, v.pos.distance_to(p.pos) - 1.2) * 0.15
		v.state = "hurt"
		v.dur = 34
	elif m.has("launch") or v.y > 0.0:
		if m.get("scoop", false):
			v.juggle = 0
		v.juggle += 1
		v.y = maxf(v.y, 0.05)
		v.state = "air"
		if multi and not final:
			v.vy = 0.05
			v.vel = (p.pos + p.dir * 1.3 - v.pos).limit_length(1.0) * 0.06
		elif m.get("slam", false):
			v.vy = -0.28
			v.vel = dir * 0.04
		else:
			v.vy = float(m["launch"]) if m.has("launch") and v.juggle <= 2 else (0.12 if m.has("launch") else float(m.get("pop", 0.085)))
			v.vel = dir * (kb if m.has("launch") else 0.02)
	else:
		v.state = "hurt"
		v.dur = int(m["hs"]) + 8
		v.vel = dir * kb
	v.t = 0


func _kill(v: Mob, dir: Vector2) -> void:
	v.state = "dead"
	v.t = 0
	v.vy = 0.16
	v.y = maxf(v.y, 0.05)
	v.vel = dir * (0.13 if v.max_poise == 0.0 else 0.02)
	kills += 1
	var k: Dictionary = KINDS[v.kind]
	var gap := clampf(1.0 - maxi(0, lv - v.lv - 2) * 0.2, 0.15, 1.0)  # weak prey teaches little
	var bonus := 1.0 + minf(combo, 30) / 60.0
	var got := roundf(k["xp"] * (1.0 + 0.32 * (v.lv - 1)) * gap * bonus)
	ev("die", v.pos, v.y + v.h * 0.5, {"kind": v.kind, "xp": int(got), "id": v.id})
	if v.spawn >= 0:  # helpers called by a boss (-1) never come back
		respawns.append([v.spawn, 1200 if is_boss(v) else (3600 if v.max_poise > 0.0 else 900)])
	if is_boss(v):
		warp = 999  # the portal opening underfoot must not whisk anyone away from the loot
		fighting_boss = false
		hazards.clear()
		shots.clear()
		for m in mobs:
			if m.spawn < 0 and m.hp > 0:
				m.hp = 0
				m.state = "dead"
				m.t = 0
	_drop(v)
	gain(got)
	if quest < quests.size() and quests[quest]["kind"] == v.kind:
		count += 1
		if count >= int(quests[quest]["n"]):
			var q: Dictionary = quests[quest]
			quest += 1
			count = 0
			ev("quest", p.pos, 1.0, {"text": q["done"], "n": quest, "xp": q["xp"]})
			gain(q["xp"])


func _drop(v: Mob) -> void:
	var big := v.max_poise > 0.0
	var items := []
	if big:
		items = ["gear", "gear", "heart", "sauce"] if not is_boss(v) else ["gear", "gear", "gear", "heart", "heart"]
	else:
		if rng.randf() < 0.2: items.append("heart")
		if rng.randf() < 0.25: items.append("sauce")
		if rng.randf() < 0.15: items.append("gear")
	if kills >= 8 and not _has_weapon():
		items.append("weapon")  # nobody has to wait long for the first one
	elif is_boss(v):
		items.append("weapon")
	for i: String in items:
		var l := Loot.new()
		l.kind = "gear" if i == "weapon" else i
		l.pos = step_to(v.pos, Vector2.from_angle(rng.randf() * TAU) * (1.8 if big else 0.8))
		if l.kind == "gear":
			var roll := rng.randf()
			var rare := (3 if roll < 0.2 else 2) if is_boss(v) else ((2 if roll < 0.4 else 1) if big else (2 if roll < 0.06 else (1 if roll < 0.3 else 0)))
			l.gear = _roll(v.lv, rare, i == "weapon" or rng.randf() < 0.25)
		loot.append(l)


## A blow to the player. Dashing through one on time fills the sauce bar.
func hurt(dmg: float, from: Vector2, heavy := false, cold := false) -> bool:
	if p.hp <= 0 or p.state in [Sim.DOWN, Sim.GETUP, Sim.AIRHIT]:
		return false
	if p.inv > 0:
		if p.state in [Sim.DASH, Sim.ADASH] and p.t < 15 and not p.dodged:
			p.dodged = true
			p.meter = minf(100.0, p.meter + 12.0)
			if lv >= 18:
				p.focus = 180
			ev("dodge", p.pos, p.y + 1.6)
		return false
	var away := (p.pos - from).normalized() if p.pos.distance_to(from) > 0.05 else -p.dir
	if p.m.get("armor", false) and p.move == "fS":
		p.hp = maxf(1.0, p.hp - roundf(dmg * 0.5))
		p.inv = 30
		ev("armor", p.pos, 1.2, {"dmg": int(dmg * 0.5)})
		return true
	p.hp = maxf(0.0, p.hp - roundf(dmg))
	if p.hp <= 0 and lv >= 22 and p.guts:
		p.guts = false
		p.hp = roundf(p.max_hp * 0.2)
		ev("guts", p.pos, 1.2)
	p.meter = minf(100.0, p.meter + 5.0)
	p.move = ""
	p.chain = 0
	p.dir = -away
	if cold:
		p.chill = 170
	combo = 0
	stop = maxi(stop, 6)
	p.inv = 62
	ev("ouch", p.pos, p.y + 1.2, {"dmg": int(dmg), "heavy": heavy, "cold": cold})
	if heavy or p.air or p.hp <= 0:
		p.air = true
		p.y = maxf(p.y, 0.05)
		p.vy = 0.13
		p.vel = away * 0.11
		_go(Sim.AIRHIT)
	else:
		p.vel = away * 0.09
		_go(Sim.HIT, 18)
	if p.hp <= 0:
		deaths += 1
		p.t = 0
		ev("defeat", p.pos)
	return true


func _revive() -> void:
	p.pos = AdvStages.ALL[stage]["start"]
	p.chill = 0
	p.guts = true
	p.hp = p.max_hp
	p.vel = Vector2.ZERO
	p.y = 0.0
	p.air = false
	p.meter = 0.0
	p.inv = 90
	potions = max_potions()
	fighting_boss = false
	hazards.clear()
	shots.clear()
	mobs = mobs.filter(func(m: Mob) -> bool: return m.spawn >= 0)
	for m in mobs:
		if m.hp > 0:
			m.pos = m.home
			m.hp = m.max_hp
			m.poise = m.max_poise
			m.state = "idle"
			m.awake = false
			m.act = ""
			m.phase = 0
			m.shell = m.kind == "ice"
			m.y = 0.0
			m.vel = Vector2.ZERO
	_ready_up()
	ev("revive", p.pos)


# ---------------------------------------------------------------- monsters

func _set_state(m: Mob, s: String, dur := 0) -> void:
	m.state = s
	m.t = 0
	m.dur = dur
	m.struck = false


func _attackers() -> int:
	var n := 0
	for m in mobs:
		if m.max_poise == 0.0 and m.state in ["wind", "act"]:
			n += 1
	return n


func _touch(m: Mob, reach := 0.35) -> bool:
	return m.pos.distance_to(p.pos) < m.r + 0.4 + reach and absf(m.y - p.y) < 1.2


func _mob(m: Mob) -> void:
	m.t += 1
	m.seen += 1
	var to := p.pos - m.pos
	var d := to.length()
	match m.state:
		"dead", "air":
			m.pos = step_to(m.pos, m.vel, m.r * 0.7)
			m.y += m.vy
			m.vy -= GRAV * (1.0 + 0.07 * m.juggle)
			if m.y <= 0.0:
				m.y = 0.0
				if m.state == "air":
					m.juggle = 0
					_set_state(m, "down", 26)
					ev("thud", m.pos, 0.1)
				else:
					m.vel *= 0.8
			return
		"hurt":
			m.pos = step_to(m.pos, m.vel, m.r * 0.7)
			m.vel *= 0.86
			if m.t >= m.dur:
				_set_state(m, "chase", 0)
			return
		"down":
			if m.t >= m.dur:
				_set_state(m, "rest", 25)
			return
		"broken":
			m.y = maxf(0.0, m.y - 0.2)
			if m.t >= 230:
				m.poise = m.max_poise
				_set_state(m, "rest", 20)
			return
	if is_boss(m):
		_boss(m, to, d)
		return
	if m.state == "idle":
		if p.hp > 0 and (d < KINDS[m.kind]["aggro"] or m.awake) and zone_of(p.pos) == zone_of(m.home):
			m.awake = true
			_set_state(m, "chase")
			ev("spot", m.pos, m.h + 0.5)
			return
		if m.t % 150 == 0:
			m.goal = m.home + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 2.5
		elif m.t > 150 and m.pos.distance_to(m.goal) > 0.3:
			m.dir = (m.goal - m.pos).normalized()
			m.pos = step_to(m.pos, m.dir * 0.018, m.r)
		return
	if p.hp <= 0 or m.pos.distance_to(m.home) > 24.0 or (zone_of(p.pos) != zone_of(m.home) and d > 5.0):
		# give up, walk home and recover
		m.awake = false
		m.y = 0.0
		m.pos = step_to(m.pos, (m.home - m.pos).limit_length(0.07), m.r)
		m.dir = (m.home - m.pos).normalized() if m.pos.distance_to(m.home) > 0.1 else m.dir
		m.state = "chase"
		if m.pos.distance_to(m.home) < 0.5:
			m.hp = m.max_hp
			m.poise = m.max_poise
			_set_state(m, "idle")
		return
	match m.kind:
		"dough": _dough(m, to, d)
		"chilli": _chilli(m, to, d)
		"giant", "milk", "moo": _giant(m, to, d)
		"coal": _coal(m, to, d)
		"skewer": _skewer(m, to, d)
		"ice": _ice(m, to, d)
		"pea": _pea(m, to, d)


func _walk(m: Mob, to: Vector2, spd: float) -> void:
	if to.length() < 0.05:
		return
	m.dir = Vector2.from_angle(rotate_toward(m.dir.angle(), to.angle(), 0.12))
	m.pos = step_to(m.pos, to.normalized() * spd, m.r)


func _dough(m: Mob, to: Vector2, d: float) -> void:
	match m.state:
		"chase":
			if d > 2.6:
				_walk(m, to, KINDS["dough"]["spd"])
			else:
				_walk(m, to.rotated(1.6 if m.id % 2 else -1.6), 0.018)
				m.dir = to.normalized()
			if d < 3.0 and m.t > 20 and _attackers() < 3:
				_set_state(m, "wind", 34)
				ev("warn", m.pos, m.h + 0.3)
		"wind":
			m.dir = to.normalized() if to.length() > 0.05 else m.dir
			if m.t >= m.dur:
				_set_state(m, "act", 26)
				m.vel = m.dir * clampf(d / 26.0, 0.05, 0.13)
				m.vy = 0.11
				m.y = 0.01
		"act":
			m.pos = step_to(m.pos, m.vel, m.r)
			m.y = maxf(0.0, m.y + m.vy)
			m.vy -= GRAV
			if not m.struck and _touch(m, 0.1):
				m.struck = hurt(m.dmg, m.pos)
			if m.t >= m.dur:
				m.y = 0.0
				_set_state(m, "rest", 50)
		"rest":
			if m.t >= m.dur:
				_set_state(m, "chase")


func _chilli(m: Mob, to: Vector2, d: float) -> void:
	match m.state:
		"chase":
			if d > 7.0:
				_walk(m, to, KINDS["chilli"]["spd"])
			elif d < 3.2 and m.t < 90:
				_walk(m, -to, 0.045)
				m.dir = to.normalized()
			else:
				_walk(m, to.rotated(1.5 if m.id % 2 else -1.5), 0.03)
				m.dir = to.normalized()
			if d < 8.0 and m.t > 40 and _attackers() < 3:
				_set_state(m, "wind", 46)
				ev("warn", m.pos, m.h + 0.3)
		"wind":
			if m.t < 34 and to.length() > 0.05:
				m.dir = to.normalized()
			if m.t >= m.dur:
				_set_state(m, "act", 36)
				ev("charge", m.pos)
		"act":
			var was := m.pos
			m.pos = step_to(m.pos, m.dir * 0.25, m.r)
			if not m.struck and _touch(m, 0.15):
				m.struck = hurt(m.dmg, m.pos, true)
			if m.t >= m.dur or was.distance_to(m.pos) < 0.12:
				_set_state(m, "rest", 62 if m.t < 100 else 40)
		"rest":
			if m.t >= m.dur:
				_set_state(m, "chase")


## Sliding block of ice. Comes at you like a curling stone and turns once.
func _ice(m: Mob, to: Vector2, d: float) -> void:
	match m.state:
		"chase":
			if d > 4.5:
				_walk(m, to, KINDS["ice"]["spd"])
			else:
				_walk(m, to.rotated(1.5 if m.id % 2 else -1.5), 0.02)
				m.dir = to.normalized()
			if d < 6.0 and m.t > 34 and _attackers() < 3:
				_set_state(m, "wind", 36)
				ev("warn", m.pos, m.h + 0.3)
		"wind":
			if to.length() > 0.05:
				m.dir = to.normalized()
			if m.t >= m.dur:
				_set_state(m, "act", 64)
				m.step = 0
				ev("charge", m.pos)
		"act":
			var was := m.pos
			m.pos = step_to(m.pos, m.dir * 0.19, m.r)
			if not m.struck and _touch(m, 0.1):
				m.struck = hurt(m.dmg, m.pos, false, true)
			if (m.t == 32 or was.distance_to(m.pos) < 0.09) and m.step == 0 and to.length() > 0.05:
				m.step = 1
				m.dir = to.normalized()
			if m.t >= m.dur:
				_set_state(m, "rest", 55)
		"rest":
			if m.t >= m.dur:
				_set_state(m, "chase")


## Runs up, lights its fuse and blows up, scorching other monsters too. Any blow puts the fuse out.
func _coal(m: Mob, to: Vector2, d: float) -> void:
	match m.state:
		"chase":
			_walk(m, to, KINDS["coal"]["spd"] * (1.0 if d > 1.4 else 0.0))
			if d < 2.0 and m.t > 24 and _attackers() < 3:
				_set_state(m, "wind", 52)
				var z := _circle(m.pos, 2.7, 52, m.dmg, true)
				z.owner = m
				ev("fuse", m.pos, m.h + 0.3)
		"wind":
			if m.t >= m.dur:
				ev("boom", m.pos, 0.6)
				_flames(m.pos, 1.7, 170)
				for v in mobs:
					if v != m and v.hp > 0 and v.juggle < JUGGLE and v.pos.distance_to(m.pos) < 2.7 + v.r:
						var away := (v.pos - m.pos).normalized() if v.pos.distance_to(m.pos) > 0.05 else Vector2(1, 0)
						_strike(v, {"dmg": 150.0, "lv": 3, "hs": 34, "kb": 0.16}, away)
				_set_state(m, "rest", 120)
		"rest":
			if m.t >= m.dur:
				_set_state(m, "chase")


## Lines up, thrusts a long way, and is stuck in the ground for a while after a miss.
func _skewer(m: Mob, to: Vector2, d: float) -> void:
	match m.state:
		"chase":
			if d > 6.0:
				_walk(m, to, KINDS["skewer"]["spd"])
			else:
				_walk(m, to.rotated(1.5 if m.id % 2 else -1.5), 0.026)
				m.dir = to.normalized()
			if d < 7.5 and m.t > 40 and _attackers() < 3:
				_set_state(m, "wind", 48)
				var z := Hazard.new()
				z.kind = "line"
				z.owner = m
				z.r = 8.5
				z.delay = 48
				z.life = 48
				hazards.append(z)
				ev("warn", m.pos, m.h + 0.3)
		"wind":
			if to.length() > 0.05 and m.t < m.dur - 15:
				m.dir = to.normalized()
			if m.t >= m.dur:
				_set_state(m, "act", 24)
				ev("charge", m.pos)
		"act":
			m.pos = step_to(m.pos, m.dir * 0.34, m.r)
			if not m.struck and _touch(m, 0.15):
				m.struck = hurt(m.dmg, m.pos, true)
			if m.t >= m.dur:
				var hit := m.struck
				_set_state(m, "rest", 50 if hit else 110)
				if not hit:
					m.act = "stuck"
					ev("stuck", m.pos, m.h)
		"rest":
			if m.t >= m.dur:
				m.act = ""
				_set_state(m, "chase")


## Nose down in the floor: takes extra damage.
func stuck(m: Mob) -> bool:
	return m.kind == "skewer" and m.state == "rest" and m.act == "stuck"


func _shoot(m: Mob, dir: Vector2, spd: float, dmg: float) -> void:
	var z := Hazard.new()
	z.kind = "bolt"
	z.pos = m.pos + dir * (m.r + 0.3)
	z.vel = dir * spd
	z.r = 0.32
	z.life = 110
	z.dmg = dmg
	z.slick = is_boss(m)  # looks like an icicle instead of a pea
	shots.append(z)


## Keeps its distance and spits three peas. A well timed punch sends them back.
func _pea(m: Mob, to: Vector2, d: float) -> void:
	match m.state:
		"chase":
			if d > 9.0:
				_walk(m, to, KINDS["pea"]["spd"])
			elif d < 4.5 and m.t < 80:
				_walk(m, -to, 0.05)
				m.dir = to.normalized()
			else:
				_walk(m, to.rotated(1.5 if m.id % 2 else -1.5), 0.028)
				m.dir = to.normalized()
			if d < 10.5 and m.t > 50 and _attackers() < 3:
				_set_state(m, "wind", 40)
				ev("warn", m.pos, m.h + 0.3)
		"wind":
			if to.length() > 0.05:
				m.dir = to.normalized()
			if m.t >= m.dur:
				_set_state(m, "act", 40)
		"act":
			if m.t in [2, 14, 26]:
				if to.length() > 0.05:
					m.dir = to.normalized()
				_shoot(m, m.dir, 0.15, m.dmg)
				ev("pew", m.pos, 0.9)
			if m.t >= m.dur:
				_set_state(m, "rest", 70)
		"rest":
			if m.t >= m.dur:
				_set_state(m, "chase")


func _circle(at: Vector2, r: float, delay: int, dmg: float, quiet := false) -> Hazard:
	var z := Hazard.new()
	z.pos = at
	z.r = r
	z.delay = delay
	z.dmg = dmg
	z.life = delay + 12
	z.quiet = quiet
	hazards.append(z)
	return z


func _ring(at: Vector2, dmg: float) -> void:
	var z := Hazard.new()
	z.kind = "ring"
	z.pos = at
	z.r = 1.5
	z.dmg = dmg
	z.life = 95
	hazards.append(z)
	ev("ring", at, 0.1)


## Jumps onto a marked spot. Shared by the giant and the boss.
func _leap(m: Mob, air: int) -> bool:
	var k := clampf(float(m.t) / air, 0.0, 1.0)
	m.pos = m.from.lerp(m.goal, k)
	m.y = sin(k * PI) * 4.5
	if m.t >= air:
		m.y = 0.0
		ev("slam", m.pos, 0.2, {"big": true})
		return true
	return false


func _giant(m: Mob, to: Vector2, d: float) -> void:
	match m.state:
		"chase":
			if d > 3.0:
				_walk(m, to, KINDS[m.kind]["spd"])
			if m.t > 45 and d < 11.0:
				m.step += 1
				m.act = ("leap" if m.step % 3 != 0 else "ring") if m.kind == "giant" else ["ring", "leap", "spit"][m.step % 3]
				_set_state(m, "wind", 30)
				ev("warn", m.pos, m.h + 0.3)
		"wind":
			if to.length() > 0.05:
				m.dir = to.normalized()
			if m.t >= m.dur:
				_set_state(m, "act")
				if m.act == "leap":
					m.from = m.pos
					m.goal = step_to(p.pos, Vector2.ZERO, m.r)
					_circle(m.goal, 3.3, 46, m.dmg, true)
		"act":
			if m.act == "leap":
				if _leap(m, 46):
					_set_state(m, "rest", 75)
			elif m.act == "spit":  # sour milk that freezes, or hot fat that burns, where it lands
				if m.t % 12 == 0:
					var at := p.pos + p.vel * 20.0 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 2.6)
					var z := _circle(at, 1.8, 48, m.dmg * 0.7)
					z.slick = m.kind == "milk"
					z.fire = m.kind == "moo"
					ev("spit", m.pos, m.h)
				if m.t >= 74:
					_set_state(m, "rest", 65)
			elif m.t == 12:
				ev("slam", m.pos, 0.2, {"big": true})
				_ring(m.pos, m.dmg * 0.8)
				_set_state(m, "rest", 70)
		"rest":
			if m.t >= m.dur:
				_set_state(m, "chase")


func _boss(m: Mob, to: Vector2, d: float) -> void:
	if not fighting_boss:
		m.pos = m.pos.lerp(m.home, 0.05)
		if p.hp > 0 and p.pos.distance_to(arena) < ARENA_R - 3.5:
			fighting_boss = true
			m.awake = true
			_set_state(m, "rest", 130)
			m.dir = to.normalized()
			ev("boss", m.pos, m.h)
		return
	var left := m.hp / m.max_hp
	var angry := left < 0.5
	if p.hp <= 0:
		return
	if (left < 0.7 and m.phase == 0) or (left < 0.35 and m.phase == 1):
		if m.state in ["chase", "rest"]:
			m.phase += 1
			m.act = "summon"
			_set_state(m, "act")
			ev("rage", m.pos, m.h, {"phase": m.phase})
			for i in 3:
				var s := Mob.new()
				next_id += 1
				s.id = next_id
				var help: Array = HELPERS[m.kind]
				s.kind = "dough" if m.kind == "boss" and m.phase == 1 else help[0][i]
				s.lv = help[1]
				s.shell = s.kind == "ice"
				s.spawn = -1
				s.home = arena
				s.pos = arena + Vector2.from_angle(TAU * i / 3.0 + 0.5) * 11.0
				var k: Dictionary = KINDS[s.kind]
				s.max_hp = k["hp"] * help[2]
				s.hp = s.max_hp
				s.dmg = k["dmg"] * help[3]
				s.r = k["r"]
				s.h = k["h"]
				s.awake = true
				mobs.append(s)
			return
	match m.state:
		"chase":
			if d > 3.4:
				_walk(m, to, KINDS[m.kind]["spd"] * (1.5 if angry else 1.0))
			if m.t > (34 if angry else 55):
				m.step += 1
				m.act = PATTERN[m.kind][m.step % (PATTERN[m.kind] as Array).size()]
				_set_state(m, "wind", 26 if angry else 36)
				ev("warn", m.pos, m.h + 0.4)
		"wind":
			if to.length() > 0.05 and m.t < m.dur - 6:
				m.dir = to.normalized()
			if m.t >= m.dur:
				_set_state(m, "act")
				if m.act == "leap":
					m.from = m.pos
					m.goal = arena + (p.pos - arena).limit_length(ARENA_R - 2.5)
					_circle(m.goal, 4.0, 50, m.dmg, true)
		"act":
			match m.act:
				"leap":
					if _leap(m, 50):
						if angry:
							_ring(m.pos, m.dmg * 0.7)
						_set_state(m, "rest", 60)
				"rain":
					if m.t % (9 if angry else 12) == 0:
						var at := p.pos + p.vel * 22.0 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 3.6)
						_circle(arena + (at - arena).limit_length(ARENA_R - 1.0), 1.9, 52, m.dmg * 0.75).slick = m.kind == "icecream"
						ev("spit", m.pos, m.h)
					if m.t >= (120 if angry else 96):
						_set_state(m, "rest", 70)
				"ring":
					if m.t % 38 == 10:
						ev("slam", m.pos, 0.2, {"big": true})
						_ring(m.pos, m.dmg * 0.75)
					if m.t >= (100 if angry else 60):
						_set_state(m, "rest", 65)
				"spray":
					# a fan of boiling drops that crawls outward along the way it faces
					if m.t % 7 == 0 and m.t <= 42:
						var n := m.t / 7
						for a in ([-0.42, 0.0, 0.42] if not angry else [-0.75, -0.38, 0.0, 0.38, 0.75]):
							_circle(m.pos + m.dir.rotated(a) * (1.6 + n * 1.9), 1.25, 34, m.dmg * 0.75, true)
					if m.t >= 80:
						_set_state(m, "rest", 70)
				"roll":
					# rolls across the plate and comes back off the rim
					if m.t == 1:
						m.goal = m.dir
						m.from = Vector2.ZERO  # x counts the bounces
						ev("charge", m.pos)
					m.pos += m.goal * (0.3 if angry else 0.24)
					m.dir = m.goal
					if m.t % 16 == 0:
						m.struck = false
					if not m.struck and _touch(m, 0.1):
						m.struck = hurt(m.dmg, m.pos, true, true)
					if m.pos.distance_to(arena) > ARENA_R - 1.8:
						m.pos = arena + (m.pos - arena).limit_length(ARENA_R - 1.85)
						m.from.x += 1
						m.struck = false
						ev("slam", m.pos, 0.2, {"big": true})
						_freeze(m.pos, 2.4)
						if m.from.x >= (4 if angry else 3):
							_set_state(m, "rest", 95)
						else:
							m.goal = (p.pos - m.pos).normalized()
				"flip":
					# slams the spatula down along a line, again and again
					if m.t % 40 == 1 and m.t < (150 if angry else 100):
						if to.length() > 0.05:
							m.dir = to.normalized()
						for n in 6:
							_circle(m.pos + m.dir * (1.8 + n * 2.1), 1.5, 34 + n * 2, m.dmg * 0.85, true)
					if m.t % 40 == 35 and m.t < (150 if angry else 100):
						ev("slam", m.pos + m.dir * 5.0, 0.2, {"big": true})
					if m.t >= (165 if angry else 125):
						_set_state(m, "rest", 80)
				"knives":
					if m.t % 30 == 10 and m.t < (130 if angry else 100):
						if to.length() > 0.05:
							m.dir = to.normalized()
						var n := 3 if angry else 2
						for a in range(-n, n + 1):
							_shoot(m, m.dir.rotated(a * 0.24), 0.16, m.dmg * 0.6)
						ev("pew", m.pos, 2.0)
					if m.t >= 140:
						_set_state(m, "rest", 60)
				"sweep":
					# spins with the spatula held out: stay away, then jump the shockwave
					if m.t == 1:
						_circle(m.pos, 5.6, 50, m.dmg, true)
					if m.t == 50:
						ev("slam", m.pos, 0.2, {"big": true})
						if angry:
							_ring(m.pos, m.dmg * 0.7)
					if m.t >= 95:
						_set_state(m, "rest", 85)
				"flambe":
					# trails of fire run outward like spokes
					if m.t in ([1, 60] if angry else [1]):
						var n := 7 if angry else 6
						for a in n:
							for k in 6:
								var at := m.pos + Vector2.from_angle(TAU * (a + (0.5 if m.t > 1 else 0.0)) / n + m.dir.angle()) * (2.6 + k * 2.1)
								if at.distance_to(arena) < ARENA_R - 0.5:
									_circle(at, 1.0, 40 + k * 7, m.dmg * 0.65, true).fire = true
						ev("charge", m.pos)
					if m.t >= (150 if angry else 100):
						_set_state(m, "rest", 70)
				"burst":
					# rings of ice shards, each turned a little from the last
					if m.t % 18 == 6 and m.t < (96 if angry else 72):
						var n := 14 if angry else 11
						for a in n:
							_shoot(m, Vector2.from_angle(TAU * a / n + m.t * 0.021), 0.125, m.dmg * 0.6)
						ev("pew", m.pos, 1.5)
					if m.t >= 110:
						_set_state(m, "rest", 65)
				"summon":
					if m.t >= 70:
						_set_state(m, "rest", 40)
		"rest", "idle":
			if to.length() > 0.05:
				m.dir = Vector2.from_angle(rotate_toward(m.dir.angle(), to.angle(), 0.05))
			if m.t >= m.dur:
				_set_state(m, "chase")


func _crowding() -> void:
	for i in mobs.size():
		var a := mobs[i]
		if a.hp <= 0:
			continue
		for j in range(i + 1, mobs.size()):
			var b := mobs[j]
			var gap := a.r + b.r + 0.1
			if b.hp <= 0 or absf(a.pos.x - b.pos.x) > gap or a.pos.distance_to(b.pos) > gap or absf(a.y - b.y) > 1.0:
				continue
			var push := (a.pos - b.pos).normalized() if a.pos.distance_to(b.pos) > 0.01 else Vector2(1, 0)
			if a.max_poise == 0.0: a.pos = step_to(a.pos, push * 0.03, a.r)
			if b.max_poise == 0.0: b.pos = step_to(b.pos, -push * 0.03, b.r)
		# big ones are solid for the player
		if a.max_poise > 0.0 and a.y < 0.5 and p.pos.distance_to(a.pos) < a.r + 0.4 and p.state not in [Sim.DASH, Sim.ADASH]:
			var out := (p.pos - a.pos).normalized() if p.pos.distance_to(a.pos) > 0.01 else Vector2(-1, 0)
			p.pos = step_to(p.pos, a.pos + out * (a.r + 0.4) - p.pos)


func _hazards() -> void:
	for z in hazards:
		z.t += 1
		if z.kind == "ring":
			z.r += 0.15
			var gap := absf(p.pos.distance_to(z.pos) - z.r)
			if not z.hit and gap < 0.45 and p.y < 0.55:
				z.hit = hurt(z.dmg, z.pos)
		elif z.t == z.delay:
			ev("splash", z.pos, 0.1, {"r": z.r, "quiet": z.quiet, "cold": z.slick})
			if z.slick:
				_freeze(z.pos, z.r)
			if z.fire:
				_flames(z.pos, z.r * 0.9, 150)
		if z.kind == "circle" and z.t >= z.delay and z.t < z.delay + 6 and not z.hit and p.y < 1.3 and p.pos.distance_to(z.pos) < z.r + 0.2:
			z.hit = hurt(z.dmg, z.pos, true, z.slick)
	hazards = hazards.filter(func(z: Hazard) -> bool: return z.t < z.life and not (z.owner != null and z.t < z.delay and z.owner.state != "wind"))


func _flames(at: Vector2, r: float, life: int) -> void:
	var z := Hazard.new()
	z.kind = "fire"
	z.pos = at
	z.r = r
	z.life = life
	hazards.append(z)


## Where a vent is in its cycle: 0 quiet, 1 glowing, 2 flames.
func vent(v: Array) -> int:
	var t := (ticks + int(v[3])) % VENT_CYCLE
	return 0 if t < VENT_WARN else (1 if t < VENT_ON else 2)


func in_fire(q: Vector2) -> bool:
	for v: Array in AdvStages.ALL[stage].get("vents", []):
		if vent(v) == 2 and q.distance_to(Vector2(v[0], v[1])) < v[2]:
			return true
	for z in hazards:
		if z.kind == "fire" and q.distance_to(z.pos) < z.r:
			return true
	return false


## Fire burns away a little health at a time, but never the last of it.
func _heat() -> void:
	if p.hp <= 0 or p.inv > 0 or p.y > 0.7 or not in_fire(p.pos):
		p.heat = maxi(0, p.heat - 1)
		return
	p.heat += 1
	if p.heat >= 18:
		p.heat = 0
		var v := roundf(p.max_hp * 0.035)
		if p.hp > v:
			p.hp -= v
			ev("burn", p.pos, 1.2, {"dmg": int(v)})


## A patch of ice that melts after a while.
func _freeze(at: Vector2, r: float) -> void:
	var z := Hazard.new()
	z.kind = "slick"
	z.pos = at
	z.r = r
	z.life = 540
	hazards.append(z)


func _shots() -> void:
	for z in shots:
		z.t += 1
		z.pos += z.vel
		if not z.hit and p.y < 1.5 and z.pos.distance_to(p.pos) < z.r + 0.4:
			if hurt(z.dmg, z.pos, false, stage == 1):
				z.hit = true
	shots = shots.filter(func(z: Hazard) -> bool: return not z.hit and z.t < z.life)


func _bolts() -> void:
	for b in bolts:
		b.t += 1
		b.pos += b.vel
		for v in mobs:
			if v.hp > 0 and not b.hit and v.juggle < JUGGLE and v.pos.distance_to(b.pos) < v.r + b.r and v.y < 1.8:
				b.hit = true
				_strike(v, {"dmg": b.dmg if b.dmg > 0.0 else float(moves["S"]["dmg"]), "lv": 3, "hs": 34, "kb": 0.05}, b.vel.normalized())
				ev("splat", b.pos, 1.0)
	bolts = bolts.filter(func(b: Hazard) -> bool: return not b.hit and b.t < b.life)


func _loot() -> void:
	for l in loot:
		l.t += 1
		var d := l.pos.distance_to(p.pos)
		if l.t > 24 and d < 3.5 and p.hp > 0:
			l.pos = l.pos.move_toward(p.pos, 0.2)
		if l.t > 24 and d < 0.9 and p.hp > 0:
			var to := take(l.gear) if l.kind == "gear" else ""
			if l.kind == "gear" and to == "":
				if not l.told:
					l.told = true
					ev("full", l.pos)
				continue
			l.t = 99999
			match l.kind:
				"heart":
					p.hp = minf(p.max_hp, p.hp + p.max_hp * 0.12)
					ev("pick", l.pos, 1.0, {"kind": "heart"})
				"sauce":
					p.meter = minf(100.0, p.meter + 25.0)
					ev("pick", l.pos, 1.0, {"kind": "sauce"})
				"gear":
					ev("pick", l.pos, 1.0, {"kind": "gear", "gear": l.gear, "to": to})
	loot = loot.filter(func(l: Loot) -> bool: return l.t < 3600)
