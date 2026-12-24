class_name VehicleCatalog
extends RefCounted
## All vehicle models: handling specs + procedural geometry.

const MODELS := {
	# --- cars ---
	"bee": {"name": "Пчёлка", "kind": "car", "cls": "compact", "price": 12000, "mass": 950.0, "power": 5200.0, "top": 155.0, "grip": 1.35,
		"drive": "fwd", "len": 3.7, "wid": 1.7, "hgt": 1.45, "wr": 0.3, "style": "hatch", "sound": "engine_car", "seats": 4},
	"mirado": {"name": "Мирадо Седан", "kind": "car", "cls": "sedan", "price": 22000, "mass": 1350.0, "power": 7200.0, "top": 185.0, "grip": 1.4,
		"drive": "fwd", "len": 4.7, "wid": 1.85, "hgt": 1.45, "wr": 0.33, "style": "sedan", "sound": "engine_car", "seats": 4},
	"kronos": {"name": "Кронос Люкс", "kind": "car", "cls": "sedan", "price": 68000, "mass": 1650.0, "power": 10500.0, "top": 235.0, "grip": 1.5,
		"drive": "awd", "len": 5.0, "wid": 1.92, "hgt": 1.48, "wr": 0.35, "style": "sedan", "sound": "engine_sport", "seats": 4},
	"grizzly": {"name": "Гризли SUV", "kind": "car", "cls": "suv", "price": 48000, "mass": 2100.0, "power": 11000.0, "top": 195.0, "grip": 1.35,
		"drive": "awd", "len": 4.9, "wid": 2.0, "hgt": 1.8, "wr": 0.4, "style": "suv", "sound": "engine_car", "seats": 4, "susp": 0.24},
	"ranger": {"name": "Рейнджер 4x4", "kind": "car", "cls": "offroad", "price": 39000, "mass": 1900.0, "power": 9500.0, "top": 170.0, "grip": 1.5,
		"drive": "awd", "len": 4.4, "wid": 1.95, "hgt": 1.9, "wr": 0.45, "style": "suv", "sound": "engine_truck", "seats": 4, "susp": 0.32},
	"farmer": {"name": "Фермер Пикап", "kind": "car", "cls": "pickup", "price": 28000, "mass": 1900.0, "power": 8800.0, "top": 175.0, "grip": 1.35,
		"drive": "rwd", "len": 5.2, "wid": 1.95, "hgt": 1.75, "wr": 0.4, "style": "pickup", "sound": "engine_truck", "seats": 2, "susp": 0.25},
	"bison": {"name": "Буйвол", "kind": "car", "cls": "muscle", "price": 54000, "mass": 1600.0, "power": 12500.0, "top": 225.0, "grip": 1.3,
		"drive": "rwd", "len": 4.8, "wid": 1.9, "hgt": 1.32, "wr": 0.35, "style": "coupe", "sound": "engine_sport", "seats": 2},
	"vesper": {"name": "Веспер GT", "kind": "car", "cls": "sport", "price": 115000, "mass": 1400.0, "power": 14000.0, "top": 265.0, "grip": 1.75,
		"drive": "rwd", "len": 4.5, "wid": 1.9, "hgt": 1.25, "wr": 0.34, "style": "sport", "sound": "engine_sport", "seats": 2, "downforce": 1.2},
	"strela": {"name": "Стрела R", "kind": "car", "cls": "sport", "price": 89000, "mass": 1300.0, "power": 12000.0, "top": 250.0, "grip": 1.7,
		"drive": "awd", "len": 4.3, "wid": 1.85, "hgt": 1.28, "wr": 0.33, "style": "sport", "sound": "engine_sport", "seats": 2, "downforce": 1.0},
	"phantom": {"name": "Фантом X", "kind": "car", "cls": "super", "price": 420000, "mass": 1450.0, "power": 19500.0, "top": 330.0, "grip": 2.0,
		"drive": "awd", "len": 4.6, "wid": 2.0, "hgt": 1.12, "wr": 0.35, "style": "super", "sound": "engine_super", "seats": 2, "downforce": 2.0},
	"volt": {"name": "Вольт RS (электро)", "kind": "car", "cls": "super", "price": 260000, "mass": 1900.0, "power": 18000.0, "top": 300.0, "grip": 1.9,
		"drive": "awd", "len": 4.8, "wid": 1.98, "hgt": 1.2, "wr": 0.36, "style": "super", "sound": "engine_car", "seats": 2, "downforce": 1.6},
	"courier": {"name": "Курьер (фургон)", "kind": "car", "cls": "van", "price": 26000, "mass": 2300.0, "power": 8200.0, "top": 150.0, "grip": 1.2,
		"drive": "rwd", "len": 5.3, "wid": 2.0, "hgt": 2.3, "wr": 0.36, "style": "van", "sound": "engine_truck", "seats": 2},
	"hauler": {"name": "Тягач (грузовик)", "kind": "car", "cls": "truck", "price": 70000, "mass": 7000.0, "power": 26000.0, "top": 120.0, "grip": 1.1,
		"drive": "rwd", "len": 8.5, "wid": 2.5, "hgt": 3.4, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.25},
	"frost": {"name": "Рефрижератор", "kind": "car", "cls": "truck", "price": 132000, "mass": 7600.0, "power": 27000.0, "top": 118.0, "grip": 1.1,
		"drive": "rwd", "len": 8.7, "wid": 2.5, "hgt": 3.4, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.25, "bed": "cool"},
	"flatbed": {"name": "Бортовой грузовик", "kind": "car", "cls": "truck", "price": 124000, "mass": 8200.0, "power": 30000.0, "top": 112.0, "grip": 1.1,
		"drive": "rwd", "len": 9.6, "wid": 2.5, "hgt": 3.3, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.25, "bed": "flat"},
	"tanker": {"name": "Бензовоз", "kind": "car", "cls": "truck", "price": 168000, "mass": 10500.0, "power": 34000.0, "top": 108.0, "grip": 1.1,
		"drive": "rwd", "len": 9.8, "wid": 2.5, "hgt": 3.3, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "tank"},
	"longhaul": {"name": "Магистральный грузовик", "kind": "car", "cls": "truck", "price": 214000, "mass": 12500.0, "power": 41000.0, "top": 115.0, "grip": 1.1,
		"drive": "rwd", "len": 11.8, "wid": 2.55, "hgt": 3.5, "wr": 0.52, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "long"},
	"bus": {"name": "Городской автобус", "kind": "car", "cls": "bus", "price": 90000, "mass": 11000.0, "power": 34000.0, "top": 105.0, "grip": 1.1,
		"drive": "rwd", "len": 12.0, "wid": 2.55, "hgt": 3.1, "wr": 0.5, "style": "bus", "sound": "engine_truck", "seats": 2, "susp": 0.22},
	"ebus": {"name": "Электробус «Волна»", "kind": "car", "cls": "bus", "price": 290000, "mass": 12500.0, "power": 38000.0, "top": 95.0, "grip": 1.1, "ev": true,
		"drive": "rwd", "len": 12.0, "wid": 2.55, "hgt": 3.15, "wr": 0.48, "style": "bus", "sound": "engine_car", "seats": 2, "susp": 0.22},
	"ebus_l": {"name": "Электробус «Волна XL»", "kind": "car", "cls": "bus", "price": 430000, "mass": 15500.0, "power": 44000.0, "top": 90.0, "grip": 1.1, "ev": true,
		"drive": "rwd", "len": 14.8, "wid": 2.55, "hgt": 3.15, "wr": 0.48, "style": "bus", "sound": "engine_car", "seats": 2, "susp": 0.22},
	"eshuttle": {"name": "Электробус «Искра»", "kind": "car", "cls": "bus", "price": 86000, "mass": 3900.0, "power": 13000.0, "top": 110.0, "grip": 1.2, "ev": true,
		"drive": "rwd", "len": 7.2, "wid": 2.2, "hgt": 2.85, "wr": 0.38, "style": "bus", "sound": "engine_car", "seats": 2, "susp": 0.2},
	"taxi": {"name": "Такси", "kind": "car", "cls": "sedan", "price": 20000, "mass": 1400.0, "power": 7200.0, "top": 180.0, "grip": 1.4,
		"drive": "fwd", "len": 4.8, "wid": 1.85, "hgt": 1.48, "wr": 0.33, "style": "sedan", "sound": "engine_car", "seats": 4, "livery": "taxi"},
	"police": {"name": "Полиция", "kind": "car", "cls": "emergency", "price": 0, "mass": 1650.0, "power": 13000.0, "top": 240.0, "grip": 1.65,
		"drive": "awd", "len": 4.9, "wid": 1.9, "hgt": 1.5, "wr": 0.34, "style": "sedan", "sound": "engine_sport", "seats": 4, "livery": "police", "siren": true},
	"police_suv": {"name": "Полиция SUV", "kind": "car", "cls": "emergency", "price": 0, "mass": 2100.0, "power": 13500.0, "top": 210.0, "grip": 1.5,
		"drive": "awd", "len": 4.95, "wid": 2.0, "hgt": 1.8, "wr": 0.4, "style": "suv", "sound": "engine_truck", "seats": 4, "livery": "police", "siren": true, "susp": 0.24},
	"swat": {"name": "Спецназ", "kind": "car", "cls": "emergency", "price": 0, "mass": 4500.0, "power": 22000.0, "top": 170.0, "grip": 1.3,
		"drive": "awd", "len": 6.0, "wid": 2.3, "hgt": 2.5, "wr": 0.48, "style": "van", "sound": "engine_truck", "seats": 4, "livery": "swat", "siren": true, "armor": 2.5},
	"ambulance": {"name": "Скорая помощь", "kind": "car", "cls": "emergency", "price": 0, "mass": 3200.0, "power": 13000.0, "top": 170.0, "grip": 1.3,
		"drive": "rwd", "len": 6.0, "wid": 2.2, "hgt": 2.6, "wr": 0.42, "style": "van", "sound": "engine_truck", "seats": 2, "livery": "ambulance", "siren": true},
	"tow": {"name": "Эвакуатор", "kind": "car", "cls": "truck", "price": 0, "mass": 5200.0, "power": 21000.0, "top": 135.0, "grip": 1.2,
		"drive": "rwd", "len": 7.4, "wid": 2.4, "hgt": 2.9, "wr": 0.46, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "tow"},
	"garbage": {"name": "Мусоровоз", "kind": "car", "cls": "truck", "price": 0, "mass": 9000.0, "power": 27000.0, "top": 105.0, "grip": 1.1,
		"drive": "rwd", "len": 8.6, "wid": 2.5, "hgt": 3.5, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "garbage"},
	"armored": {"name": "Бронированный внедорожник", "kind": "car", "cls": "suv", "price": 0, "mass": 3500.0, "power": 16000.0, "top": 185.0, "grip": 1.4,
		"drive": "awd", "len": 5.2, "wid": 2.1, "hgt": 1.9, "wr": 0.42, "style": "suv", "sound": "engine_truck", "seats": 4, "armor": 3.0, "susp": 0.24},
	# --- rescue and special machines (each with its own rig and function: scripts/rescue) ---
	"fire": {"name": "Пожарная автоцистерна", "kind": "car", "cls": "truck", "price": 310000, "mass": 10500.0, "power": 52000.0, "top": 128.0, "grip": 1.35, "siren": true, "func": "water", "paint": "c1121f",
		"drive": "awd", "len": 8.4, "wid": 2.5, "hgt": 3.1, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "fire"},
	"ladder": {"name": "Пожарная автолестница", "kind": "car", "cls": "truck", "price": 480000, "mass": 12800.0, "power": 58000.0, "top": 116.0, "grip": 1.3, "siren": true, "func": "ladder", "paint": "c1121f",
		"drive": "awd", "len": 10.4, "wid": 2.5, "hgt": 2.9, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "ladder"},
	"rescuer": {"name": "Аварийно-спасательная машина", "kind": "car", "cls": "truck", "price": 260000, "mass": 7600.0, "power": 43000.0, "top": 138.0, "grip": 1.4, "siren": true, "func": "winch", "paint": "f4f5f2",
		"drive": "awd", "len": 7.4, "wid": 2.45, "hgt": 3.0, "wr": 0.48, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "rescue"},
	"sweeper": {"name": "Подметально-уборочная машина", "kind": "car", "cls": "truck", "price": 118000, "mass": 5800.0, "power": 19000.0, "top": 78.0, "grip": 1.3, "func": "sweep", "paint": "e8a317",
		"drive": "awd", "len": 6.4, "wid": 2.3, "hgt": 2.7, "wr": 0.42, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.22, "bed": "sweep"},
	"dump": {"name": "Самосвал", "kind": "car", "cls": "truck", "price": 176000, "mass": 11500.0, "power": 39000.0, "top": 104.0, "grip": 1.15, "func": "dump", "paint": "e8a317",
		"drive": "awd", "len": 8.8, "wid": 2.55, "hgt": 3.2, "wr": 0.54, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.26, "bed": "dump"},
	"mixer": {"name": "Бетономешалка", "kind": "car", "cls": "truck", "price": 192000, "mass": 12200.0, "power": 38000.0, "top": 98.0, "grip": 1.15, "func": "mix", "paint": "f4f5f2",
		"drive": "awd", "len": 9.0, "wid": 2.5, "hgt": 3.2, "wr": 0.52, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "mixer"},
	"crane": {"name": "Автокран", "kind": "car", "cls": "truck", "price": 390000, "mass": 14500.0, "power": 42000.0, "top": 88.0, "grip": 1.2, "func": "crane", "paint": "f2b705",
		"drive": "awd", "len": 10.6, "wid": 2.6, "hgt": 3.0, "wr": 0.54, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.22, "bed": "crane"},
	"loader": {"name": "Фронтальный погрузчик", "kind": "car", "cls": "truck", "price": 158000, "mass": 9800.0, "power": 30000.0, "top": 46.0, "grip": 1.3, "func": "load", "paint": "f2b705",
		"drive": "awd", "len": 6.2, "wid": 2.6, "hgt": 3.2, "wr": 0.72, "style": "truck", "sound": "engine_truck", "seats": 1, "susp": 0.2, "bed": "loader"},
	"digger": {"name": "Экскаватор", "kind": "car", "cls": "truck", "price": 224000, "mass": 12500.0, "power": 30000.0, "top": 38.0, "grip": 1.3, "func": "dig", "paint": "f2b705",
		"drive": "awd", "len": 6.0, "wid": 2.6, "hgt": 3.1, "wr": 0.62, "style": "truck", "sound": "engine_truck", "seats": 1, "susp": 0.2, "bed": "digger"},
	# --- two wheelers ---
	"skat": {"name": "Скат 600", "kind": "bike", "cls": "moto", "price": 18000, "mass": 220.0, "power": 4200.0, "top": 230.0, "grip": 1.6,
		"drive": "rwd", "len": 2.1, "wid": 0.7, "hgt": 1.1, "wr": 0.32, "style": "moto", "sound": "engine_moto", "seats": 1},
	"chopper": {"name": "Чоппер", "kind": "bike", "cls": "moto", "price": 24000, "mass": 300.0, "power": 4300.0, "top": 185.0, "grip": 1.4,
		"drive": "rwd", "len": 2.4, "wid": 0.8, "hgt": 1.1, "wr": 0.34, "style": "chopper", "sound": "engine_moto", "seats": 1},
	"bmx": {"name": "Велосипед", "kind": "bike", "cls": "bicycle", "price": 600, "mass": 90.0, "power": 700.0, "top": 40.0, "grip": 1.4,
		"drive": "rwd", "len": 1.7, "wid": 0.6, "hgt": 1.0, "wr": 0.33, "style": "bicycle", "sound": "bicycle", "seats": 1},
	# --- water ---
	"mako": {"name": "Катер «Мако»", "kind": "boat", "cls": "boat", "price": 65000, "mass": 1400.0, "power": 16000.0, "top": 95.0,
		"len": 7.0, "wid": 2.5, "hgt": 1.4, "style": "boat", "sound": "engine_boat", "seats": 2},
	"jetski": {"name": "Гидроцикл", "kind": "boat", "cls": "boat", "price": 15000, "mass": 350.0, "power": 6000.0, "top": 85.0,
		"len": 3.0, "wid": 1.2, "hgt": 1.0, "style": "jetski", "sound": "engine_moto", "seats": 1},
	"police_boat": {"name": "Полицейский катер", "kind": "boat", "cls": "boat", "price": 0, "mass": 1800.0, "power": 19000.0, "top": 100.0,
		"len": 8.0, "wid": 2.7, "hgt": 1.6, "style": "boat", "sound": "engine_boat", "seats": 2, "livery": "police", "siren": true},
	# --- air ---
	"kolibri": {"name": "Вертолёт «Колибри»", "kind": "heli", "cls": "heli", "price": 380000, "mass": 1500.0, "power": 1.0, "top": 260.0,
		"len": 9.0, "wid": 1.9, "hgt": 3.2, "style": "heli", "sound": "engine_heli", "seats": 4, "heli": {"w": 0.92, "h": 0.86, "l": 1.75, "y": 1.35, "boom": 4.9, "r": 5.0, "n": 2, "mast": 0.7}},
	"police_heli": {"name": "Полицейский вертолёт", "kind": "heli", "cls": "heli", "price": 0, "mass": 1600.0, "power": 1.0, "top": 260.0,
		"len": 9.5, "wid": 2.3, "hgt": 2.9, "style": "heli", "sound": "engine_heli", "seats": 5, "livery": "police", "heli": {"w": 1.05, "h": 0.98, "l": 2.1, "y": 1.5, "boom": 5.0, "r": 5.3, "n": 4, "mast": 0.35, "eng": true}},
	# (body: half width, half height, half length of the cabin, its middle height; boom: length, rotor radius, blades)
	"h145": {"name": "Airbus H145", "kind": "heli", "cls": "heli", "price": 980000, "mass": 3600.0, "power": 1.0, "top": 268.0,
		"len": 11.7, "wid": 2.4, "hgt": 3.9, "style": "heli", "sound": "engine_heli", "seats": 9, "heli": {"w": 1.2, "h": 1.15, "l": 2.7, "y": 1.75, "boom": 5.2, "r": 5.5, "n": 5, "mast": 0.3, "eng": true, "fan": true}},
	"aw139": {"name": "Leonardo AW139", "kind": "heli", "cls": "heli", "price": 1650000, "mass": 6400.0, "power": 1.0, "top": 306.0,
		"len": 13.8, "wid": 2.9, "hgt": 4.4, "style": "heli", "sound": "engine_heli", "seats": 14, "heli": {"w": 1.45, "h": 1.25, "l": 3.7, "y": 1.95, "boom": 6.4, "r": 6.9, "n": 5, "mast": 0.35, "eng": true, "wheels": true}},
	"albatros": {"name": "Самолёт «Альбатрос»", "kind": "plane", "cls": "plane", "price": 650000, "mass": 1100.0, "power": 9500.0, "top": 320.0,
		"len": 9.0, "wid": 11.0, "hgt": 2.8, "style": "plane", "sound": "engine_plane", "seats": 2},
}
const PALETTE := [Color(0.75, 0.08, 0.08), Color(0.05, 0.05, 0.06), Color(0.92, 0.92, 0.94), Color(0.55, 0.57, 0.6), Color(0.1, 0.22, 0.55),
	Color(0.08, 0.35, 0.18), Color(0.9, 0.55, 0.1), Color(0.95, 0.8, 0.15), Color(0.35, 0.1, 0.35), Color(0.15, 0.4, 0.6), Color(0.45, 0.3, 0.2), Color(0.6, 0.62, 0.65)]
