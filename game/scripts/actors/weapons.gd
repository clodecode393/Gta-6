class_name Weapons
extends RefCounted
const DATA := {
	"fists": {"name": "Кулаки", "dmg": 14.0, "range": 1.8, "rate": 0.5, "melee": true, "price": 0},
	"bat": {"name": "Бита", "dmg": 30.0, "range": 2.2, "rate": 0.7, "melee": true, "price": 300},
	"pistol": {"name": "Пистолет", "dmg": 30.0, "range": 90.0, "rate": 0.3, "mag": 12, "spread": 0.012, "sound": "gun_pistol", "price": 1500, "ammo_price": 60, "ammo_pack": 24},
	"smg": {"name": "Пистолет-пулемёт", "dmg": 18.0, "range": 70.0, "rate": 0.085, "mag": 30, "spread": 0.035, "auto": true, "sound": "gun_smg", "price": 4500, "ammo_price": 120, "ammo_pack": 60},
	"shotgun": {"name": "Дробовик", "dmg": 13.0, "pellets": 8, "range": 35.0, "rate": 0.9, "mag": 6, "spread": 0.07, "sound": "gun_shotgun", "price": 6500, "ammo_price": 100, "ammo_pack": 12},
	"rifle": {"name": "Штурмовая винтовка", "dmg": 34.0, "range": 140.0, "rate": 0.11, "mag": 30, "spread": 0.014, "auto": true, "sound": "gun_rifle", "price": 14000, "ammo_price": 200, "ammo_pack": 60},
}
const ORDER := ["fists", "bat", "pistol", "smg", "shotgun", "rifle"]

static func mesh(id: String) -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.col = Color(0.08, 0.08, 0.09)
	match id:
		"pistol": mb.add_box(Vector3(-0.015, -0.02, -0.17), Vector3(0.015, 0.03, 0.02)); mb.add_box(Vector3(-0.014, -0.1, -0.02), Vector3(0.014, 0.0, 0.02))
		"smg": mb.add_box(Vector3(-0.02, -0.03, -0.3), Vector3(0.02, 0.04, 0.05)); mb.add_box(Vector3(-0.015, -0.16, -0.12), Vector3(0.015, -0.03, -0.08))
		"shotgun": mb.add_box(Vector3(-0.02, -0.02, -0.65), Vector3(0.02, 0.03, 0.1)); mb.col = Color(0.35, 0.22, 0.12); mb.add_box(Vector3(-0.025, -0.06, 0.1), Vector3(0.025, 0.03, 0.35))
		"rifle": mb.add_box(Vector3(-0.02, -0.03, -0.6), Vector3(0.02, 0.05, 0.25)); mb.add_box(Vector3(-0.015, -0.15, -0.2), Vector3(0.015, -0.03, -0.14))
		"bat": mb.col = Color(0.55, 0.38, 0.2); mb.add_cylinder(Vector3(0, 0, 0.05), Vector3(0, 0, -0.75), 0.02, 0.04, 6)
		_: return null
	return mb.commit(null, Mats.get_mat("vcolor"))
