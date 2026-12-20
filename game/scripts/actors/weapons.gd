class_name Weapons
extends RefCounted
const DATA := {
	"fists": {"name": "Кулаки", "dmg": 14.0, "range": 1.8, "rate": 0.5, "melee": true, "price": 0},
	"knife": {"name": "Нож", "dmg": 40.0, "range": 2.0, "rate": 0.45, "melee": true, "price": 200},
	"bat": {"name": "Бита", "dmg": 30.0, "range": 2.2, "rate": 0.7, "melee": true, "price": 300},
	"pistol": {"name": "Пистолет", "dmg": 30.0, "range": 90.0, "rate": 0.3, "mag": 12, "spread": 0.012, "sound": "gun_pistol", "price": 1500, "ammo_price": 60, "ammo_pack": 24},
	"revolver": {"name": "Револьвер", "dmg": 62.0, "range": 110.0, "rate": 0.6, "mag": 6, "spread": 0.007, "sound": "gun_pistol", "pitch": 0.78, "price": 3500, "ammo_price": 80, "ammo_pack": 18},
	"smg": {"name": "Пистолет-пулемёт", "dmg": 18.0, "range": 70.0, "rate": 0.085, "mag": 30, "spread": 0.035, "auto": true, "sound": "gun_smg", "price": 4500, "ammo_price": 120, "ammo_pack": 60},
	"shotgun": {"name": "Дробовик", "dmg": 13.0, "pellets": 8, "range": 35.0, "rate": 0.9, "mag": 6, "spread": 0.07, "sound": "gun_shotgun", "price": 6500, "ammo_price": 100, "ammo_pack": 12},
	"rifle": {"name": "Штурмовая винтовка", "dmg": 34.0, "range": 140.0, "rate": 0.11, "mag": 30, "spread": 0.014, "auto": true, "sound": "gun_rifle", "price": 14000, "ammo_price": 200, "ammo_pack": 60},
	"lmg": {"name": "Пулемёт", "dmg": 30.0, "range": 160.0, "rate": 0.085, "mag": 100, "spread": 0.024, "auto": true, "sound": "gun_rifle", "pitch": 0.85, "price": 28000, "ammo_price": 400, "ammo_pack": 100},
	"sniper": {"name": "Снайперская винтовка", "dmg": 160.0, "range": 500.0, "rate": 1.3, "mag": 5, "spread": 0.0015, "sound": "gun_rifle", "pitch": 0.65, "scope": true, "price": 22000, "ammo_price": 300, "ammo_pack": 10},
	"minigun": {"name": "Миниган", "dmg": 22.0, "range": 130.0, "rate": 0.04, "mag": 500, "spread": 0.03, "auto": true, "spin": 0.5, "sound": "gun_minigun", "price": 75000, "ammo_price": 900, "ammo_pack": 500, "heavy": true},
	"rpg": {"name": "РПГ (ракетница)", "proj": "rocket", "rate": 1.4, "mag": 1, "reload": 2.2, "sound": "rocket_launch", "price": 35000, "ammo_price": 1200, "ammo_pack": 3, "heavy": true, "lock": true},
	"glauncher": {"name": "Гранатомёт", "proj": "grenade_l", "rate": 0.6, "mag": 6, "reload": 2.5, "sound": "grenade_launch", "price": 28000, "ammo_price": 800, "ammo_pack": 6, "heavy": true},
	"grenade": {"name": "Граната", "proj": "grenade", "throw": true, "rate": 0.9, "price": 600, "ammo_price": 300, "ammo_pack": 3},
	"molotov": {"name": "Коктейль Молотова", "proj": "molotov", "throw": true, "rate": 0.9, "price": 300, "ammo_price": 150, "ammo_pack": 3},
	"smoke": {"name": "Дымовая граната", "proj": "smoke", "throw": true, "rate": 0.9, "price": 200, "ammo_price": 100, "ammo_pack": 3},
	"flash": {"name": "Светошумовая граната", "proj": "flash", "throw": true, "rate": 0.9, "price": 250, "ammo_price": 120, "ammo_pack": 3},
	"c4": {"name": "Мина C4 (подрыв кнопкой)", "proj": "c4", "throw": true, "rate": 0.6, "price": 2000, "ammo_price": 500, "ammo_pack": 3},
	"mine": {"name": "Мина-ловушка", "proj": "mine", "place": true, "rate": 0.8, "price": 1500, "ammo_price": 450, "ammo_pack": 3},
}
# the original six first (shop list and weapon wheel stay as players know them), then the new arsenal
const ORDER := ["fists", "bat", "pistol", "smg", "shotgun", "rifle", "knife", "revolver", "lmg", "sniper", "minigun", "rpg", "glauncher",
	"grenade", "molotov", "smoke", "flash", "c4", "mine"]