## everyday traffic: popular real models (weights by repetition); rich districts add premium & exotic cars
const TRAFFIC_COMMON := ["mirado", "mirado", "bee", "bee", "taxi", "courier", "farmer", "grizzly", "toyota_corolla", "toyota_corolla",
	"toyota_rav4", "honda_civic", "honda_civic", "honda_crv", "honda_accord", "vw_passat", "vw_tiguan", "nissan_qashqai", "mazda_3", "mazda_cx5",
	"subaru_impreza", "subaru_forester", "ford_explorer", "ford_mustang", "chevy_malibu", "chevy_tahoe", "chevy_silverado", "hyundai_elantra",
	"hyundai_tucson", "kia_rio", "kia_sportage", "kia_sorento", "skoda_octavia", "skoda_kodiaq", "skoda_fabia", "renault_clio", "renault_captur",
	"peugeot_208", "peugeot_308", "peugeot_3008", "opel_corsa", "opel_astra", "opel_mokka", "tesla_m3", "tesla_my", "vw_id4", "toyota_prius",
	"volvo_xc60", "bmw_330i", "mb_c300", "audi_a4", "dodge_durango", "ranger", "bison", "nissan_leaf", "hyundai_ioniq5", "toyota_hilux"]
const TRAFFIC_RICH := ["kronos", "vesper", "strela", "grizzly", "volt", "bmw_m5", "bmw_x5", "bmw_m4", "mb_e350", "mb_g63", "mb_amg_gt",
	"audi_rs6", "audi_rs7", "audi_q7", "audi_etron_gt", "porsche_911", "porsche_cayenne", "porsche_panamera", "porsche_taycan", "tesla_mx",
	"bentley_conti", "bentley_bentayga", "rr_ghost", "rr_cullinan", "maserati_ghibli", "maserati_levante", "aston_db12", "lambo_urus",
	"ferrari_roma", "volvo_xc90", "mb_sl63", "toyota_supra", "chevy_corvette", "lambo_huracan", "ferrari_f8", "mclaren_720s", "phantom"]
const TRAFFIC_POOR := ["bee", "mirado", "farmer", "courier", "bee", "bison", "chopper", "kia_rio", "skoda_fabia", "opel_corsa", "peugeot_208",
	"renault_clio", "toyota_corolla", "nissan_370z", "mazda_mx5", "subaru_wrx", "ford_focus_rs", "toyota_hilux", "chevy_silverado", "renault_kangoo"]

const CAB := 2.35                # the cab of an open lorry, metres
static var _cache := {}

## fuel tank volume in litres (0 = no fuel: bicycles, boats and aircraft are not refuelled at pumps)
const TANK_BY_CLASS := {"compact": 40.0, "sedan": 55.0, "suv": 75.0, "offroad": 70.0, "pickup": 80.0, "muscle": 65.0,
	"sport": 60.0, "super": 70.0, "van": 80.0, "truck": 300.0, "bus": 250.0, "emergency": 75.0, "moto": 15.0}

static func tank_of(id: String) -> float:
	var s := spec(id)
	if s.has("tank"):
		return float(s["tank"])
	if String(s.get("kind", "")) not in ["car", "bike"]:
		return 0.0
	return float(TANK_BY_CLASS.get(String(s.get("cls", "")), 0.0))

static var _all := {}

## every vehicle model: the base MODELS with real makes/models applied (RealCars)
static func all() -> Dictionary:
	if _all.is_empty():
		_all = MODELS.duplicate(true)
		RealCars.apply(_all)
	return _all

static func spec(id: String) -> Dictionary:
	var a := all()
	return a.get(id, a["mirado"])

## the models every copy of this version has (without the ones the player made)
static func base_ids() -> Array:
	return all().keys().filter(func(id: String) -> bool: return not (_all[id] as Dictionary).has("own"))

static func ids() -> Array:
	return all().keys()

## the player's own models live in the same catalogue (AutoBrand)
static func put(id: String, s: Dictionary) -> void:
	all()[id] = s
	_cache.erase("m_" + id)

static func drop_own() -> void:
	for id in all().keys():
		if (_all[id] as Dictionary).has("own"):
			_all.erase(id)
			_cache.erase("m_" + String(id))

## signature colours of the brand most of the time, otherwise the general palette
static func pick_color(id: String, rng: RandomNumberGenerator) -> Color:
	var s := spec(id)
	if s.has("paint"):
		return Color(String(s["paint"]))
	var cols: Array = RealCars.BRAND_COLORS.get(String(s.get("brand", "")), [])
	if String(s.get("body", "")) == "cyber":
		return Color(0.72, 0.73, 0.75)
	if not cols.is_empty() and rng.randf() < 0.75:
		return cols[rng.randi() % cols.size()]
	return PALETTE[rng.randi() % PALETTE.size()]

static func second_color(id: String) -> Color:
	return Color(String(spec(id)["atl"]["c2"])) if spec(id).has("atl") else Color(0.9, 0.9, 0.9)

