class_name Moves
extends RefCounted
## Frame data. Times are in ticks (60 per second), distances in metres, speeds in metres per tick.
## s/a/r = startup/active/recovery, hs/bs = hitstun/blockstun, box = [x0, x1, y0, y1] in front of the fighter.
## grab: throws a grounded opponent, cannot be blocked. catch: a grab that also snatches someone mid-combo.
## armor: shrugs off one hit until the move is over. airdash (per character): free dashes per jump.
## scoop: picks up someone falling out of a combo just above the floor and launches them afresh, so the combo
## can go round again. In matches Sim.SCOOPS times per combo, in training forever.
## pop: speed at which it bumps an airborne victim upward, while the attacker drops first and gets ready to scoop.
## lv: 1 light, 2 heavy, 3 special, 4 super. A move that connects cancels into any higher level.

const CHARS := {
	"nugget": {
		"name": "นักเก็ต", "tag": "สมดุล เล่นง่าย", "hp": 1500, "walk": 0.060, "back": 0.048, "poke": "S", "mid": "fS", "anti": "dS",
		"super_name": "พายุน้ำมันเดือด!!",
		"moves": {
			"L": {"s": 5, "a": 3, "r": 9, "dmg": 30, "hs": 17, "bs": 11, "kb": 0.045, "lv": 1, "box": [0.0, 1.45, 0.7, 1.6], "mv": [1, 5, 0.02]},
			"dL": {"s": 5, "a": 3, "r": 10, "dmg": 30, "hs": 17, "bs": 11, "kb": 0.045, "lv": 1, "box": [0.0, 1.45, 0.0, 0.6], "guard": "low"},
			"H": {"s": 9, "a": 4, "r": 18, "dmg": 70, "hs": 24, "bs": 15, "kb": 0.08, "lv": 2, "box": [0.0, 1.8, 0.6, 1.7], "mv": [2, 9, 0.04]},
			"dH": {"s": 8, "a": 6, "r": 22, "dmg": 70, "hs": 30, "bs": 14, "kb": 0.03, "lv": 2, "box": [-0.1, 1.55, 0.2, 2.6], "mv": [1, 8, 0.05], "launch": 0.205, "launcher": true},
			"S": {"s": 11, "a": 1, "r": 24, "dmg": 100, "hs": 34, "bs": 16, "kb": 0.06, "lv": 3, "box": [0, 0, 0, 0], "shot": 0.15},
			"fS": {"s": 9, "a": 9, "r": 20, "dmg": 90, "hs": 30, "bs": 17, "kb": 0.17, "lv": 3, "box": [0.0, 1.2, 0.3, 1.6], "mv": [6, 18, 0.17], "launch": 0.11, "wall": true},
			"dS": {"s": 5, "a": 12, "r": 26, "dmg": 110, "hs": 30, "bs": 16, "kb": 0.05, "lv": 3, "box": [-0.1, 1.15, 0.0, 2.2], "mv": [2, 9, 0.05], "launch": 0.17, "rise": 0.16, "inv": 8},
			"jL": {"s": 4, "a": 5, "r": 8, "dmg": 30, "hs": 18, "bs": 11, "kb": 0.03, "lv": 1, "box": [-0.2, 1.4, -0.5, 1.7], "guard": "high"},
			"jH": {"s": 7, "a": 6, "r": 12, "dmg": 70, "hs": 24, "bs": 15, "kb": 0.04, "lv": 2, "box": [-0.2, 1.6, -0.7, 1.8], "guard": "high"},
			"jS": {"s": 7, "a": 12, "r": 14, "dmg": 100, "hs": 26, "bs": 16, "kb": 0.05, "lv": 3, "box": [-0.3, 1.5, -1.0, 1.8], "guard": "high", "slam": true},
			"throw": {"s": 4, "a": 2, "r": 22, "dmg": 120, "hs": 0, "bs": 0, "kb": 0.0, "lv": 0, "box": [0.0, 1.0, 0.0, 1.5], "grab": true},
			"super": {"s": 6, "a": 3, "r": 34, "dmg": 40, "hs": 26, "bs": 16, "kb": 0.02, "lv": 4, "box": [-1.0, 2.0, 0.0, 3.0], "mv": [1, 42, 0.07], "hits": 8, "gap": 5, "launch": 0.18, "wall": true, "inv": 10},
		},
		"combos": [
			["L", "L", "H", "S"],
			["L", "L", "dH", "jL", "jL", "jH", "jS"],
			["L", "L", "H", "S", "sdash", "dH", "jL", "jL", "jH", "jS"],
			["L", "L", "H", "super"],
		],
	},
	"fries": {
		"name": "เฟรนช์ฟรายส์", "tag": "แขนยาว คุมระยะ", "hp": 1500, "walk": 0.054, "back": 0.050, "poke": "", "mid": "S", "anti": "",
		"super_name": "ฝนเฟรนช์ฟรายส์!!",
		"moves": {
			"L": {"s": 5, "a": 3, "r": 10, "dmg": 30, "hs": 18, "bs": 11, "kb": 0.045, "lv": 1, "box": [0.0, 1.9, 0.7, 1.6]},
			"dL": {"s": 6, "a": 3, "r": 11, "dmg": 30, "hs": 18, "bs": 11, "kb": 0.045, "lv": 1, "box": [0.0, 1.9, 0.0, 0.6], "guard": "low"},
			"H": {"s": 10, "a": 4, "r": 20, "dmg": 70, "hs": 26, "bs": 15, "kb": 0.08, "lv": 2, "box": [0.0, 2.4, 0.5, 1.7], "mv": [2, 10, 0.02]},
			"dH": {"s": 8, "a": 6, "r": 24, "dmg": 70, "hs": 30, "bs": 14, "kb": 0.03, "lv": 2, "box": [-0.1, 1.9, 0.2, 2.8], "mv": [1, 8, 0.04], "launch": 0.205, "launcher": true},
			"S": {"s": 12, "a": 4, "r": 17, "dmg": 100, "hs": 28, "bs": 16, "kb": 0.17, "lv": 3, "box": [0.2, 3.5, 0.6, 1.6], "launch": 0.11, "wall": true},
			"fS": {"s": 13, "a": 5, "r": 20, "dmg": 70, "hs": 36, "bs": 15, "kb": 0.0, "lv": 3, "box": [0.2, 3.3, 0.4, 1.7], "pull": true},
			"dS": {"s": 9, "a": 8, "r": 24, "dmg": 90, "hs": 28, "bs": 15, "kb": 0.06, "lv": 3, "box": [-0.6, 2.2, 0.0, 0.6], "guard": "low", "launch": 0.12, "mv": [4, 14, 0.05]},
			"jL": {"s": 5, "a": 5, "r": 8, "dmg": 30, "hs": 18, "bs": 11, "kb": 0.03, "lv": 1, "box": [-0.2, 1.7, -0.5, 1.7], "guard": "high"},
			"jH": {"s": 8, "a": 6, "r": 12, "dmg": 70, "hs": 24, "bs": 15, "kb": 0.04, "lv": 2, "box": [-0.2, 1.9, -0.8, 1.8], "guard": "high"},
			"jS": {"s": 8, "a": 12, "r": 14, "dmg": 90, "hs": 26, "bs": 16, "kb": 0.05, "lv": 3, "box": [-0.3, 1.7, -1.3, 1.8], "guard": "high", "slam": true},
			"throw": {"s": 4, "a": 2, "r": 22, "dmg": 120, "hs": 0, "bs": 0, "kb": 0.0, "lv": 0, "box": [0.0, 1.0, 0.0, 1.5], "grab": true},
			"super": {"s": 8, "a": 3, "r": 34, "dmg": 38, "hs": 26, "bs": 16, "kb": 0.0, "lv": 4, "box": [0.0, 6.0, 0.0, 3.5], "hits": 8, "gap": 6, "launch": 0.16, "inv": 10},
		},
		"combos": [
			["L", "L", "H", "S"],
			["L", "L", "dH", "jL", "jL", "jH", "jS"],
			["L", "L", "H", "fS", "sdash", "dH", "jL", "jL", "jH", "jS"],
			["L", "L", "H", "super"],
		],
	},
	"drumstick": {
		"name": "น่องบิ๊ก", "tag": "ถึก หนัก จับทุ่ม", "hp": 1650, "walk": 0.046, "back": 0.038, "poke": "", "mid": "fS", "anti": "dH",
		"super_name": "ปั่นลงหม้อทอด!!",
		"moves": {
			"L": {"s": 6, "a": 3, "r": 12, "dmg": 40, "hs": 19, "bs": 12, "kb": 0.045, "lv": 1, "box": [0.0, 1.5, 0.6, 1.6], "mv": [1, 6, 0.02]},
			"dL": {"s": 6, "a": 3, "r": 12, "dmg": 40, "hs": 19, "bs": 12, "kb": 0.045, "lv": 1, "box": [0.0, 1.5, 0.0, 0.6], "guard": "low"},
			"H": {"s": 11, "a": 5, "r": 20, "dmg": 90, "hs": 27, "bs": 17, "kb": 0.07, "lv": 2, "box": [0.0, 1.9, 0.4, 1.8], "mv": [2, 11, 0.045]},
			"dH": {"s": 9, "a": 6, "r": 24, "dmg": 90, "hs": 30, "bs": 15, "kb": 0.03, "lv": 2, "box": [-0.2, 1.6, 0.2, 2.7], "mv": [1, 9, 0.05], "launch": 0.205, "launcher": true},
			"S": {"s": 8, "a": 4, "r": 30, "dmg": 155, "hs": 0, "bs": 0, "kb": 0.0, "lv": 3, "box": [0.0, 1.45, 0.0, 2.2], "mv": [1, 8, 0.03], "grab": true, "catch": true, "hold": 30},
			"fS": {"s": 13, "a": 10, "r": 22, "dmg": 110, "hs": 30, "bs": 18, "kb": 0.18, "lv": 3, "box": [0.0, 1.2, 0.2, 1.7], "mv": [8, 23, 0.16], "launch": 0.155, "wall": true, "armor": true},
			"dS": {"s": 14, "a": 5, "r": 24, "dmg": 100, "hs": 30, "bs": 18, "kb": 0.05, "lv": 3, "box": [-1.8, 2.3, 0.0, 0.5], "guard": "low", "launch": 0.15},
			"jL": {"s": 5, "a": 5, "r": 9, "dmg": 40, "hs": 19, "bs": 12, "kb": 0.03, "lv": 1, "box": [-0.2, 1.4, -0.6, 1.7], "guard": "high"},
			"jH": {"s": 8, "a": 7, "r": 12, "dmg": 90, "hs": 25, "bs": 16, "kb": 0.04, "lv": 2, "box": [-0.2, 1.6, -0.8, 1.8], "guard": "high"},
			"jS": {"s": 8, "a": 14, "r": 16, "dmg": 120, "hs": 28, "bs": 18, "kb": 0.06, "lv": 3, "box": [-0.6, 1.3, -1.1, 1.6], "guard": "high", "slam": true},
			"throw": {"s": 4, "a": 2, "r": 22, "dmg": 140, "hs": 0, "bs": 0, "kb": 0.0, "lv": 0, "box": [0.0, 1.15, 0.0, 1.5], "grab": true},
			"super": {"s": 5, "a": 5, "r": 36, "dmg": 350, "hs": 0, "bs": 0, "kb": 0.0, "lv": 4, "box": [-0.2, 2.0, 0.0, 2.8], "mv": [1, 5, 0.08], "grab": true, "catch": true, "hold": 52, "inv": 12},
		},
		"combos": [
			["L", "H", "S"],
			["L", "L", "dH", "jL", "jH", "jS"],
			["L", "H", "fS", "sdash", "S"],
			["L", "L", "H", "super"],
		],
	},
	"wing": {
		"name": "วิงซ์", "tag": "เร็ว บางเบา คอมโบยาว", "hp": 1350, "walk": 0.074, "back": 0.062, "poke": "", "mid": "fS", "anti": "dS", "airdash": 2,
		"super_name": "เผ็ดระดับ 10!!",
		"moves": {
			"L": {"s": 4, "a": 3, "r": 8, "dmg": 27, "hs": 16, "bs": 10, "kb": 0.04, "lv": 1, "box": [0.0, 1.4, 0.6, 1.6], "mv": [1, 5, 0.03]},
			"dL": {"s": 4, "a": 3, "r": 9, "dmg": 27, "hs": 16, "bs": 10, "kb": 0.04, "lv": 1, "box": [0.0, 1.45, 0.0, 0.6], "guard": "low"},
			"H": {"s": 8, "a": 4, "r": 16, "dmg": 62, "hs": 23, "bs": 14, "kb": 0.07, "lv": 2, "box": [0.0, 1.8, 0.5, 1.8], "mv": [2, 8, 0.05]},
			"dH": {"s": 7, "a": 6, "r": 21, "dmg": 62, "hs": 30, "bs": 13, "kb": 0.03, "lv": 2, "box": [-0.1, 1.55, 0.2, 2.6], "mv": [1, 7, 0.06], "launch": 0.21, "launcher": true},
			"S": {"s": 8, "a": 3, "r": 20, "dmg": 22, "hs": 30, "bs": 12, "kb": 0.05, "lv": 3, "box": [0.0, 1.9, 0.2, 1.9], "mv": [2, 26, 0.03], "hits": 5, "gap": 4, "launch": 0.10},
			"fS": {"s": 8, "a": 10, "r": 18, "dmg": 90, "hs": 28, "bs": 15, "kb": 0.14, "lv": 3, "box": [0.0, 1.3, 0.3, 1.6], "mv": [4, 18, 0.21], "launch": 0.12, "wall": true},
			"dS": {"s": 5, "a": 12, "r": 24, "dmg": 85, "hs": 30, "bs": 15, "kb": 0.04, "lv": 3, "box": [-0.4, 1.1, 0.0, 2.2], "mv": [2, 8, 0.05], "launch": 0.18, "rise": 0.18, "inv": 6},
			"jL": {"s": 4, "a": 4, "r": 7, "dmg": 27, "hs": 17, "bs": 10, "kb": 0.03, "lv": 1, "box": [-0.2, 1.4, -0.6, 1.7], "guard": "high"},
			"jH": {"s": 6, "a": 6, "r": 11, "dmg": 62, "hs": 23, "bs": 14, "kb": 0.04, "lv": 2, "box": [-0.2, 1.6, -0.8, 1.8], "guard": "high"},
			"jS": {"s": 6, "a": 14, "r": 14, "dmg": 90, "hs": 25, "bs": 15, "kb": 0.05, "lv": 3, "box": [-0.3, 1.5, -1.1, 1.7], "guard": "high", "slam": true},
			"throw": {"s": 4, "a": 2, "r": 22, "dmg": 110, "hs": 0, "bs": 0, "kb": 0.0, "lv": 0, "box": [0.0, 1.0, 0.0, 1.5], "grab": true},
			"super": {"s": 6, "a": 3, "r": 32, "dmg": 30, "hs": 26, "bs": 14, "kb": 0.02, "lv": 4, "box": [-0.3, 2.1, 0.0, 3.0], "mv": [1, 48, 0.08], "hits": 12, "gap": 4, "launch": 0.18, "wall": true, "inv": 10},
		},
		"combos": [
			["L", "L", "H", "S"],
			["L", "L", "dH", "jL", "jL", "jH", "adash", "jL", "jH", "jS"],
			["L", "L", "H", "S", "sdash", "dH", "jL", "jL", "jH", "adash", "jL", "jL", "jH", "jS"],
			["L", "L", "H", "super"],
		],
	},
	"pop": {
		"name": "ไก่ป๊อบ", "tag": "ตีเบา แต่งัดวนคอมโบได้", "hp": 1420, "walk": 0.068, "back": 0.056, "poke": "", "mid": "fS", "anti": "dS",
		"super_name": "ป๊อบแตกทั้งถ้วย!!",
		"moves": {
			"L": {"s": 4, "a": 3, "r": 8, "dmg": 29, "hs": 17, "bs": 10, "kb": 0.04, "lv": 1, "box": [0.0, 1.4, 0.6, 1.6], "mv": [1, 5, 0.03]},
			"dL": {"s": 4, "a": 3, "r": 9, "dmg": 29, "hs": 17, "bs": 10, "kb": 0.04, "lv": 1, "box": [0.0, 1.45, 0.0, 0.6], "guard": "low"},
			"H": {"s": 8, "a": 4, "r": 16, "dmg": 62, "hs": 24, "bs": 14, "kb": 0.07, "lv": 2, "box": [0.0, 1.75, 0.5, 1.7], "mv": [2, 8, 0.05]},
			"dH": {"s": 7, "a": 6, "r": 21, "dmg": 58, "hs": 30, "bs": 13, "kb": 0.03, "lv": 2, "box": [-0.3, 1.7, 0.0, 1.2], "mv": [1, 7, 0.06], "launch": 0.195, "launcher": true, "scoop": true},
			"S": {"s": 7, "a": 3, "r": 13, "dmg": 18, "hs": 30, "bs": 12, "kb": 0.03, "lv": 3, "box": [-0.2, 1.8, 0.1, 2.0], "mv": [2, 23, 0.04], "hits": 5, "gap": 4, "launch": 0.14},
			"fS": {"s": 9, "a": 12, "r": 18, "dmg": 96, "hs": 28, "bs": 15, "kb": 0.14, "lv": 3, "box": [-0.2, 1.1, 0.0, 1.5], "mv": [5, 21, 0.19], "launch": 0.12, "wall": true},
			"dS": {"s": 7, "a": 7, "r": 22, "dmg": 60, "hs": 30, "bs": 14, "kb": 0.03, "lv": 3, "box": [-0.3, 1.7, 0.0, 1.5], "mv": [1, 8, 0.09], "launch": 0.2, "launcher": true, "scoop": true, "inv": 6},
			"jL": {"s": 4, "a": 4, "r": 7, "dmg": 29, "hs": 17, "bs": 10, "kb": 0.03, "lv": 1, "box": [-0.2, 1.4, -0.6, 1.7], "guard": "high"},
			"jH": {"s": 6, "a": 6, "r": 11, "dmg": 62, "hs": 23, "bs": 14, "kb": 0.04, "lv": 2, "box": [-0.2, 1.6, -0.8, 1.8], "guard": "high", "pop": 0.12},
			"jS": {"s": 5, "a": 3, "r": 10, "dmg": 16, "hs": 25, "bs": 12, "kb": 0.03, "lv": 3, "box": [-0.3, 1.7, -0.9, 1.9], "guard": "high", "mv": [2, 22, 0.03], "hits": 5, "gap": 4, "pop": 0.12},
			"throw": {"s": 4, "a": 2, "r": 22, "dmg": 132, "hs": 0, "bs": 0, "kb": 0.0, "lv": 0, "box": [0.0, 1.0, 0.0, 1.5], "grab": true},
			"super": {"s": 6, "a": 3, "r": 32, "dmg": 30, "hs": 26, "bs": 14, "kb": 0.02, "lv": 4, "box": [-1.2, 2.1, 0.0, 3.0], "mv": [1, 46, 0.07], "hits": 11, "gap": 4, "launch": 0.18, "wall": true, "inv": 10},
		},
		"combos": [
			["L", "L", "H", "S"],
			["L", "L", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS"],
			["L", "L", "H", "S", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS"],
			["L", "L", "H", "super"],
			["L", "L", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS", "dS", "jL", "jL", "jS"],
		],
	},
}

const STEP_TH := {
	"L": "เบา", "dL": "↓เบา", "H": "หนัก", "dH": "↓หนัก", "S": "พิเศษ", "fS": "→พิเศษ", "dS": "↓พิเศษ",
	"jL": "(ลอย) เบา", "jH": "(ลอย) หนัก", "jS": "(ลอย) พิเศษ", "sdash": "ซอสแดช", "adash": "แดชลอย", "super": "ซูเปอร์", "throw": "ทุ่ม",
}