## thrown or placed items: counted, no magazine
static func is_item(id: String) -> bool:
	return DATA.has(id) and (DATA[id].has("throw") or DATA[id].has("place"))

static func mesh(id: String) -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.col = Color(0.08, 0.08, 0.09)
	match id:
		"pistol": mb.add_box(Vector3(-0.015, -0.02, -0.17), Vector3(0.015, 0.03, 0.02)); mb.add_box(Vector3(-0.014, -0.1, -0.02), Vector3(0.014, 0.0, 0.02))
		"smg": mb.add_box(Vector3(-0.02, -0.03, -0.3), Vector3(0.02, 0.04, 0.05)); mb.add_box(Vector3(-0.015, -0.16, -0.12), Vector3(0.015, -0.03, -0.08))
		"shotgun": mb.add_box(Vector3(-0.02, -0.02, -0.65), Vector3(0.02, 0.03, 0.1)); mb.col = Color(0.35, 0.22, 0.12); mb.add_box(Vector3(-0.025, -0.06, 0.1), Vector3(0.025, 0.03, 0.35))
		"rifle": mb.add_box(Vector3(-0.02, -0.03, -0.6), Vector3(0.02, 0.05, 0.25)); mb.add_box(Vector3(-0.015, -0.15, -0.2), Vector3(0.015, -0.03, -0.14))
		"bat": mb.col = Color(0.55, 0.38, 0.2); mb.add_cylinder(Vector3(0, 0, 0.05), Vector3(0, 0, -0.75), 0.02, 0.04, 6)
		"knife":
			mb.col = Color(0.15, 0.12, 0.1); mb.add_box(Vector3(-0.012, -0.015, -0.02), Vector3(0.012, 0.015, 0.09))
			mb.col = Color(0.8, 0.82, 0.85); mb.add_box(Vector3(-0.004, -0.012, -0.2), Vector3(0.004, 0.018, -0.02))
		"revolver":
			mb.add_cylinder(Vector3(0, 0.012, -0.03), Vector3(0, 0.012, -0.24), 0.011, 0.011, 6)
			mb.add_cylinder(Vector3(0, 0.0, 0.01), Vector3(0, 0.0, -0.05), 0.024, 0.024, 6)
			mb.col = Color(0.35, 0.22, 0.12); mb.add_box(Vector3(-0.014, -0.11, 0.0), Vector3(0.014, 0.0, 0.035))
		"lmg":
			mb.add_box(Vector3(-0.025, -0.035, -0.75), Vector3(0.025, 0.06, 0.25))
			mb.add_box(Vector3(-0.05, -0.12, -0.25), Vector3(0.05, -0.035, -0.1))
			mb.add_box(Vector3(-0.004, -0.2, -0.62), Vector3(0.004, -0.03, -0.6))
		"sniper":
			mb.add_box(Vector3(-0.018, -0.03, -0.95), Vector3(0.018, 0.035, 0.25))
			mb.add_cylinder(Vector3(0, 0.075, -0.18), Vector3(0, 0.075, 0.08), 0.025, 0.025, 8)
			mb.col = Color(0.3, 0.27, 0.2); mb.add_box(Vector3(-0.025, -0.08, 0.02), Vector3(0.025, 0.03, 0.32))
		"minigun":
			mb.col = Color(0.2, 0.2, 0.22)
			for k in 6:
				var a := k * TAU / 6.0
				mb.add_cylinder(Vector3(cos(a) * 0.045, sin(a) * 0.045, -0.05), Vector3(cos(a) * 0.045, sin(a) * 0.045, -0.75), 0.014, 0.014, 5, false)
			mb.add_cylinder(Vector3(0, 0, 0.25), Vector3(0, 0, -0.05), 0.09, 0.08, 8)
			mb.add_box(Vector3(-0.02, -0.18, 0.0), Vector3(0.02, -0.06, 0.06))
		"rpg":
			mb.col = Color(0.22, 0.26, 0.18)
			mb.add_cylinder(Vector3(0, 0.05, 0.45), Vector3(0, 0.05, -0.5), 0.045, 0.045, 8)
			mb.col = Color(0.3, 0.33, 0.25)
			mb.add_cylinder(Vector3(0, 0.05, -0.5), Vector3(0, 0.05, -0.72), 0.06, 0.09, 8)
			mb.col = Color(0.08, 0.08, 0.09)
			mb.add_box(Vector3(-0.015, -0.12, -0.05), Vector3(0.015, 0.02, 0.01))
		"glauncher":
			mb.add_cylinder(Vector3(0, 0.03, -0.1), Vector3(0, 0.03, -0.45), 0.032, 0.032, 8)
			mb.add_cylinder(Vector3(0, 0.0, 0.06), Vector3(0, 0.0, -0.12), 0.075, 0.075, 8)
			mb.col = Color(0.3, 0.27, 0.2); mb.add_box(Vector3(-0.022, -0.1, 0.06), Vector3(0.022, 0.03, 0.3))
		"grenade":
			mb.col = Color(0.25, 0.3, 0.18); mb.add_sphere(Vector3.ZERO, Vector3(0.045, 0.055, 0.045), 8, 5)
			mb.col = Color(0.5, 0.5, 0.5); mb.add_box(Vector3(-0.01, 0.05, -0.01), Vector3(0.01, 0.08, 0.01))
		"molotov":
			mb.col = Color(0.35, 0.5, 0.25); mb.add_cylinder(Vector3(0, -0.06, 0), Vector3(0, 0.08, 0), 0.04, 0.035, 8)
			mb.add_cylinder(Vector3(0, 0.08, 0), Vector3(0, 0.15, 0), 0.015, 0.013, 6)
			mb.col = Color(0.9, 0.85, 0.7); mb.add_box(Vector3(-0.012, 0.15, -0.012), Vector3(0.012, 0.2, 0.012))
		"smoke", "flash":
			mb.col = Color(0.35, 0.37, 0.4) if id == "smoke" else Color(0.2, 0.22, 0.25)
			mb.add_cylinder(Vector3(0, -0.06, 0), Vector3(0, 0.06, 0), 0.032, 0.032, 8)
			mb.col = Color(0.75, 0.75, 0.7); mb.add_box(Vector3(-0.01, 0.06, -0.01), Vector3(0.01, 0.09, 0.01))
		"c4":
			mb.col = Color(0.72, 0.68, 0.55); mb.add_box(Vector3(-0.06, -0.02, -0.09), Vector3(0.06, 0.03, 0.09))
			mb.col = Color(0.1, 0.1, 0.1); mb.add_box(Vector3(-0.03, 0.03, -0.03), Vector3(0.03, 0.045, 0.03))
		"mine":
			mb.col = Color(0.25, 0.3, 0.2); mb.add_cylinder(Vector3(0, -0.02, 0), Vector3(0, 0.03, 0), 0.1, 0.09, 10)
		_: return null
	return mb.commit(null, Mats.get_mat("vcolor"))