static func paint_mat() -> ShaderMaterial:
	if not _cache.has("paint"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vehicle_paint.gdshader")
		m.set_shader_parameter("noise_tex", Mats.tex("noise"))
		_cache["paint"] = m
	return _cache["paint"]

## the player's own car seen from the driver's seat: both faces drawn, the inner side shaded as the
## dark cabin trim (roof liner, pillars, door cards) — otherwise the first-person view showed no car at all
static func paint_mat_inside() -> ShaderMaterial:
	if not _cache.has("paint_in"):
		var code: String = (load("res://shaders/vehicle_paint.gdshader") as Shader).code
		code = code.replace("render_mode diffuse_lambert, specular_schlick_ggx;", "render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;")
		code = code.replace("\tALBEDO = c;", "\tif (!FRONT_FACING) { c = vec3(0.07, 0.065, 0.06); rough = 0.85; metal = 0.0; NORMAL = -NORMAL; }\n\tALBEDO = c;")
		code = code.replace("CLEARCOAT = part == 0 &&", "CLEARCOAT = part == 0 && FRONT_FACING &&")
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise_tex", Mats.tex("noise"))
		_cache["paint_in"] = m
	return _cache["paint_in"]

static func glass_mat_inside() -> StandardMaterial3D:
	if not _cache.has("glass_in"):
		var m := glass_mat().duplicate() as StandardMaterial3D
		m.albedo_color = Color(0.06, 0.08, 0.1, 0.12)   # see out of the windscreen
		m.metallic = 0.3
		_cache["glass_in"] = m
	return _cache["glass_in"]

static func lights_mat() -> ShaderMaterial:
	if not _cache.has("lights"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vehicle_lights.gdshader")
		_cache["lights"] = m
	return _cache["lights"]

## tinted windows: 1 light, 2 dark, 3 mirror
static func glass_mat_tint(level: int) -> StandardMaterial3D:
	var k := "glass_t%d" % level
	if not _cache.has(k):
		var m := glass_mat().duplicate() as StandardMaterial3D
		m.albedo_color = [Color(0.05, 0.06, 0.08, 0.9), Color(0.015, 0.017, 0.02, 0.97), Color(0.45, 0.5, 0.58, 0.97)][clampi(level, 1, 3) - 1]
		m.metallic = 1.0 if level == 3 else 0.6
		_cache[k] = m
	return _cache[k]

static func glass_mat() -> StandardMaterial3D:
	if not _cache.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.06, 0.08, 0.1, 0.82)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.9
		m.roughness = 0.04
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cache["glass"] = m
	return _cache["glass"]

## Returns {body: ArrayMesh (paint+glass+lights surfaces), wheel: ArrayMesh, wheels: [[pos, steer, drive, radius]], seat: Vector3, extra:{}}
static func build(id: String) -> Dictionary:
	if _cache.has("m_" + id):
		return _cache["m_" + id]
	var res := body_of(spec(id))
	_cache["m_" + id] = res
	return res

static func body_of(s: Dictionary) -> Dictionary:
	if s.has("atl") and String(s["kind"]) in ["plane", "boat"]:
		return AtelierBuild.plane(s) if String(s["kind"]) == "plane" else AtelierBuild.boat(s)
	var res := {}
	match String(s["kind"]):
		"car": res = CustomCar.build(s) if s.has("own") and not s.has("atl") else _car(s)
		"bike": res = _bike(s)
		"boat": res = _boat(s)
		"heli": res = _heli(s) if not s.has("heli") else _rotorcraft(s)
		"plane": res = _plane(s)
	return res

static func _part(mb: MeshBuilder, part: int, secondary := false) -> void:
	mb.col = Color(part / 10.0, 1.0 if secondary else 0.0, 0, 1)

static func _profile(style: String, L: float, H: float, clearance: float) -> Dictionary:
	## returns {lower: PackedVector2Array (x fwd, y up), cabin: PackedVector2Array, belt: float}
	var r := L * 0.5
	var c := clearance
	var belt := c + (H - c) * 0.5
	var lower: PackedVector2Array
	var cabin: PackedVector2Array
	match style:
		"sport", "super":
			belt = c + (H - c) * 0.48
			lower = PackedVector2Array([Vector2(-r, c + 0.1), Vector2(r - 0.15, c), Vector2(r, c + 0.18), Vector2(r - 0.2, belt - 0.12),
				Vector2(0.25 * L, belt), Vector2(-r + 0.1, belt + 0.05), Vector2(-r, belt - 0.1)])
			cabin = PackedVector2Array([Vector2(-0.3 * L, belt), Vector2(0.22 * L, belt), Vector2(0.02 * L, H), Vector2(-0.2 * L, H - 0.02)])
			if style == "super":
				cabin = PackedVector2Array([Vector2(-0.28 * L, belt), Vector2(0.2 * L, belt), Vector2(-0.02 * L, H), Vector2(-0.2 * L, H - 0.03)])
		"coupe":
			lower = PackedVector2Array([Vector2(-r, c + 0.08), Vector2(r - 0.1, c), Vector2(r, c + 0.25), Vector2(r - 0.05, belt),
				Vector2(-r + 0.05, belt + 0.03), Vector2(-r, belt - 0.15)])
			cabin = PackedVector2Array([Vector2(-0.3 * L, belt), Vector2(0.12 * L, belt), Vector2(-0.04 * L, H), Vector2(-0.24 * L, H)])
		"hatch":
			lower = PackedVector2Array([Vector2(-r, c + 0.05), Vector2(r - 0.1, c), Vector2(r, c + 0.25), Vector2(r - 0.15, belt),
				Vector2(-r, belt + 0.02)])
			cabin = PackedVector2Array([Vector2(-r + 0.05, belt), Vector2(0.2 * L, belt), Vector2(0.02 * L, H), Vector2(-r + 0.2, H - 0.03)])
		"suv":
			belt = c + (H - c) * 0.52
			lower = PackedVector2Array([Vector2(-r, c + 0.05), Vector2(r - 0.1, c), Vector2(r, c + 0.35), Vector2(r - 0.08, belt),
				Vector2(-r, belt + 0.02)])
			cabin = PackedVector2Array([Vector2(-r + 0.08, belt), Vector2(0.25 * L, belt), Vector2(0.12 * L, H), Vector2(-r + 0.12, H)])
		"pickup":
			belt = c + (H - c) * 0.55
			lower = PackedVector2Array([Vector2(-r, c + 0.05), Vector2(r - 0.1, c), Vector2(r, c + 0.35), Vector2(r - 0.08, belt),
				Vector2(-r, belt)])
			cabin = PackedVector2Array([Vector2(-0.05 * L, belt), Vector2(0.24 * L, belt), Vector2(0.12 * L, H), Vector2(-0.04 * L, H)])
		"van":
			belt = c + (H - c) * 0.45
			lower = PackedVector2Array([Vector2(-r, c), Vector2(r - 0.1, c), Vector2(r, c + 0.4), Vector2(r - 0.05, belt), Vector2(-r, belt)])
			cabin = PackedVector2Array([Vector2(-r, belt), Vector2(r - 0.15, belt), Vector2(r - 0.55, H), Vector2(-r, H)])
		"truck", "bus":
			belt = c + (H - c) * 0.42
			lower = PackedVector2Array([Vector2(-r, c), Vector2(r, c), Vector2(r, belt), Vector2(-r, belt)])
			cabin = PackedVector2Array([Vector2(-r, belt), Vector2(r, belt), Vector2(r - 0.15, H), Vector2(-r, H)])
		_:  # sedan
			lower = PackedVector2Array([Vector2(-r, c + 0.08), Vector2(r - 0.1, c), Vector2(r, c + 0.22), Vector2(r - 0.1, belt - 0.03),
				Vector2(0.28 * L, belt), Vector2(-r + 0.05, belt + 0.03), Vector2(-r, belt - 0.12)])
			cabin = PackedVector2Array([Vector2(-0.3 * L, belt), Vector2(0.2 * L, belt), Vector2(0.06 * L, H), Vector2(-0.2 * L, H)])
	return {"lower": lower, "cabin": cabin, "belt": belt}

static func _ccw(p: PackedVector2Array) -> PackedVector2Array:
	var a := 0.0
	for i in p.size():
		var q := p[i]
		var w := p[(i + 1) % p.size()]
		a += q.x * w.y - w.x * q.y
	if a < 0.0:
		p.reverse()
	return p

## extrude profile (x fwd -> -Z) across width
static func _extrude(mb: MeshBuilder, prof: PackedVector2Array, w: float, inset: float) -> void:
	var start := mb.vcount()
	mb.add_extruded_profile(_ccw(prof), -w * 0.5, w * 0.5, inset)
	# map profile space (x fwd, y up, z across) -> vehicle space (x right, y up, -z fwd)
	for i in range(start, mb.verts.size()):
		var v := mb.verts[i]
		mb.verts[i] = Vector3(v.z, v.y, -v.x)
		var n := mb.norms[i]
		mb.norms[i] = Vector3(n.z, n.y, -n.x)

static func _car(s: Dictionary) -> Dictionary:
	var L: float = s["len"]
	var W: float = s["wid"]
	var H: float = s["hgt"]
	var wr: float = s["wr"]
	var style: String = s["style"]
	var livery: String = s.get("livery", "")
	var clearance := wr * 0.75
	var real := bool(s.get("real", false)) and String(s.get("body", "")) != "van"
	var pr := _body_profile(s, L, H, clearance) if real else _profile(style, L, H, clearance)
	var paint := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	var belt: float = pr["belt"]
	var machine: bool = String(s.get("bed", "")) in ["loader", "digger"]      # the cab is not in front: SpecialRig builds it
	var open_bed: bool = machine or String(s.get("bed", "")) in ["flat", "tank", "ladder", "dump", "mixer", "crane"]
	if open_bed:
		# a frame and the cab in front, nothing over it behind
		var back := L * 0.5 - CAB
		pr["lower"] = PackedVector2Array([Vector2(-L * 0.5, clearance), Vector2(L * 0.5, clearance), Vector2(L * 0.5, clearance + 0.42), Vector2(-L * 0.5, clearance + 0.42)])
		pr["cabin"] = PackedVector2Array([Vector2(back, belt), Vector2(L * 0.5, belt), Vector2(L * 0.5 - 0.15, H), Vector2(back, H)])
		if machine:
			# (a cab in the middle, over the wheels)
			pr["cabin"] = PackedVector2Array([Vector2(-0.75, belt), Vector2(0.75, belt), Vector2(0.6, H), Vector2(-0.75, H)])
	# lower body
	_part(paint, 0, false)
	var start := paint.vcount()
	_extrude(paint, pr["lower"], W, 0.0)
	if open_bed and not machine:
		paint.add_box(Vector3(-W * 0.5, clearance + 0.4, -L * 0.5), Vector3(W * 0.5, belt, -L * 0.5 + CAB))
	if livery == "police" or livery == "ambulance":
		for i in range(start, paint.vcount()):
			var v := paint.verts[i]
			if absf(v.z) < L * 0.22 and v.y > clearance + 0.1:
				paint.cols[i] = Color(0, 1, 0, 1)
	# cabin: glass greenhouse + painted roof
	var cab: PackedVector2Array = pr["cabin"]
	var cw := W * (0.86 if style not in ["truck", "bus", "van"] else 0.98)
	_extrude(glass, cab, cw, 0.02 if style not in ["truck", "bus", "van"] else 0.0)
	var roof_y := H
	var top_pts := []
	for p in cab:
		if p.y > H - 0.06:
			top_pts.append(p)
	if top_pts.size() >= 2:
		var x0 := minf(top_pts[0].x, top_pts[1].x)
		var x1 := maxf(top_pts[0].x, top_pts[1].x)
		_part(paint, 0, livery == "police")
		# with its underside: seen from the driver's seat (first-person view) it is the roof liner
		paint.add_box(Vector3(-cw * 0.5 + 0.03, H - 0.02, -x1 - 0.02), Vector3(cw * 0.5 - 0.03, H + 0.04, -x0 + 0.02), true)
	if style in ["truck", "bus", "van"]:
		# boxy: mostly painted with window band
		_part(paint, 0, livery == "ambulance")
		paint.add_box(Vector3(-W * 0.5, belt + (H - belt) * 0.7, -L * 0.5 + 0.02) if not machine else Vector3(-W * 0.5, H - 0.06, -0.6), Vector3(W * 0.5, H, L * 0.5 - (0.6 if style != "bus" else 0.1) if not open_bed else -L * 0.5 + CAB) if not machine else Vector3(-W * 0.5, H - 0.02, -0.55))
		if style == "truck":
			_part(paint, 0, true)
			match String(s.get("bed", "")):
				"tow":
					# flatbed + boom with a hook at the back, amber beacon on the cab
					paint.add_box(Vector3(-W * 0.5, clearance + 0.55, -L * 0.5 + 2.6), Vector3(W * 0.5, clearance + 0.8, L * 0.5 - 0.2))
					_part(paint, 1)
					paint.add_box(Vector3(-0.25, clearance + 0.8, L * 0.5 - 1.6), Vector3(0.25, clearance + 2.6, L * 0.5 - 1.1))
					paint.add_box(Vector3(-0.18, clearance + 2.2, L * 0.5 - 1.5), Vector3(0.18, clearance + 2.5, L * 0.5 + 0.6))
					paint.add_box(Vector3(-0.05, clearance + 1.0, L * 0.5 + 0.45), Vector3(0.05, clearance + 2.2, L * 0.5 + 0.55))
					paint.add_box(Vector3(-0.3, clearance + 0.85, L * 0.5 + 0.35), Vector3(0.3, clearance + 1.05, L * 0.5 + 0.65))
					lights.col = Color(0.4, 0, 0)
					lights.add_box(Vector3(-0.6, H + 0.02, -L * 0.5 + 1.0), Vector3(-0.15, H + 0.18, -L * 0.5 + 1.25))
					lights.col = Color(0.6, 0, 0)
					lights.add_box(Vector3(0.15, H + 0.02, -L * 0.5 + 1.0), Vector3(0.6, H + 0.18, -L * 0.5 + 1.25))
				"fire", "rescue":
					# a high body with shutters on both sides, a stripe, hose reels behind, a step; the cannon is on the rig
					var z1 := -L * 0.5 + 2.45
					var tall := H + (0.12 if String(s["bed"]) == "fire" else 0.4)
					_part(paint, 0, false)
					paint.add_box(Vector3(-W * 0.5, clearance + 0.1, z1), Vector3(W * 0.5, tall, L * 0.5))
					for sd1: float in [-1.0, 1.0]:
						var n1 := 3 if L > 8.0 else 2
						for k1 in n1:
							var za := lerpf(z1 + 0.25, L * 0.5 - 0.2, float(k1) / n1)
							var zb := lerpf(z1 + 0.25, L * 0.5 - 0.2, float(k1 + 1) / n1) - 0.18
							_part(paint, 4)
							paint.add_box(Vector3(sd1 * (W * 0.5 + 0.012) - 0.012, clearance + 0.95, za), Vector3(sd1 * (W * 0.5 + 0.012) + 0.012, tall - 0.3, zb))
							_part(paint, 1)
							for h1 in 4:
								var yh := lerpf(clearance + 1.05, tall - 0.4, h1 / 3.0)
								paint.add_box(Vector3(sd1 * (W * 0.5 + 0.026) - 0.004, yh, za), Vector3(sd1 * (W * 0.5 + 0.026) + 0.004, yh + 0.03, zb))
						_part(paint, 0, true)
						paint.add_box(Vector3(sd1 * (W * 0.5 + 0.014) - 0.012, clearance + 0.6, -L * 0.5 + 0.1), Vector3(sd1 * (W * 0.5 + 0.014) + 0.012, clearance + 0.86, L * 0.5 - 0.05))
					_part(paint, 1)
					paint.add_box(Vector3(-W * 0.5 + 0.1, clearance + 0.3, L * 0.5), Vector3(W * 0.5 - 0.1, clearance + 0.42, L * 0.5 + 0.4))
					paint.add_cylinder(Vector3(-0.7, clearance + 1.15, L * 0.5 + 0.12), Vector3(0.7, clearance + 1.15, L * 0.5 + 0.12), 0.34, 0.34, 14, true)
					for sx1: float in [-0.5, 0.5]:
						paint.add_box(Vector3(sx1 - 0.03, tall, z1 + 0.6), Vector3(sx1 + 0.03, tall + 0.14, L * 0.5 - 0.3))
				"sweep":
					_part(paint, 0, false)
					paint.add_box(Vector3(-W * 0.5, clearance + 0.25, -L * 0.5 + 2.4), Vector3(W * 0.5, H + 0.1, L * 0.5 - 0.1))
					_part(paint, 1)
					paint.add_box(Vector3(-W * 0.5 + 0.12, clearance + 0.6, L * 0.5 - 0.1), Vector3(W * 0.5 - 0.12, H - 0.1, L * 0.5 + 0.06))
					paint.add_cylinder(Vector3(W * 0.36, clearance + 0.1, -0.1), Vector3(W * 0.36, H - 0.5, -0.6), 0.16, 0.16, 10, true)
					_part(paint, 0, true)
					paint.add_box(Vector3(-W * 0.5 - 0.02, clearance + 0.9, -L * 0.5 + 2.5), Vector3(W * 0.5 + 0.02, clearance + 1.15, L * 0.5 - 0.2))
				"dump", "mixer", "crane", "ladder":
					# the frame behind the cab, boxes with tools between the wheels; the rest moves: SpecialRig
					_part(paint, 1)
					paint.add_box(Vector3(-W * 0.32, clearance + 0.42, -L * 0.5 + CAB), Vector3(W * 0.32, clearance + 0.62, L * 0.5))
					if String(s["bed"]) in ["crane", "ladder"]:
						_part(paint, 0, false)
						paint.add_box(Vector3(-W * 0.5, clearance + 0.1, -L * 0.5 + CAB + 0.15), Vector3(W * 0.5, clearance + 1.05, L * 0.5))
						_part(paint, 0, true)
						paint.add_box(Vector3(-W * 0.5 - 0.02, clearance + 0.55, -L * 0.5 + CAB + 0.3), Vector3(W * 0.5 + 0.02, clearance + 0.78, L * 0.5 - 0.2))
						_part(paint, 1)
						for sz1: float in [-0.12, 0.42]:
							paint.add_box(Vector3(-W * 0.5 - 0.1, clearance + 0.2, L * sz1 - 0.16), Vector3(W * 0.5 + 0.1, clearance + 0.5, L * sz1 + 0.16))
					else:
						paint.add_cylinder(Vector3(-W * 0.44, clearance + 0.35, -L * 0.08), Vector3(-W * 0.44, clearance + 0.35, L * 0.06), 0.27, 0.27, 12, true)
				"loader", "digger":
					# an engine under a bonnet behind the cab, steps, counterweight
					_part(paint, 0, false)
					paint.add_box(Vector3(-W * 0.36, clearance + 0.3, 0.75), Vector3(W * 0.36, belt + 0.45, L * 0.5))
					paint.add_box(Vector3(-W * 0.36, clearance + 0.3, -L * 0.5 + 0.3), Vector3(W * 0.36, belt - 0.1, 0.75))
					_part(paint, 1)
					paint.add_box(Vector3(-W * 0.4, clearance + 0.1, L * 0.5 - 0.5), Vector3(W * 0.4, belt - 0.1, L * 0.5 + 0.14))
					paint.add_cylinder(Vector3(0.35, belt + 0.4, 1.3), Vector3(0.35, belt + 1.1, 1.3), 0.06, 0.06, 8, true)
					paint.add_box(Vector3(-0.8, belt - 0.05, -0.8), Vector3(0.8, belt + 0.02, 0.8))
				"garbage":
					paint.add_box(Vector3(-W * 0.5, clearance + 0.1, -L * 0.5 + 2.5), Vector3(W * 0.5, H + 0.5, L * 0.5 - 1.2))
					_part(paint, 1)
					paint.add_box(Vector3(-W * 0.5 + 0.05, clearance + 0.3, L * 0.5 - 1.2), Vector3(W * 0.5 - 0.05, H + 0.2, L * 0.5 + 0.1))
					_part(paint, 0, false)
					paint.add_box(Vector3(-W * 0.5 - 0.02, clearance + 0.9, -L * 0.5 + 2.6), Vector3(W * 0.5 + 0.02, clearance + 1.2, L * 0.5 - 1.3))
				"flat":
					# low boards round a platform; what it carries: planks, a pile of pipes, pallets of bricks under a net
					var z0 := -L * 0.5 + CAB + 0.25
					paint.add_box(Vector3(-W * 0.5, clearance + 0.42, z0), Vector3(W * 0.5, clearance + 0.62, L * 0.5))
					for sd8: float in [-1.0, 1.0]:
						paint.add_box(Vector3(sd8 * W * 0.5 - 0.03, clearance + 0.62, z0), Vector3(sd8 * W * 0.5 + 0.03, clearance + 1.0, L * 0.5))
					paint.add_box(Vector3(-W * 0.5, clearance + 0.62, z0), Vector3(W * 0.5, clearance + 2.1, z0 + 0.08))
					paint.add_box(Vector3(-W * 0.5, clearance + 0.62, L * 0.5 - 0.06), Vector3(W * 0.5, clearance + 1.0, L * 0.5))
					for i8 in 3:
						_part(paint, i8 % 2, i8 % 2 == 0)
						var zz := lerpf(z0 + 0.3, L * 0.5 - 1.7, i8 / 2.0)
						paint.add_box(Vector3(-W * 0.4, clearance + 0.64, zz), Vector3(W * 0.4, clearance + 1.7 - 0.25 * (i8 % 2), zz + 1.4))
				"tank":
					var y8 := clearance + 1.55
					_part(paint, 0, true)
					paint.add_cylinder(Vector3(0, y8, -L * 0.5 + CAB + 0.35), Vector3(0, y8, L * 0.5 - 0.1), 1.12, 1.12, 20, true)
					_part(paint, 0, false)
					for i9 in 4:
						var z9 := lerpf(-L * 0.5 + CAB + 0.6, L * 0.5 - 0.45, i9 / 3.0)
						paint.add_cylinder(Vector3(0, y8, z9), Vector3(0, y8, z9 + 0.12), 1.16, 1.16, 20, true)
					_part(paint, 1)
					paint.add_box(Vector3(-0.35, y8 + 1.05, -L * 0.5 + CAB + 0.8), Vector3(0.35, y8 + 1.2, L * 0.5 - 0.6))
					paint.add_box(Vector3(-W * 0.5, clearance + 0.4, L * 0.5 - 0.9), Vector3(W * 0.5, clearance + 0.55, L * 0.5))
				"cool", "long":
					var top8 := H + (0.45 if String(s["bed"]) == "cool" else 0.55)
					paint.add_box(Vector3(-W * 0.5, clearance + 0.1, -L * 0.5 + 2.4), Vector3(W * 0.5, top8, L * 0.5))
					_part(paint, 1)
					if String(s["bed"]) == "cool":
						# the cooling machine over the cab
						paint.add_box(Vector3(-0.85, H + 0.04, -L * 0.5 + 1.75), Vector3(0.85, top8 + 0.12, -L * 0.5 + 2.4))
					for sd9: float in [-0.5, 0.5]:
						paint.add_box(Vector3(sd9 * W * 0.9 - 0.03, clearance + 0.3, L * 0.5), Vector3(sd9 * W * 0.9 + 0.03, top8 - 0.1, L * 0.5 + 0.03))
					paint.add_box(Vector3(-0.03, clearance + 0.3, L * 0.5), Vector3(0.03, top8 - 0.1, L * 0.5 + 0.03))
				_:
					paint.add_box(Vector3(-W * 0.5, clearance + 0.1, -L * 0.5 + 2.4), Vector3(W * 0.5, H + 0.4, L * 0.5))
	# bumpers & trim
	_part(paint, 1)
	paint.add_box(Vector3(-W * 0.5 - 0.02, clearance, -L * 0.5 - 0.06), Vector3(W * 0.5 + 0.02, clearance + 0.16, -L * 0.5 + 0.25))
	paint.add_box(Vector3(-W * 0.5 - 0.02, clearance, L * 0.5 - 0.25), Vector3(W * 0.5 + 0.02, clearance + 0.16, L * 0.5 + 0.06))
	var sill := minf(L * 0.3, L * (0.62 if style not in ["bus", "truck"] else 0.66) * 0.5 - wr * 1.16)      # (up to the wheels)
	paint.add_box(Vector3(-W * 0.5 - 0.03, clearance + 0.02, -sill), Vector3(-W * 0.5 + 0.01, clearance + 0.12, sill))
	paint.add_box(Vector3(W * 0.5 - 0.01, clearance + 0.02, -sill), Vector3(W * 0.5 + 0.03, clearance + 0.12, sill))
	# grille
	if not real:
		paint.add_box(Vector3(-W * 0.25, clearance + 0.18, -L * 0.5 - 0.02), Vector3(W * 0.25, clearance + 0.32, -L * 0.5 + 0.05))
	# mirrors
	_part(paint, 0)
	for sd: float in [-1.0, 1.0]:
		paint.add_box(Vector3(sd * (cw * 0.5) - 0.06 + sd * 0.1, belt + 0.05, -L * 0.18), Vector3(sd * (cw * 0.5) + 0.06 + sd * 0.1, belt + 0.16, -L * 0.18 + 0.1))
	# wheel arches: a dark opening in the side, the wheel stands in it a finger's breadth proud of the body
	_part(paint, 1)
	var wb := L * (0.62 if style not in ["bus", "truck"] else 0.66)
	var wx := W * 0.5 - wr * 0.55
	var axles := [-wb * 0.5, wb * 0.5]
	if style == "truck" or style == "bus":
		axles = [-wb * 0.5, wb * 0.35, wb * 0.5]
	for az in axles:
		if _top_at(pr["lower"], -float(az)) < wr * 2.22:
			# a low nose or tail: the wing bulges over the wheel
			_part(paint, 0)
			for sd5: float in [-1.0, 1.0]:
				var arc := PackedVector2Array()
				for k5 in 11:
					var a5 := lerpf(0.3, PI - 0.3, k5 / 10.0)
					arc.append(Vector2(-float(az) + cos(a5) * wr * 1.2, wr + sin(a5) * wr * 1.2))
				var from := paint.vcount()
				_extrude(paint, arc, wr * 0.95, 0.0)
				for vi in range(from, paint.verts.size()):
					paint.verts[vi] += Vector3(sd5 * (W * 0.5 - wr * 0.475), 0, 0)
			_part(paint, 1)
		for sd2: float in [-1.0, 1.0]:
			_arch(paint, sd2 * (W * 0.5 + 0.008), wr, az, wr * 1.15, clearance)
	# lights: head (front = -Z), tail, indicators, reverse
	var fz := -L * 0.5 - 0.03
	var rz := L * 0.5 + 0.03
	var ly := clearance + 0.38 if style not in ["truck", "bus", "van"] else clearance + 0.5
	if real:
		ly = _real_details(paint, lights, s, pr, L, W, H, clearance)
	for sd3: float in ([] if real else [-1.0, 1.0]):
		lights.col = Color(0.0, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.36 - 0.17, ly - 0.06, fz), Vector3(sd3 * W * 0.36 + 0.17, ly + 0.06, fz + 0.06))
		lights.col = Color(0.2, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.38 - 0.16, ly - 0.05, rz - 0.06), Vector3(sd3 * W * 0.38 + 0.16, ly + 0.07, rz))
		lights.col = Color(0.4 if sd3 < 0 else 0.6, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.47 - 0.05, ly - 0.05, fz + 0.02), Vector3(sd3 * W * 0.47 + 0.05, ly + 0.05, fz + 0.08))
		lights.add_box(Vector3(sd3 * W * 0.47 - 0.05, ly - 0.05, rz - 0.08), Vector3(sd3 * W * 0.47 + 0.05, ly + 0.05, rz - 0.02))
		lights.col = Color(0.8, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.22 - 0.06, ly - 0.04, rz - 0.05), Vector3(sd3 * W * 0.22 + 0.06, ly + 0.03, rz))
	if s.get("siren", false):
		var by := H + 0.04
		var bz := -L * 0.05
		if style in ["van"]:
			by = H
			bz = -L * 0.4
		elif style == "truck":
			bz = -L * 0.5 + 1.1
		lights.col = Color(1.0, 0.0, 0)
		lights.add_box(Vector3(-0.55, by, bz - 0.12), Vector3(-0.05, by + 0.13, bz + 0.12))
		lights.col = Color(1.0, 1.0, 0)
		lights.add_box(Vector3(0.05, by, bz - 0.12), Vector3(0.55, by + 0.13, bz + 0.12))
	if livery == "taxi":
		_part(paint, 0, true)
		paint.add_box(Vector3(-0.25, H + 0.04, -0.1), Vector3(0.25, H + 0.22, 0.1))
	var mesh := paint.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	# wheels
	var wheels := []
	for i in axles.size():
		var az2: float = axles[i]
		for sd4: float in [-1.0, 1.0]:
			wheels.append({"pos": Vector3(sd4 * wx, wr + 0.12, az2), "steer": i == 0, "drive": (s["drive"] == "awd") or (s["drive"] == "fwd" and i == 0) or (s["drive"] == "rwd" and i > 0),
				"r": wr, "vx": sd4 * (W * 0.5 - wr * 0.375 + 0.025)})
	var res := {"body": mesh, "wheel": _wheel_mesh(wr, wr * 0.75), "wheels": wheels, "seat": Vector3(-W * 0.22, clearance + 0.1, -L * 0.05 + (0.0 if style not in ["bus", "truck"] else -L * 0.35)) if not machine else Vector3(0, clearance + 0.75, 0.15),
		"exit": Vector3(-W * 0.5 - 0.9, 0.3, -L * 0.05), "size": Vector3(W, H - clearance, L), "center_y": clearance + (H - clearance) * 0.5,
		"lod": _lod_mesh(s, pr, clearance, axles, wr), "head_y": ly}
	return res

## how high the lower body is at a place along the car (x forward)
static func _top_at(p: PackedVector2Array, x: float) -> float:
	var y := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		if (a.x - x) * (b.x - x) <= 0.0 and absf(a.x - b.x) > 0.001:
			y = maxf(y, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return y

## the half round opening for a wheel, flat on the side of the body, never below its lower edge
static func _arch(mb: MeshBuilder, x: float, y: float, z: float, r: float, low: float) -> void:
	var a0 := asin(clampf((low - y) / r, -0.9, 0.9))
	var n := Vector3(signf(x), 0, 0)
	const SEGS := 12
	for k in SEGS:
		var a := lerpf(a0, PI - a0, float(k) / SEGS)
		var b := lerpf(a0, PI - a0, float(k + 1) / SEGS)
		mb.add_tri(Vector3(x, low, z), Vector3(x, y + sin(a) * r, z + cos(a) * r), Vector3(x, y + sin(b) * r, z + cos(b) * r), n)

static func _lod_mesh(s: Dictionary, pr: Dictionary, clearance: float, axles: Array, wr: float) -> ArrayMesh:
	## low-detail: the real silhouette (body + greenhouse profiles) + static wheel boxes, single surface
	var mb := MeshBuilder.new()
	var L: float = s["len"]
	var W: float = s["wid"]
	var H: float = s["hgt"]
	_part(mb, 0)
	if pr.has("lower") and String(s.get("style", "")) not in ["truck", "bus"]:
		_extrude(mb, pr["lower"], W, 0.0)
		_part(mb, 5)
		_extrude(mb, pr["cabin"], W * 0.86, 0.02)
	else:
		mb.add_box(Vector3(-W * 0.5, clearance, -L * 0.5), Vector3(W * 0.5, float(pr["belt"]), L * 0.5))
		_part(mb, 5)
		mb.add_box(Vector3(-W * 0.42, float(pr["belt"]), -L * 0.22), Vector3(W * 0.42, H, L * 0.22))
	_part(mb, 3)
	for az in axles:
		for sd: float in [-1.0, 1.0]:
			mb.add_box(Vector3(sd * W * 0.5 - 0.15, 0.0, float(az) - wr), Vector3(sd * W * 0.5 + 0.15, wr * 2.0, float(az) + wr))
	return mb.commit(null, paint_mat())

## bicycle wheel: tyre ring with depth on both faces, thin rim, 8 spokes, hub (see-through, unlike a car wheel)
static func _spoked_wheel_mesh(r: float, w: float) -> ArrayMesh:
	var key := "swheel_%.2f_%.3f" % [r, w]
	if _cache.has(key):
		return _cache[key]
	var mb := MeshBuilder.new()
	var segs := 16
	for part_i in 2:
		_part(mb, 3 if part_i == 0 else 4)
		var r_out := r if part_i == 0 else r * 0.9
		var r_in := r * 0.9 if part_i == 0 else r * 0.84
		for sx: float in [1.0, -1.0]:
			var x := sx * (w * 0.5 + 0.002 * part_i)
			for k in segs:
				var a0 := TAU * k / segs
				var a1 := TAU * (k + 1) / segs
				var o0 := Vector3(x, cos(a0) * r_out, sin(a0) * r_out)
				var o1 := Vector3(x, cos(a1) * r_out, sin(a1) * r_out)
				var i0 := Vector3(x, cos(a0) * r_in, sin(a0) * r_in)
				var i1 := Vector3(x, cos(a1) * r_in, sin(a1) * r_in)
				if sx > 0.0:
					mb.add_quad(i0, i1, o1, o0, Vector3(1, 0, 0))
				else:
					mb.add_quad(o0, o1, i1, i0, Vector3(-1, 0, 0))
	_part(mb, 3)
	mb.add_cylinder(Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), r, r, segs, false)   # tread
	_part(mb, 2)
	mb.add_cylinder(Vector3(-0.04, 0, 0), Vector3(0.04, 0, 0), 0.03, 0.03, 6, true)       # hub
	for k in 8:
		var a := TAU * k / 8.0
		var dir := Vector3(0, cos(a), sin(a))
		var side := Vector3(0, -sin(a), cos(a)) * 0.004
		for sx: float in [1.0, -1.0]:
			var hub := Vector3(sx * 0.03, 0, 0)
			var rim := Vector3(sx * 0.004, 0, 0) + dir * r * 0.85
			mb.add_quad(hub - side, hub + side, rim + side, rim - side, Vector3(sx, 0, 0))
	var m := mb.commit(null, paint_mat())
	_cache[key] = m
	return m

static func _wheel_mesh(r: float, w: float) -> ArrayMesh:
	var key := "wheel_%.2f_%.2f" % [r, w]
	if _cache.has(key):
		return _cache[key]
	# ~130 triangles: 14-sided tyre with its side walls, a bright rim, dark behind five spokes
	var mb := MeshBuilder.new()
	_part(mb, 3)
	mb.add_cylinder(Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), r, r, 14, true)
	for sd: float in [1.0, -1.0]:
		for q in [[4, 0.68, 0.006], [1, 0.58, 0.009], [4, 0.14, 0.018]]:
			_part(mb, q[0])
			for k0 in 12:
				var a0 := TAU * k0 / 12.0
				var a1 := TAU * (k0 + 1) / 12.0
				var x0 := sd * (w * 0.5 + float(q[2]))
				var r0 := r * float(q[1])
				mb.add_tri(Vector3(x0, 0, 0), Vector3(x0, cos(a0) * r0, sin(a0) * r0), Vector3(x0, cos(a1) * r0, sin(a1) * r0), Vector3(sd, 0, 0))
	_part(mb, 4)
	for k in 5:
		var a := TAU * k / 5.0
		for sx: float in [1.0, -1.0]:
			var x := sx * (w * 0.5 + 0.015)
			var dir := Vector3(0, cos(a), sin(a)) * r * 0.6
			var side := Vector3(0, -sin(a), cos(a)) * r * 0.09
			mb.add_quad(Vector3(x, 0, 0) - side, Vector3(x, 0, 0) + side, Vector3(x, 0, 0) + dir + side, Vector3(x, 0, 0) + dir - side, Vector3(sx, 0, 0))
	var m := mb.commit(null, paint_mat())
	_cache[key] = m
	return m

static func _bike(s: Dictionary) -> Dictionary:
	var L: float = s["len"]
	var wr: float = s["wr"]
	var style: String = s["style"]
	style = {"moto": "sport", "chopper": "cruiser"}.get(style, style)
	var bicycle := style in ["bicycle", "bmx", "mtb", "road", "ebike", "folding"]
	var mb := MeshBuilder.new()
	var lights := MeshBuilder.new()
	var y := wr + 0.1
	var fz := -L * 0.5 + wr
	var rz := L * 0.5 - wr
	var seat := Vector3(0, y + 0.05, 0.2)       # where the rider sits (body origin space)
	var head := Vector3(0, y + 0.6, fz - 0.08)  # headlight
	var tail := Vector3(0, y + 0.52, rz + 0.12)
	var tw := 0.12
	if bicycle:
		tw = {"bmx": 0.05, "bicycle": 0.045, "mtb": 0.065, "road": 0.028, "ebike": 0.055, "folding": 0.04}.get(style, 0.045)
		_bicycle_frame(mb, lights, style, y, fz, rz, wr)
		seat = Vector3(0, y + (0.1 if style in ["bicycle", "bmx"] else 0.22), 0.2 if style != "folding" else 0.12)
		head = Vector3(0, y + 0.5, fz + 0.05)
		tail = Vector3(0, y + 0.35, rz + 0.05)
	else:
		match style:
			"sport":
				tw = 0.16
				_moto_core(mb, y, fz, rz, 0.0)
				_part(mb, 0)
				mb.add_box(Vector3(-0.22, y + 0.3, fz + 0.0), Vector3(0.22, y + 0.72, fz + 0.5))      # nose fairing
				mb.add_box(Vector3(-0.2, y - 0.05, -0.35), Vector3(0.2, y + 0.3, 0.3))               # side panels
				_part(mb, 0, true)
				mb.add_box(Vector3(-0.17, y - 0.12, -0.3), Vector3(0.17, y + 0.02, 0.25))            # belly pan (2nd colour)
				_part(mb, 0)
				mb.add_box(Vector3(-0.13, y + 0.42, rz - 0.45), Vector3(0.13, y + 0.66, rz + 0.12))  # tall tail
				_part(mb, 1)
				mb.add_box(Vector3(-0.16, y + 0.72, fz + 0.12), Vector3(0.16, y + 0.86, fz + 0.36))  # screen
				mb.add_box(Vector3(-0.3, y + 0.62, fz + 0.4), Vector3(0.3, y + 0.65, fz + 0.45))     # clip-ons
				head = Vector3(0, y + 0.55, fz - 0.02)
			"naked":
				tw = 0.15
				_moto_core(mb, y, fz, rz, 0.0)
				_part(mb, 2)
				mb.add_cylinder(Vector3(0.0, y + 0.0, -0.25), Vector3(0.0, y + 0.3, -0.05), 0.12, 0.12, 8)   # exposed engine
				mb.add_cylinder(Vector3(-0.14, y - 0.02, 0.0), Vector3(-0.14, y + 0.12, rz + 0.1), 0.05, 0.05, 6)  # exhaust
				_part(mb, 1)
				mb.add_box(Vector3(-0.2, y + 0.15, -0.42), Vector3(0.2, y + 0.42, -0.36))            # radiator
				mb.add_box(Vector3(-0.38, y + 0.76, fz + 0.2), Vector3(0.38, y + 0.79, fz + 0.25))   # wide bar
				_part(mb, 0)
				mb.add_box(Vector3(-0.12, y + 0.45, rz - 0.4), Vector3(0.12, y + 0.6, rz))           # short tail
				_part(mb, 2)
				mb.add_sphere(Vector3(0, y + 0.62, fz - 0.02), Vector3(0.11, 0.11, 0.08), 8, 5)    # round headlight
				head = Vector3(0, y + 0.62, fz - 0.1)
			"adventure":
				tw = 0.13
				y += 0.08
				_moto_core(mb, y, fz, rz, 0.06)
				_part(mb, 0)
				mb.add_box(Vector3(-0.1, wr + 0.12, fz - 0.28), Vector3(0.1, wr + 0.2, fz + 0.18))   # beak
				mb.add_box(Vector3(-0.24, y + 0.35, fz + 0.05), Vector3(0.24, y + 0.75, fz + 0.45))  # front cowl
				_part(mb, 1)
				mb.add_box(Vector3(-0.2, y + 0.75, fz + 0.12), Vector3(0.2, y + 1.08, fz + 0.3))     # tall screen
				mb.add_box(Vector3(-0.42, y + 0.8, fz + 0.38), Vector3(0.42, y + 0.83, fz + 0.43))   # high wide bar
				mb.add_box(Vector3(-0.42, y + 0.05, rz - 0.55), Vector3(-0.24, y + 0.45, rz - 0.05)) # panniers
				mb.add_box(Vector3(0.24, y + 0.05, rz - 0.55), Vector3(0.42, y + 0.45, rz - 0.05))
				mb.add_box(Vector3(-0.2, y + 0.6, rz - 0.15), Vector3(0.2, y + 0.92, rz + 0.25))     # top box
				_part(mb, 2)
				for sx: float in [-1.0, 1.0]:
					mb.add_cylinder(Vector3(sx * 0.3, y - 0.05, -0.35), Vector3(sx * 0.3, y + 0.35, -0.2), 0.02, 0.02, 5)  # crash bars
				seat.y += 0.1
				head = Vector3(0, y + 0.55, fz + 0.0)
				tail = Vector3(0, y + 0.55, rz + 0.27)
			"cruiser", "bagger":
				tw = 0.17
				y -= 0.06
				_part(mb, 2)
				mb.add_cylinder(Vector3(0, y + 0.78, fz + 0.42), Vector3(0, wr + 0.12, fz), 0.045, 0.04, 6)   # raked fork
				mb.add_cylinder(Vector3(-0.08, y + 0.05, -0.2), Vector3(-0.08, y + 0.38, -0.32), 0.1, 0.1, 8)  # V-twin
				mb.add_cylinder(Vector3(0.08, y + 0.05, -0.05), Vector3(0.08, y + 0.38, 0.05), 0.1, 0.1, 8)
				mb.add_cylinder(Vector3(0.2, y - 0.02, -0.15), Vector3(0.2, y + 0.06, rz + 0.25), 0.055, 0.05, 6)  # long pipes
				_part(mb, 1)
				mb.add_box(Vector3(-0.16, y - 0.06, -0.45), Vector3(0.16, y + 0.06, rz))             # frame rail
				_part(mb, 0)
				mb.add_sphere(Vector3(0, y + 0.55, -0.22), Vector3(0.2, 0.13, 0.32), 10, 6)          # teardrop tank
				mb.add_box(Vector3(-0.16, wr + 0.18, rz - 0.3), Vector3(0.16, wr + 0.34, rz + 0.35))   # fat rear fender
				mb.add_box(Vector3(-0.12, wr + 0.12, fz - 0.25), Vector3(0.12, wr + 0.24, fz + 0.2))   # front fender
				_part(mb, 5)
				mb.add_box(Vector3(-0.18, y + 0.38, 0.0), Vector3(0.18, y + 0.48, 0.45))             # low leather seat
				_part(mb, 2)
				mb.add_box(Vector3(-0.42, y + 0.82, fz + 0.3), Vector3(0.42, y + 0.85, fz + 0.36))   # pull-back bar
				seat = Vector3(0, y - 0.05, 0.25)
				head = Vector3(0, y + 0.62, fz + 0.28)
				if style == "bagger":
					_part(mb, 0)
					mb.add_sphere(Vector3(0, y + 0.72, fz + 0.38), Vector3(0.42, 0.22, 0.2), 10, 6)   # batwing fairing
					mb.add_box(Vector3(-0.44, y + 0.0, rz - 0.4), Vector3(-0.22, y + 0.38, rz + 0.12)) # saddlebags
					mb.add_box(Vector3(0.22, y + 0.0, rz - 0.4), Vector3(0.44, y + 0.38, rz + 0.12))
					_part(mb, 1)
					mb.add_box(Vector3(-0.22, y + 0.88, fz + 0.3), Vector3(0.22, y + 1.02, fz + 0.4))  # screen
					if bool(s.get("topbox", false)):
						_part(mb, 0)
						mb.add_box(Vector3(-0.24, y + 0.5, rz - 0.05), Vector3(0.24, y + 0.85, rz + 0.35))
					head = Vector3(0, y + 0.66, fz + 0.15)
			"mx":
				tw = 0.1
				y += 0.12
				_part(mb, 1)
				mb.add_cylinder(Vector3(0, y + 0.1, rz), Vector3(0, y + 0.28, 0.0), 0.04, 0.04, 6)    # swingarm
				_part(mb, 2)
				mb.add_cylinder(Vector3(0, y + 0.66, fz + 0.18), Vector3(0, wr + 0.12, fz), 0.045, 0.04, 6)   # long fork
				mb.add_cylinder(Vector3(0.15, y + 0.35, -0.1), Vector3(0.15, y + 0.55, rz - 0.05), 0.045, 0.04, 6)  # high pipe
				_part(mb, 1)
				mb.add_box(Vector3(-0.12, y - 0.05, -0.28), Vector3(0.12, y + 0.25, 0.15))           # engine
				_part(mb, 0)
				mb.add_box(Vector3(-0.17, y + 0.32, -0.42), Vector3(0.17, y + 0.55, -0.02))          # shrouds / tank
				mb.add_box(Vector3(-0.08, y + 0.5, fz - 0.42), Vector3(0.08, y + 0.54, fz + 0.12))   # high front fender
				mb.add_box(Vector3(-0.09, y + 0.5, rz - 0.3), Vector3(0.09, y + 0.56, rz + 0.42))    # rear fender
				_part(mb, 0, true)
				mb.add_box(Vector3(-0.13, y + 0.45, fz + 0.16), Vector3(0.13, y + 0.68, fz + 0.2))   # number plate
				_part(mb, 1)
				mb.add_box(Vector3(-0.1, y + 0.55, -0.1), Vector3(0.1, y + 0.62, rz - 0.15))         # long flat seat
				mb.add_box(Vector3(-0.42, y + 0.76, fz + 0.24), Vector3(0.42, y + 0.79, fz + 0.29))  # MX bar
				seat = Vector3(0, y + 0.17, 0.15)
				head = Vector3(0, y + 0.56, fz + 0.12)
				tail = Vector3(0, y + 0.58, rz + 0.4)
			"scooter":
				tw = 0.11
				y -= 0.05
				_part(mb, 1)
				mb.add_box(Vector3(-0.17, y - 0.08, fz + 0.3), Vector3(0.17, y + 0.0, 0.05))         # floorboard
				_part(mb, 2)
				mb.add_cylinder(Vector3(0, y + 0.75, fz + 0.18), Vector3(0, wr + 0.12, fz), 0.035, 0.035, 6)
				_part(mb, 0)
				mb.add_box(Vector3(-0.22, y - 0.05, fz + 0.15), Vector3(0.22, y + 0.72, fz + 0.32))  # leg shield
				mb.add_sphere(Vector3(0, y + 0.25, rz - 0.15), Vector3(0.24, 0.26, 0.42), 10, 6)     # rear body
				mb.add_box(Vector3(-0.1, wr + 0.12, fz - 0.22), Vector3(0.1, wr + 0.2, fz + 0.18))   # front mudguard
				_part(mb, 1)
				mb.add_box(Vector3(-0.16, y + 0.45, -0.05), Vector3(0.16, y + 0.55, rz + 0.05))      # seat
				mb.add_box(Vector3(-0.3, y + 0.76, fz + 0.14), Vector3(0.3, y + 0.8, fz + 0.24))     # bar
				_part(mb, 0)
				mb.add_box(Vector3(-0.12, y + 0.72, fz + 0.1), Vector3(0.12, y + 0.86, fz + 0.28))   # headset cowl
				seat = Vector3(0, y + 0.0, 0.22)
				head = Vector3(0, y + 0.8, fz + 0.05)
				tail = Vector3(0, y + 0.42, rz + 0.22)
			_:
				_moto_core(mb, y, fz, rz, 0.0)
		if not style in ["cruiser", "bagger", "mx"]:
			_part(mb, 1)
			mb.add_box(Vector3(-0.15, y + 0.55, 0.05), Vector3(0.15, y + 0.65, 0.55))   # seat
	lights.col = Color(0, 0, 0)
	lights.add_box(head + Vector3(-0.07, -0.05, -0.03), head + Vector3(0.07, 0.05, 0.02))
	lights.col = Color(0.2, 0, 0)
	lights.add_box(tail + Vector3(-0.06, -0.03, -0.02), tail + Vector3(0.06, 0.03, 0.02))
	var mesh := mb.commit(null, paint_mat())
	lights.commit(mesh, lights_mat())
	var wheels := [{"pos": Vector3(0, wr + 0.12, fz), "steer": true, "drive": false, "r": wr},
		{"pos": Vector3(0, wr + 0.12, rz), "steer": false, "drive": true, "r": wr}]
	var size := Vector3(float(s.get("wid", 0.6)), float(s.get("hgt", 1.0)), L)
	return {"body": mesh, "wheel": _spoked_wheel_mesh(wr, tw) if bicycle else _wheel_mesh(wr, tw), "wheels": wheels, "seat": seat,
		"exit": Vector3(-0.9, 0.3, 0.0), "size": size, "center_y": y + 0.3, "lod": mesh, "head_y": head.y}

## frame, swingarm, fork, engine block, tank: shared by sport / naked / adventure motorcycles
static func _moto_core(mb: MeshBuilder, y: float, fz: float, rz: float, lift: float) -> void:
	_part(mb, 1)
	mb.add_cylinder(Vector3(0, y + 0.1, rz), Vector3(0, y + 0.25, 0.0), 0.06, 0.06, 6)   # swingarm
	_part(mb, 2)
	mb.add_cylinder(Vector3(0, y + 0.62 + lift, fz + 0.15), Vector3(0, y - lift, fz), 0.04, 0.04, 6)   # fork
	_part(mb, 1)
	mb.add_box(Vector3(-0.18, y, -0.3), Vector3(0.18, y + 0.35, 0.25))   # engine
	_part(mb, 0)
	mb.add_sphere(Vector3(0, y + 0.55, -0.15), Vector3(0.2, 0.15, 0.35), 10, 6)   # tank

## bicycles: diamond / step-through / BMX / folding frames, forks, bars, saddles, e-bike battery
static func _bicycle_frame(mb: MeshBuilder, lights: MeshBuilder, style: String, y: float, fz: float, rz: float, wr: float) -> void:
	var tube := 0.025 if style != "road" else 0.02
	var seat_h := 0.55 if style in ["bicycle", "bmx"] else (0.72 if style in ["road", "mtb"] else 0.62)
	var seat := Vector3(0, y + seat_h, rz * 0.25)
	var bb := Vector3(0, y + 0.02, 0.05)
	var headtube := Vector3(0, y + seat_h * 0.95, fz + 0.14)
	var rear := Vector3(0, y, rz)
	var front := Vector3(0, y, fz)
	_part(mb, 0)
	mb.add_cylinder(rear, bb, tube, tube, 6)               # chain stay
	mb.add_cylinder(bb, seat, tube, tube, 6)               # seat tube
	mb.add_cylinder(rear, seat, tube * 0.8, tube * 0.8, 6) # seat stay
	if style in ["ebike", "folding"]:
		mb.add_cylinder(bb, headtube, tube * 1.6, tube * 1.6, 6)   # step-through down tube
	else:
		mb.add_cylinder(seat, headtube, tube, tube, 6)              # top tube
		mb.add_cylinder(bb, headtube, tube * 1.25, tube * 1.25, 6)  # down tube
	if style == "mtb":
		_part(mb, 2)
		mb.add_cylinder(headtube, front + Vector3(0, 0.18, 0), 0.03, 0.03, 6)   # suspension fork stanchions
		_part(mb, 1)
		mb.add_cylinder(front + Vector3(0, 0.2, 0), front, 0.035, 0.035, 6)
		mb.add_box(Vector3(-0.05, y + 0.25, 0.0), Vector3(0.05, y + 0.32, 0.18))   # rear shock
	else:
		_part(mb, 0)
		mb.add_cylinder(headtube, front, tube * 0.9, tube * 0.9, 6)
	_part(mb, 1)
	mb.add_box(Vector3(-0.07, seat.y, seat.z - 0.13), Vector3(0.07, seat.y + 0.045, seat.z + 0.1))   # saddle
	mb.add_cylinder(headtube, headtube + Vector3(0, 0.1, 0.03), 0.02, 0.02, 5)                         # stem
	var bar := headtube + Vector3(0, 0.1, 0.03)
	match style:
		"road":
			mb.add_box(bar + Vector3(-0.21, -0.015, -0.015), bar + Vector3(0.21, 0.015, 0.015))
			for sx: float in [-1.0, 1.0]:
				mb.add_cylinder(bar + Vector3(sx * 0.2, 0, 0), bar + Vector3(sx * 0.2, -0.1, -0.1), 0.015, 0.015, 5)   # drops
				mb.add_cylinder(bar + Vector3(sx * 0.2, -0.1, -0.1), bar + Vector3(sx * 0.2, -0.16, 0.0), 0.015, 0.015, 5)
		"mtb":
			mb.add_box(bar + Vector3(-0.36, -0.015, -0.015), bar + Vector3(0.36, 0.015, 0.015))
		"bmx", "bicycle":
			mb.add_box(bar + Vector3(-0.3, 0.05, -0.015), bar + Vector3(0.3, 0.09, 0.015))
			mb.add_cylinder(bar, bar + Vector3(0, 0.08, 0), 0.02, 0.02, 5)
		_:
			mb.add_box(bar + Vector3(-0.28, -0.015, 0.0), bar + Vector3(0.28, 0.015, 0.06))
	if style == "ebike":
		_part(mb, 1)
		mb.add_cylinder(bb.lerp(headtube, 0.2), bb.lerp(headtube, 0.75), 0.05, 0.05, 6)   # battery
		_part(mb, 2)
		mb.add_cylinder(rear + Vector3(-0.05, 0, 0), rear + Vector3(0.05, 0, 0), 0.08, 0.08, 8)   # hub motor
	if style in ["ebike", "folding"]:
		_part(mb, 0, true)
		mb.add_box(Vector3(-0.06, wr * 2.0 + 0.14, fz - 0.25), Vector3(0.06, wr * 2.0 + 0.17, fz + 0.15))   # mudguards
		mb.add_box(Vector3(-0.06, wr * 2.0 + 0.14, rz - 0.15), Vector3(0.06, wr * 2.0 + 0.17, rz + 0.25))
		_part(mb, 1)
		mb.add_box(Vector3(-0.1, y + 0.38, rz - 0.2), Vector3(0.1, y + 0.4, rz + 0.12))   # rack

static func _hull(mb: MeshBuilder, L: float, W: float, H: float) -> void:
	# deck outline (top view), bow at -Z
	var pts := []
	for k in 9:
		var t := float(k) / 8.0
		pts.append(Vector2(W * 0.5 * sin(t * PI * 0.5), -L * 0.5 + L * 0.35 * (1.0 - cos(t * PI * 0.5))))
	pts.append(Vector2(W * 0.5, L * 0.5))
	var outline := []
	for p in pts:
		outline.append(p)
	for i in range(pts.size() - 1, -1, -1):
		outline.append(Vector2(-pts[i].x, pts[i].y))
	var deck_y := H * 0.6
	var keel_y := -H * 0.4
	# sides: from deck outline down to a narrower keel outline
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var top_a := Vector3(a.x, deck_y, a.y)
		var top_b := Vector3(b.x, deck_y, b.y)
		var bot_a := Vector3(a.x * 0.25, keel_y + (0.3 if a.y < -L * 0.3 else 0.0), a.y * 0.95)
		var bot_b := Vector3(b.x * 0.25, keel_y + (0.3 if b.y < -L * 0.3 else 0.0), b.y * 0.95)
		var n := (top_b - top_a).cross(bot_a - top_a).normalized()
		if n.dot(Vector3(a.x + b.x, 0, a.y + b.y)) < 0:
			n = -n
		mb.add_quad(top_a, top_b, bot_b, bot_a, n)
	# deck
	var c := Vector3(0, deck_y, 0)
	for i in outline.size():
		var a2: Vector2 = outline[i]
		var b2: Vector2 = outline[(i + 1) % outline.size()]
		mb.add_tri(c, Vector3(a2.x, deck_y, a2.y), Vector3(b2.x, deck_y, b2.y), Vector3.UP)

static func _boat(s: Dictionary) -> Dictionary:
	var L: float = s["len"]
	var W: float = s["wid"]
	var H: float = s["hgt"]
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	_part(mb, 0, false)
	_hull(mb, L, W, H)
	_part(mb, 0, true)
	mb.add_box(Vector3(-W * 0.5, H * 0.45, -L * 0.1), Vector3(W * 0.5, H * 0.62, L * 0.5))
	if s["style"] == "boat":
		_part(mb, 5)
		mb.add_box(Vector3(-W * 0.35, H * 0.6, L * 0.05), Vector3(W * 0.35, H * 0.85, L * 0.4))
		glass.add_extruded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.8, 0), Vector2(0.2, 0.55), Vector2(0, 0.55)]), -W * 0.4, W * 0.4, 0.0)
		for i in glass.verts.size():
			var v := glass.verts[i]
			glass.verts[i] = Vector3(v.z, v.y + H * 0.6, -v.x - L * 0.05)
			var n := glass.norms[i]
			glass.norms[i] = Vector3(n.z, n.y, -n.x)
	else:
		_part(mb, 1)
		mb.add_box(Vector3(-0.15, H * 0.6, 0.0), Vector3(0.15, H * 0.85, L * 0.35))
		mb.add_box(Vector3(-0.4, H * 0.95, -0.35), Vector3(0.4, H * 1.0, -0.3))
	if s.get("siren", false):
		lights.col = Color(1, 0, 0)
		lights.add_box(Vector3(-0.4, H * 1.1, 0.0), Vector3(0.0, H * 1.2, 0.2))
		lights.col = Color(1, 1, 0)
		lights.add_box(Vector3(0.0, H * 1.1, 0.0), Vector3(0.4, H * 1.2, 0.2))
	lights.col = Color(0, 0, 0)
	lights.add_box(Vector3(-0.1, H * 0.6, -L * 0.5 + 0.2), Vector3(0.1, H * 0.66, -L * 0.5 + 0.3))
	var mesh := mb.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	return {"body": mesh, "wheels": [], "seat": Vector3(0, H * 0.45, L * 0.2), "exit": Vector3(-W * 0.5 - 0.8, 0.8, 0), "size": Vector3(W, H, L),
		"center_y": 0.0, "lod": mesh, "head_y": H * 0.6}

static func _heli(s: Dictionary) -> Dictionary:
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	_part(mb, 0)
	mb.add_sphere(Vector3(0, 1.4, 0.3), Vector3(1.05, 1.0, 1.9), 14, 8)
	mb.add_cylinder(Vector3(0, 1.6, 1.8), Vector3(0, 1.9, 6.5), 0.38, 0.16, 8)
	_part(mb, 0, true)
	mb.add_box(Vector3(-0.05, 1.7, 6.0), Vector3(0.05, 2.9, 6.7))
	_part(mb, 1)
	for sd: float in [-1.0, 1.0]:
		mb.add_box(Vector3(sd * 0.95 - 0.05, 0.0, -1.2), Vector3(sd * 0.95 + 0.05, 0.08, 1.8))
		mb.add_box(Vector3(sd * 0.85 - 0.04, 0.05, -0.6), Vector3(sd * 0.85 + 0.04, 0.6, -0.5))
		mb.add_box(Vector3(sd * 0.85 - 0.04, 0.05, 1.0), Vector3(sd * 0.85 + 0.04, 0.6, 1.1))
	mb.add_cylinder(Vector3(0, 2.3, 0.3), Vector3(0, 2.7, 0.3), 0.15, 0.15, 6)
	glass.add_sphere(Vector3(0, 1.55, -0.85), Vector3(0.9, 0.8, 0.95), 12, 6)
	lights.col = Color(1, 0, 0)
	lights.add_sphere(Vector3(0, 0.45, 0.3), Vector3(0.12, 0.12, 0.12), 6, 3)
	var mesh := mb.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	var rotor := MeshBuilder.new()
	_part(rotor, 1)
	for k in 4:
		var a := TAU * k / 4.0
		rotor.add_box_t(Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 2.6, 0, -sin(a) * 2.6)), Vector3(5.2, 0.05, 0.25))
	var tail := MeshBuilder.new()
	_part(tail, 1)
	tail.add_box(Vector3(-0.04, -0.7, -0.08), Vector3(0.04, 0.7, 0.08))
	return {"body": mesh, "wheels": [], "seat": Vector3(-0.35, 0.95, -0.4), "exit": Vector3(-1.8, 0.2, 0.0), "size": Vector3(2.0, 2.0, 4.0),
		"center_y": 1.2, "lod": mesh, "rotor": rotor.commit(null, paint_mat()), "rotor_pos": Vector3(0, 2.75, 0.3),
		"tail_rotor": tail.commit(null, paint_mat()), "tail_pos": Vector3(0.15, 2.0, 6.5), "head_y": 1.0}

## a helicopter by its measures: cabin, doors with windows, engines, tail boom, fin and rotors
static func _rotorcraft(s: Dictionary) -> Dictionary:
	var q: Dictionary = s["heli"]
	var w: float = q["w"]
	var h: float = q["h"]
	var l: float = q["l"]
	var y: float = q["y"]
	var boom: float = q["boom"]
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	# the cabin: rings from the nose to the tail, [z, half width, half height, middle]
	var rings := [[-l * 1.12, 0.06, 0.05, y - h * 0.42], [-l * 1.04, w * 0.42, h * 0.36, y - h * 0.4], [-l * 0.86, w * 0.76, h * 0.66, y - h * 0.24], [-l * 0.55, w * 0.98, h * 0.94, y - h * 0.04], [-l * 0.2, w, h, y],
		[l * 0.45, w, h, y], [l * 0.78, w * 0.8, h * 0.78, y + h * 0.18], [l * 1.06, w * 0.42, h * 0.46, y + h * 0.4]]
	var ring := func(a: Array, g: float) -> Vector3:
		var c := cos(g)
		var sn := sin(g)
		return Vector3(signf(c) * pow(absf(c), 0.72) * float(a[1]), float(a[3]) + signf(sn) * pow(absf(sn), 0.72) * float(a[2]), a[0])
	var skin := func(m: MeshBuilder, a: Array, b: Array, g0: float, g1: float, n: int, off: float) -> void:
		for k in n:
			var u0 := lerpf(g0, g1, float(k) / n)
			var u1 := lerpf(g0, g1, float(k + 1) / n)
			var p := [ring.call(a, u0), ring.call(a, u1), ring.call(b, u1), ring.call(b, u0)]
			var mid := (u0 + u1) * 0.5
			var nn := Vector3(cos(mid) * h, sin(mid) * w, 0).normalized()
			for t in 4:
				p[t] = (p[t] as Vector3) + nn * off
			if ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).dot(nn) > 0.0:
				p.reverse()
			m.add_quad(p[0], p[1], p[2], p[3], nn)
	for i in rings.size() - 1:
		_part(mb, 0)
		skin.call(mb, rings[i], rings[i + 1], -0.35, PI + 0.35, 12, 0.0)
		_part(mb, 0, true)                          # (the belly in the second colour)
		skin.call(mb, rings[i], rings[i + 1], PI + 0.35, TAU - 0.35, 6, 0.0)
	# the windscreen over the nose and the windows of the doors
	for i2: int in [1, 2]:
		skin.call(glass, rings[i2], rings[i2 + 1], 0.22, PI - 0.22, 8, 0.012)
	var nw := maxi(int(l * 1.0 / 0.9), 1)
	for sd: float in [-1.0, 1.0]:
		for k2 in nw + 1:
			var z0 := lerpf(-l * 0.5, l * 0.5, float(k2) / (nw + 1)) + 0.07
			var z1 := lerpf(-l * 0.5, l * 0.5, float(k2 + 1) / (nw + 1)) - 0.07
			var a0 := [z0, w, h, y]
			var a1 := [z1, w, h, y]
			var g2 := [0.14, 0.62] if sd > 0.0 else [PI - 0.62, PI - 0.14]
			skin.call(glass, a0, a1, g2[0], g2[1], 2, 0.014)
	# the engines on the roof and the mast
	_part(mb, 0, true)
	if q.get("eng", false):
		mb.add_sphere(Vector3(0, y + h * 0.95, l * 0.28), Vector3(w * 0.66, h * 0.42, l * 0.72), 12, 6)
		_part(mb, 1)
		for sd2: float in [-1.0, 1.0]:
			mb.add_cylinder(Vector3(sd2 * w * 0.42, y + h * 1.0, l * 0.7), Vector3(sd2 * w * 0.5, y + h * 1.05, l * 1.05), 0.17, 0.2, 8)
	_part(mb, 1)
	var top := y + h * (1.32 if q.get("eng", false) else 0.95) + float(q["mast"])
	mb.add_cylinder(Vector3(0, y + h * 0.8, 0.05), Vector3(0, top, 0.05), 0.13, 0.1, 8)
	# the tail
	var by := y + h * 0.4
	var ze := l + boom
	_part(mb, 0)
	mb.add_cylinder(Vector3(0, by, l * 0.85), Vector3(0, by + 0.16, ze), h * 0.42, 0.14, 10)
	_part(mb, 0, true)
	mb.add_box(Vector3(-0.06, by, ze - 0.75), Vector3(0.06, by + 1.35, ze + 0.1))
	mb.add_box(Vector3(-w * 1.05, by + 0.02, ze - 1.75), Vector3(w * 1.05, by + 0.09, ze - 1.2))
	var tp := Vector3(0.16, by + 0.72, ze - 0.05)
	if q.get("fan", false):
		_part(mb, 1)
		mb.add_cylinder(Vector3(-0.17, by + 0.42, ze + 0.12), Vector3(0.17, by + 0.42, ze + 0.12), 0.66, 0.66, 16)
		tp = Vector3(0.2, by + 0.42, ze + 0.12)
	# skids or wheels
	_part(mb, 1)
	var low := y - h
	if q.get("wheels", false):
		for wh: Vector3 in [Vector3(0, 0, -l * 0.72), Vector3(-w * 1.02, 0, l * 0.62), Vector3(w * 1.02, 0, l * 0.62)]:
			mb.add_cylinder(wh + Vector3(-0.11, 0.24, 0), wh + Vector3(0.11, 0.24, 0), 0.24, 0.24, 12)
			mb.add_box(wh + Vector3(-0.05, 0.24, -0.06), Vector3(wh.x + 0.05, low + 0.35, wh.z + 0.06))
	else:
		for sd3: float in [-1.0, 1.0]:
			mb.add_cylinder(Vector3(sd3 * w * 1.02, 0.07, -l * 0.85), Vector3(sd3 * w * 1.02, 0.07, l * 0.75), 0.055, 0.055, 7)
			mb.add_cylinder(Vector3(sd3 * w * 1.02, 0.07, -l * 0.85), Vector3(sd3 * w * 1.02, 0.2, -l * 1.0), 0.055, 0.045, 7)
			for zz: float in [-l * 0.42, l * 0.42]:
				mb.add_cylinder(Vector3(sd3 * w * 1.02, 0.07, zz), Vector3(sd3 * w * 0.55, low + 0.12, zz), 0.045, 0.045, 6)
	lights.col = Color(1, 0, 0)
	lights.add_sphere(Vector3(0, by + 1.4, ze - 0.3), Vector3(0.08, 0.08, 0.08), 6, 3)
	lights.add_sphere(Vector3(0, low - 0.02, 0.3), Vector3(0.1, 0.06, 0.1), 6, 3)
	var mesh := mb.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	var rr: float = q["r"]
	var rotor := MeshBuilder.new()
	_part(rotor, 1)
	for k3 in int(q["n"]):
		var a2 := TAU * k3 / int(q["n"])
		rotor.add_box_t(Transform3D(Basis(Vector3.UP, a2), Vector3(cos(a2) * rr * 0.5, 0, -sin(a2) * rr * 0.5)), Vector3(rr, 0.045, 0.24))
	rotor.add_cylinder(Vector3(0, -0.1, 0), Vector3(0, 0.12, 0), 0.24, 0.2, 10)
	var tail := MeshBuilder.new()
	_part(tail, 1)
	var tr := 0.55 if q.get("fan", false) else 0.8
	tail.add_box(Vector3(-0.03, -tr, -0.07), Vector3(0.03, tr, 0.07))
	tail.add_box(Vector3(-0.03, -0.07, -tr), Vector3(0.03, 0.07, tr))
	return {"body": mesh, "wheels": [], "seat": Vector3(-w * 0.42, y - h * 0.42, -l * 0.42), "exit": Vector3(-w - 0.95, 0.2, 0.0), "size": Vector3(w * 2.0, y + h * 0.85, l * 2.0),
		"center_y": (y + h * 0.85) * 0.5 + 0.03, "lod": mesh, "rotor": rotor.commit(null, paint_mat()), "rotor_pos": Vector3(0, top, 0.05),
		"tail_rotor": tail.commit(null, paint_mat()), "tail_pos": tp, "head_y": y - h * 0.05}

static func _plane(s: Dictionary) -> Dictionary:
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	_part(mb, 0)
	mb.add_cylinder(Vector3(0, 1.5, -3.6), Vector3(0, 1.5, 1.5), 0.55, 0.62, 12)
	mb.add_cylinder(Vector3(0, 1.5, 1.5), Vector3(0, 1.75, 5.0), 0.62, 0.16, 12)
	mb.add_sphere(Vector3(0, 1.5, -3.6), Vector3(0.55, 0.55, 0.6), 10, 6)
	_part(mb, 0, true)
	mb.add_box(Vector3(-5.5, 1.75, -1.3), Vector3(5.5, 1.85, 0.2))           # main wing (high wing)
	mb.add_box(Vector3(-1.9, 1.7, 4.2), Vector3(1.9, 1.76, 5.0))             # tailplane
	mb.add_box(Vector3(-0.05, 1.75, 4.1), Vector3(0.05, 3.1, 5.0))           # fin
	var legs := MeshBuilder.new()
	_part(legs, 1)
	for sd: float in [-1.0, 1.0]:
		legs.add_cylinder(Vector3(sd * 0.3, 1.1, -0.2), Vector3(sd * 1.0, 0.35, -0.2), 0.04, 0.04, 5)
	legs.add_cylinder(Vector3(0, 1.0, -2.8), Vector3(0, 0.35, -2.8), 0.04, 0.04, 5)
	glass.add_sphere(Vector3(0, 2.0, -1.9), Vector3(0.48, 0.35, 0.8), 10, 5)
	lights.col = Color(0, 0, 0)
	lights.add_box(Vector3(-5.2, 1.7, -1.35), Vector3(-4.9, 1.8, -1.3))
	lights.add_box(Vector3(4.9, 1.7, -1.35), Vector3(5.2, 1.8, -1.3))
	var mesh := mb.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	var prop := MeshBuilder.new()
	_part(prop, 1)
	prop.add_box(Vector3(-0.08, -1.0, -0.03), Vector3(0.08, 1.0, 0.03))
	var wheels := [{"pos": Vector3(-1.0, 0.75, -0.2), "steer": false, "drive": false, "r": 0.3}, {"pos": Vector3(1.0, 0.75, -0.2), "steer": false, "drive": false, "r": 0.3},
		{"pos": Vector3(0, 0.75, -2.8), "steer": true, "drive": false, "r": 0.25}]
	return {"body": mesh, "wheel": _wheel_mesh(0.3, 0.15), "wheels": wheels, "seat": Vector3(0, 1.15, -1.8), "exit": Vector3(-1.6, 0.2, -1.5),
		"size": Vector3(2.0, 1.5, 9.0), "center_y": 1.4, "lod": mesh, "legs": legs.commit(null, paint_mat()), "prop": prop.commit(null, paint_mat()), "prop_pos": Vector3(0, 1.5, -4.25), "head_y": 1.5}

# ===================================================================== real cars: bodies & details
## proportions per body type (fractions of length from the front / of total height)
const BODY := {
	"hatch": {"hood": 0.27, "rf": 0.42, "rr": 0.82, "nose": 0.50, "belt": 0.60, "tail": "hatch", "deck": 0.62},
	"sedan": {"hood": 0.30, "rf": 0.43, "rr": 0.68, "nose": 0.48, "belt": 0.60, "tail": "notch", "tx": 0.84, "deck": 0.62},
	"sport_sedan": {"hood": 0.32, "rf": 0.45, "rr": 0.69, "nose": 0.45, "belt": 0.58, "tail": "notch", "tx": 0.86, "deck": 0.61},
	"luxury": {"hood": 0.37, "rf": 0.49, "rr": 0.74, "nose": 0.62, "belt": 0.63, "tail": "notch", "tx": 0.87, "deck": 0.65},
	"fastback": {"hood": 0.31, "rf": 0.44, "rr": 0.62, "nose": 0.44, "belt": 0.57, "tail": "fast", "tx": 0.95, "deck": 0.58},
	"wagon": {"hood": 0.30, "rf": 0.43, "rr": 0.91, "nose": 0.46, "belt": 0.60, "tail": "wagon", "deck": 0.62},
	"coupe": {"hood": 0.40, "rf": 0.53, "rr": 0.70, "nose": 0.42, "belt": 0.56, "tail": "fast", "tx": 0.93, "deck": 0.57},
	"roadster": {"hood": 0.42, "rf": 0.56, "rr": 0.70, "nose": 0.45, "belt": 0.62, "tail": "notch", "tx": 0.80, "deck": 0.62},
	"rear911": {"hood": 0.30, "rf": 0.44, "rr": 0.61, "nose": 0.40, "belt": 0.57, "tail": "fast", "tx": 0.97, "deck": 0.52},
	"mid": {"hood": 0.25, "rf": 0.37, "rr": 0.55, "nose": 0.34, "belt": 0.54, "tail": "mid", "tx": 0.72, "deck": 0.50},
	"wedge": {"hood": 0.22, "rf": 0.38, "rr": 0.55, "nose": 0.28, "belt": 0.52, "tail": "mid", "tx": 0.74, "deck": 0.50},
	"hyper": {"hood": 0.26, "rf": 0.38, "rr": 0.56, "nose": 0.33, "belt": 0.54, "tail": "mid", "tx": 0.75, "deck": 0.52},
	"proto": {"hood": 0.31, "rf": 0.42, "rr": 0.52, "nose": 0.32, "belt": 0.58, "tail": "mid", "tx": 0.80, "deck": 0.52},
	"suv": {"hood": 0.28, "rf": 0.38, "rr": 0.92, "nose": 0.62, "belt": 0.60, "tail": "box", "deck": 0.62},
	"suv_coupe": {"hood": 0.29, "rf": 0.40, "rr": 0.74, "nose": 0.58, "belt": 0.58, "tail": "fast", "tx": 0.96, "deck": 0.62},
	"boxy": {"hood": 0.26, "rf": 0.32, "rr": 0.97, "nose": 0.67, "belt": 0.60, "tail": "box", "deck": 0.64},
	"pickup": {"hood": 0.30, "rf": 0.37, "rr": 0.53, "nose": 0.64, "belt": 0.60, "tail": "pickup", "tx": 0.56, "deck": 0.58},
}

static func _body_profile(s: Dictionary, L: float, H: float, c: float) -> Dictionary:
	var body := String(s["body"])
	var r := L * 0.5
	var X := func(f: float) -> float: return r - f * L
	if body == "cyber":
		var yl := func(f: float) -> float: return H * (0.5 + 0.12 * f)
		var low := PackedVector2Array([Vector2(X.call(0.01), c), Vector2(r, c + 0.12), Vector2(r, yl.call(0.0)), Vector2(-r, yl.call(1.0)),
			Vector2(-r, c + 0.28), Vector2(X.call(0.99), c)])
		var cab := PackedVector2Array([Vector2(X.call(0.2), yl.call(0.2)), Vector2(X.call(0.45), H), Vector2(X.call(0.48), H), Vector2(X.call(0.8), yl.call(0.8))])
		return {"lower": low, "cabin": cab, "belt": yl.call(0.5), "nose_y": yl.call(0.0), "tail_y": yl.call(1.0), "deck_y": yl.call(1.0), "rr_x": X.call(0.48), "hood_x": X.call(0.2)}
	var b: Dictionary = BODY.get(body, BODY["sedan"])
	if s.has("shape"):       # the player's own proportions
		b = b.duplicate()
		b.merge(s["shape"], true)
	var hn: float = maxf(float(b["nose"]) * H, c + 0.28)
	var hb: float = maxf(float(b["belt"]) * H, hn + 0.04)
	var hd: float = maxf(float(b["deck"]) * H, c + 0.3)
	var hood: float = b["hood"]
	var rf: float = b["rf"]
	var rr: float = b["rr"]
	var tx: float = float(b.get("tx", 0.97))
	var tail := String(b["tail"])
	var low := PackedVector2Array([Vector2(X.call(0.015), c), Vector2(r, c + 0.12), Vector2(r, hn - 0.07), Vector2(X.call(0.045), hn), Vector2(X.call(hood), hb)])
	var tail_y := hd
	match tail:
		"notch":
			low.append(Vector2(X.call(tx), hd))
			low.append(Vector2(X.call(0.985), hd - 0.02))
			tail_y = hd - 0.02
		"fast":
			low.append(Vector2(X.call(tx), hd))
			tail_y = hd - 0.04
		"mid":
			low.append(Vector2(X.call(rr + 0.06), hb + 0.03))
			low.append(Vector2(X.call(tx), hd))
			low.append(Vector2(X.call(0.99), hd - 0.03))
			tail_y = hd - 0.03
		"pickup":
			low.append(Vector2(X.call(0.99), hd))
			tail_y = hd
		_:
			low.append(Vector2(X.call(0.99), hb + 0.02))
			tail_y = hb + 0.02
	low.append(Vector2(-r, tail_y - 0.1))
	low.append(Vector2(-r, c + 0.2))
	low.append(Vector2(X.call(0.985), c))
	var cab := PackedVector2Array([Vector2(X.call(hood), hb), Vector2(X.call(rf), H), Vector2(X.call(rr), H)])
	match tail:
		"notch", "fast":
			cab.append(Vector2(X.call(tx), hd))
		"mid":
			cab.append(Vector2(X.call(rr + 0.12), hb + 0.02))
		"pickup":
			cab.append(Vector2(X.call(rr + 0.02), hb))
		"wagon":
			cab.append(Vector2(X.call(0.985), hb + 0.05))
		"box":
			cab.append(Vector2(X.call(0.995), hb))
		_:
			cab.append(Vector2(X.call(0.97), hb + 0.02))
	return {"lower": low, "cabin": cab, "belt": hb, "nose_y": hn, "tail_y": tail_y, "deck_y": hd, "rr_x": X.call(rr), "hood_x": X.call(hood)}

static func _disc(mb: MeshBuilder, x: float, y: float, z: float, rad: float, depth: float) -> void:
	mb.add_cylinder(Vector3(x, y, z), Vector3(x, y, z + depth), rad, rad, 10, true)

## grille, lamps, wings, scoops, intakes, rails, spare wheel, exhausts — returns the headlamp height
static func _real_details(paint: MeshBuilder, lights: MeshBuilder, s: Dictionary, pr: Dictionary, L: float, W: float, H: float, c: float) -> float:
	var fz := -L * 0.5 - 0.02
	var rz := L * 0.5 + 0.02
	var ny: float = pr["nose_y"]
	var ty: float = pr["tail_y"]
	var hl := clampf(ny - 0.1, c + 0.18, maxf(ny - 0.05, c + 0.18))
	var tl := clampf(ty - 0.12, c + 0.22, maxf(ty - 0.05, c + 0.22))
	var body := String(s.get("body", ""))
	# --- grille
	var g := String(s.get("grille", "mesh"))
	_part(paint, 1)
	match g:
		"kidney":
			for sx: float in [-1.0, 1.0]:
				_part(paint, 2)
				paint.add_box(Vector3(sx * 0.03 - (0.0 if sx > 0 else 0.26), c + 0.18, fz - 0.02), Vector3(sx * 0.03 + (0.26 if sx > 0 else 0.0), hl + 0.02, fz + 0.04))
				_part(paint, 1)
				paint.add_box(Vector3(sx * 0.05 - (0.0 if sx > 0 else 0.22), c + 0.21, fz - 0.03), Vector3(sx * 0.05 + (0.22 if sx > 0 else 0.0), hl - 0.01, fz))
			paint.add_box(Vector3(-W * 0.36, c + 0.04, fz - 0.01), Vector3(W * 0.36, c + 0.14, fz + 0.03))
		"frame":
			_part(paint, 2)
			paint.add_box(Vector3(-W * 0.23, c + 0.06, fz - 0.02), Vector3(W * 0.23, hl + 0.03, fz + 0.03))
			_part(paint, 1)
			paint.add_box(Vector3(-W * 0.21, c + 0.08, fz - 0.03), Vector3(W * 0.21, hl + 0.01, fz))
		"upright", "upright_mesh":
			_part(paint, 2)
			var gw := W * (0.17 if g == "upright" else 0.2)
			paint.add_box(Vector3(-gw, c + 0.16, fz - 0.06), Vector3(gw, ny + (0.04 if g == "upright" else -0.02), fz + 0.03))
			_part(paint, 1)
			if g == "upright":
				for k in 6:
					var x := -gw + 0.04 + k * (gw * 2.0 - 0.08) / 5.0
					paint.add_box(Vector3(x - 0.012, c + 0.2, fz - 0.07), Vector3(x + 0.012, ny - 0.02, fz - 0.055))
			else:
				paint.add_box(Vector3(-gw + 0.03, c + 0.19, fz - 0.07), Vector3(gw - 0.03, ny - 0.05, fz - 0.05))
			paint.add_box(Vector3(-W * 0.4, c + 0.04, fz - 0.01), Vector3(W * 0.4, c + 0.13, fz + 0.03))
		"bar", "star":
			paint.add_box(Vector3(-W * 0.3, hl - 0.13, fz - 0.02), Vector3(W * 0.3, hl + 0.03, fz + 0.03))
			_part(paint, 2)
			paint.add_box(Vector3(-W * 0.3, hl - 0.06, fz - 0.035), Vector3(W * 0.3, hl - 0.035, fz))
			if g == "star":
				_disc(paint, 0.0, hl - 0.05, fz - 0.05, 0.08, 0.03)
			_part(paint, 1)
			paint.add_box(Vector3(-W * 0.34, c + 0.04, fz - 0.01), Vector3(W * 0.34, c + 0.16, fz + 0.03))
		"tiger":
			_part(paint, 2)
			paint.add_box(Vector3(-W * 0.2, hl - 0.1, fz - 0.02), Vector3(W * 0.2, hl + 0.03, fz + 0.03))
			_part(paint, 1)
			paint.add_box(Vector3(-W * 0.18, hl - 0.08, fz - 0.03), Vector3(W * 0.18, hl + 0.01, fz))
			paint.add_box(Vector3(-W * 0.34, c + 0.04, fz - 0.01), Vector3(W * 0.34, c + 0.15, fz + 0.03))
		"trident":
			paint.add_box(Vector3(-W * 0.19, c + 0.12, fz - 0.02), Vector3(W * 0.19, hl + 0.02, fz + 0.03))
			_part(paint, 2)
			for k in 5:
				var x2 := -W * 0.16 + k * W * 0.08
				paint.add_box(Vector3(x2 - 0.01, c + 0.14, fz - 0.035), Vector3(x2 + 0.01, hl, fz - 0.02))
		"horseshoe":
			_part(paint, 2)
			paint.add_box(Vector3(-W * 0.1, c + 0.08, fz - 0.03), Vector3(W * 0.1, ny - 0.03, fz + 0.03))
			_part(paint, 1)
			paint.add_box(Vector3(-W * 0.08, c + 0.1, fz - 0.04), Vector3(W * 0.08, ny - 0.06, fz - 0.02))
			paint.add_box(Vector3(-W * 0.42, c + 0.05, fz - 0.01), Vector3(-W * 0.14, c + 0.2, fz + 0.03))
			paint.add_box(Vector3(W * 0.14, c + 0.05, fz - 0.01), Vector3(W * 0.42, c + 0.2, fz + 0.03))
		"aston":
			paint.add_box(Vector3(-W * 0.26, c + 0.08, fz - 0.02), Vector3(W * 0.26, hl + 0.0, fz + 0.03))
			_part(paint, 2)
			for k in 3:
				var y2 := c + 0.12 + k * (hl - c - 0.14) / 2.0
				paint.add_box(Vector3(-W * 0.25, y2 - 0.008, fz - 0.035), Vector3(W * 0.25, y2 + 0.008, fz - 0.02))
		"none":
			paint.add_box(Vector3(-W * 0.26, c + 0.05, fz - 0.01), Vector3(W * 0.26, c + 0.13, fz + 0.03))
		_:   # "mesh": wide low intake (+ upper grille on taller noses)
			paint.add_box(Vector3(-W * 0.36, c + 0.05, fz - 0.015), Vector3(W * 0.36, c + 0.2, fz + 0.03))
			if hl - c > 0.42:
				paint.add_box(Vector3(-W * 0.24, hl - 0.12, fz - 0.015), Vector3(W * 0.24, hl + 0.02, fz + 0.03))
	# --- headlamps & front indicators (lights shader: 0 head, 0.2 tail, 0.4/0.6 indicators, 0.8 reverse)
	var lt := String(s.get("lights", "slim"))
	for sx: float in [-1.0, 1.0]:
		lights.col = Color(0.0, 0, 0)
		match lt:
			"round":
				_disc(lights, sx * W * 0.34, hl, fz - 0.03, 0.11, 0.05)
			"quad":
				_disc(lights, sx * W * 0.38, hl, fz - 0.03, 0.08, 0.05)
				_disc(lights, sx * W * 0.27, hl - 0.01, fz - 0.03, 0.06, 0.05)
			"strip":
				if sx > 0.0:
					lights.add_box(Vector3(-W * 0.47, ny - 0.05, fz - 0.03), Vector3(W * 0.47, ny - 0.02, fz + 0.02))
			"none":
				pass
			_:
				var lh := 0.05 if body in ["mid", "wedge", "hyper", "coupe", "rear911"] else 0.075
				lights.add_box(Vector3(sx * W * 0.36 - 0.19, hl - lh, fz - 0.01), Vector3(sx * W * 0.36 + 0.19, hl + lh, fz + 0.05))
		lights.col = Color(0.4 if sx < 0 else 0.6, 0, 0)
		lights.add_box(Vector3(sx * W * 0.47 - 0.04, hl - 0.04, fz + 0.03), Vector3(sx * W * 0.47 + 0.04, hl + 0.03, fz + 0.09))
	# --- tail lamps, rear indicators, reverse
	var tt := String(s.get("tail", "split"))
	lights.col = Color(0.2, 0, 0)
	match tt:
		"bar":
			lights.add_box(Vector3(-W * 0.46, tl - 0.03, rz - 0.06), Vector3(W * 0.46, tl + 0.04, rz))
		"round":
			for sx2: float in [-1.0, 1.0]:
				_disc(lights, sx2 * W * 0.38, tl, rz - 0.05, 0.075, 0.06)
				_disc(lights, sx2 * W * 0.24, tl, rz - 0.05, 0.075, 0.06)
		"vertical":
			for sx3: float in [-1.0, 1.0]:
				lights.add_box(Vector3(sx3 * W * 0.45 - 0.05, tl - 0.25, rz - 0.06), Vector3(sx3 * W * 0.45 + 0.05, tl + 0.06, rz))
		"none":
			pass
		_:
			for sx4: float in [-1.0, 1.0]:
				lights.add_box(Vector3(sx4 * W * 0.37 - 0.17, tl - 0.05, rz - 0.06), Vector3(sx4 * W * 0.37 + 0.17, tl + 0.05, rz))
	for sx5: float in [-1.0, 1.0]:
		lights.col = Color(0.4 if sx5 < 0 else 0.6, 0, 0)
		lights.add_box(Vector3(sx5 * W * 0.47 - 0.04, tl - 0.09, rz - 0.05), Vector3(sx5 * W * 0.47 + 0.04, tl - 0.05, rz + 0.005))
		lights.col = Color(0.8, 0, 0)
		lights.add_box(Vector3(sx5 * W * 0.14 - 0.05, tl - 0.08, rz - 0.04), Vector3(sx5 * W * 0.14 + 0.05, tl - 0.04, rz + 0.005))
	# --- rear wing / ducktail / lip
	var deck: float = pr["deck_y"]
	match String(s.get("wing", "")):
		"big":
			_part(paint, 1)
			for sx6: float in [-1.0, 1.0]:
				paint.add_box(Vector3(sx6 * W * 0.3 - 0.03, deck - 0.02, L * 0.5 - 0.42), Vector3(sx6 * W * 0.3 + 0.03, deck + 0.34, L * 0.5 - 0.3))
				paint.add_box(Vector3(sx6 * W * 0.46 - 0.015, deck + 0.22, L * 0.5 - 0.5), Vector3(sx6 * W * 0.46 + 0.015, deck + 0.42, L * 0.5 - 0.15))
			paint.add_box(Vector3(-W * 0.46, deck + 0.32, L * 0.5 - 0.5), Vector3(W * 0.46, deck + 0.38, L * 0.5 - 0.16))
		"small":
			_part(paint, 0)
			paint.add_box(Vector3(-W * 0.42, deck - 0.01, L * 0.5 - 0.3), Vector3(W * 0.42, deck + 0.09, L * 0.5 - 0.06))
		"lip":
			_part(paint, 1)
			paint.add_box(Vector3(-W * 0.38, deck - 0.01, L * 0.5 - 0.16), Vector3(W * 0.38, deck + 0.04, L * 0.5 - 0.04))
	# --- hood scoop / power bulge
	var hood_z := -float(pr.get("hood_x", 0.0))
	if s.get("scoop", false):
		_part(paint, 0)
		paint.add_box(Vector3(-W * 0.14, ny - 0.02, -L * 0.5 + 0.45), Vector3(W * 0.14, ny + 0.07, hood_z - 0.15))
		_part(paint, 1)
		paint.add_box(Vector3(-W * 0.1, ny + 0.02, -L * 0.5 + 0.43), Vector3(W * 0.1, ny + 0.06, -L * 0.5 + 0.47))
	# --- side intakes (mid-engine)
	if s.get("intakes", false):
		_part(paint, 1)
		var z0 := -float(pr["rr_x"]) - 0.1
		for sx7: float in [-1.0, 1.0]:
			paint.add_box(Vector3(sx7 * W * 0.5 - (0.02 if sx7 > 0 else 0.0), c + 0.18, z0), Vector3(sx7 * W * 0.5 + (0.0 if sx7 > 0 else 0.02), float(pr["belt"]) - 0.06, z0 + 0.55))
	# --- roof rails
	if s.get("rails", false):
		_part(paint, 2)
		var rz0 := -L * 0.5 + L * float(BODY.get(body, BODY["suv"])["rf"]) + 0.15
		var rz1 := -L * 0.5 + L * float(BODY.get(body, BODY["suv"])["rr"]) - 0.1
		for sx8: float in [-1.0, 1.0]:
			paint.add_box(Vector3(sx8 * W * 0.36 - 0.025, H, rz0), Vector3(sx8 * W * 0.36 + 0.025, H + 0.06, rz1))
	# --- spare wheel on the tailgate
	if s.get("spare", false):
		_part(paint, 3)
		paint.add_cylinder(Vector3(0, (c + ty) * 0.5 + 0.1, rz), Vector3(0, (c + ty) * 0.5 + 0.1, rz + 0.26), float(s["wr"]) * 0.95, float(s["wr"]) * 0.95, 10, true)
	# --- flared fenders (off-roaders)
	if s.get("fenders", false):
		_part(paint, 1)
		var wb := L * 0.62
		for az: float in [-wb * 0.5, wb * 0.5]:
			for sx9: float in [-1.0, 1.0]:
				paint.add_box(Vector3(sx9 * W * 0.5 - (0.06 if sx9 < 0 else -0.0), float(s["wr"]) * 1.6, az - float(s["wr"]) * 1.25), Vector3(sx9 * W * 0.5 + (0.06 if sx9 > 0 else 0.0), float(s["wr"]) * 2.0, az + float(s["wr"]) * 1.25))
	# --- exhausts
	_part(paint, 2)
	match String(s.get("exhaust", "")):
		"quad":
			for xq: float in [-0.42, -0.3, 0.3, 0.42]:
				paint.add_cylinder(Vector3(xq * W, c + 0.12, rz - 0.06), Vector3(xq * W, c + 0.12, rz + 0.04), 0.045, 0.045, 8, true)
		"center":
			for xc: float in [-0.07, 0.07]:
				paint.add_cylinder(Vector3(xc, c + 0.16, rz - 0.06), Vector3(xc, c + 0.16, rz + 0.04), 0.05, 0.05, 8, true)
	return hl
