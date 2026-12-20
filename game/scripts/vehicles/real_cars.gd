class_name RealCars
extends RefCounted
## Real car makes and models (names, approximate real dimensions and published performance/prices).
## Bodies are procedural low-poly stylisations (proportions, grille, lamps, wings…), not licensed replicas;
## no manufacturer logos are used. Brand and model names are trademarks of their respective owners.
##
## Row: [id, brand, model, body, length, width, height, hp, kg, top km/h, 0-100 s, price $, drive, features]
## body: hatch, sedan, sport_sedan, fastback, wagon, coupe, rear911, roadster, mid, wedge, hyper, suv,
##       suv_coupe, boxy, pickup, cyber, luxury, van

const CARS := [
	# --- BMW
	["bmw_330i", "BMW", "330i", "sedan", 4.71, 1.83, 1.44, 255, 1600, 250, 5.8, 45000, "rwd", {"grille": "kidney"}],
	["bmw_m3", "BMW", "M3 Competition", "sport_sedan", 4.79, 1.90, 1.43, 510, 1730, 290, 3.5, 78000, "awd", {"grille": "kidney", "exhaust": "quad"}],
	["bmw_m4", "BMW", "M4 Competition", "coupe", 4.80, 1.89, 1.39, 510, 1725, 290, 3.4, 82000, "rwd", {"grille": "kidney", "exhaust": "quad", "wing": "lip"}],
	["bmw_m5", "BMW", "M5", "sport_sedan", 5.10, 1.97, 1.47, 617, 1940, 305, 3.3, 110000, "awd", {"grille": "kidney", "exhaust": "quad"}],
	["bmw_x5", "BMW", "X5 xDrive40i", "suv", 4.92, 2.00, 1.75, 375, 2200, 250, 5.4, 66000, "awd", {"grille": "kidney", "rails": true}],
	["bmw_i8", "BMW", "i8", "mid", 4.69, 1.94, 1.29, 369, 1535, 250, 4.4, 148000, "awd", {"grille": "kidney", "intakes": true}],
	# --- Mercedes-Benz
	["mb_c300", "Mercedes-Benz", "C 300 (C-Class)", "sedan", 4.75, 1.82, 1.44, 255, 1650, 250, 6.0, 48000, "rwd", {"grille": "star"}],
	["mb_e350", "Mercedes-Benz", "E 350 (E-Class)", "sedan", 4.95, 1.88, 1.47, 255, 1800, 250, 6.2, 62000, "rwd", {"grille": "star"}],
	["mb_g63", "Mercedes-AMG", "G 63 (G-Class)", "boxy", 4.87, 1.98, 1.97, 577, 2560, 220, 4.5, 180000, "awd", {"grille": "bar", "lights": "round", "spare": true, "fenders": true}],
	["mb_amg_gt", "Mercedes-AMG", "AMG GT 63", "coupe", 4.54, 1.94, 1.29, 577, 1650, 315, 3.6, 135000, "rwd", {"grille": "bar", "exhaust": "quad"}],
	["mb_sl63", "Mercedes-AMG", "SL 63", "roadster", 4.70, 1.92, 1.35, 577, 1900, 315, 3.6, 180000, "awd", {"grille": "bar"}],
	# --- Audi
	["audi_a4", "Audi", "A4", "sedan", 4.76, 1.85, 1.43, 261, 1650, 250, 5.6, 42000, "awd", {"grille": "frame", "tail": "bar"}],
	["audi_rs6", "Audi", "RS 6 Avant", "wagon", 4.99, 1.95, 1.46, 591, 2075, 305, 3.6, 121000, "awd", {"grille": "frame", "tail": "bar", "rails": true, "fenders": true}],
	["audi_rs7", "Audi", "RS 7 Sportback", "fastback", 5.01, 1.95, 1.42, 591, 2065, 305, 3.6, 127000, "awd", {"grille": "frame", "tail": "bar"}],
	["audi_r8", "Audi", "R8 V10", "mid", 4.43, 1.94, 1.24, 602, 1595, 330, 3.1, 158000, "awd", {"grille": "frame", "intakes": true}],
	["audi_q7", "Audi", "Q7", "suv", 5.06, 1.97, 1.74, 335, 2200, 250, 5.7, 60000, "awd", {"grille": "frame", "tail": "bar", "rails": true}],
	["audi_etron_gt", "Audi", "RS e-tron GT", "fastback", 4.99, 1.96, 1.41, 637, 2350, 250, 3.3, 147000, "awd", {"grille": "frame", "tail": "bar", "ev": true}],
	# --- Porsche (911 Turbo S = "vesper")
	["porsche_911", "Porsche", "911 Carrera", "rear911", 4.52, 1.85, 1.30, 379, 1505, 293, 4.2, 115000, "rwd", {"grille": "none", "lights": "round", "tail": "bar", "exhaust": "center"}],
	["porsche_gt3rs", "Porsche", "911 GT3 RS", "rear911", 4.57, 1.90, 1.32, 518, 1450, 296, 3.2, 242000, "rwd", {"grille": "none", "lights": "round", "tail": "bar", "wing": "big"}],
	["porsche_cayenne", "Porsche", "Cayenne", "suv", 4.93, 1.98, 1.70, 348, 2050, 248, 5.9, 82000, "awd", {"grille": "mesh", "tail": "bar", "rails": true}],
	["porsche_panamera", "Porsche", "Panamera", "fastback", 5.05, 1.94, 1.42, 348, 1900, 272, 5.1, 100000, "awd", {"grille": "mesh", "tail": "bar"}],
	["porsche_taycan", "Porsche", "Taycan Turbo S", "fastback", 4.96, 1.97, 1.38, 750, 2300, 260, 2.8, 190000, "awd", {"grille": "none", "tail": "bar", "ev": true}],
	["porsche_718", "Porsche", "718 Cayman GT4", "mid", 4.46, 1.80, 1.27, 414, 1420, 304, 4.4, 105000, "rwd", {"grille": "mesh", "wing": "small", "intakes": true}],
	# --- Lamborghini (Aventador SVJ = "phantom")
	["lambo_huracan", "Lamborghini", "Huracán EVO", "wedge", 4.52, 1.93, 1.17, 631, 1422, 325, 2.9, 262000, "awd", {"grille": "mesh", "intakes": true, "exhaust": "center"}],
	["lambo_revuelto", "Lamborghini", "Revuelto", "wedge", 4.95, 2.27, 1.16, 1001, 1772, 350, 2.5, 608000, "awd", {"grille": "mesh", "intakes": true, "wing": "small"}],
	["lambo_urus", "Lamborghini", "Urus", "suv_coupe", 5.11, 2.02, 1.64, 657, 2200, 305, 3.5, 233000, "awd", {"grille": "mesh", "fenders": true}],
	["lambo_countach", "Lamborghini", "Countach LPI 800-4", "wedge", 4.87, 2.10, 1.14, 802, 1595, 355, 2.8, 2640000, "awd", {"grille": "mesh", "intakes": true}],
	# --- Ferrari
	["ferrari_488", "Ferrari", "488 GTB", "mid", 4.57, 1.95, 1.21, 661, 1475, 330, 3.0, 252000, "rwd", {"grille": "mesh", "intakes": true, "tail": "round"}],
	["ferrari_f8", "Ferrari", "F8 Tributo", "mid", 4.61, 1.98, 1.21, 710, 1435, 340, 2.9, 280000, "rwd", {"grille": "mesh", "intakes": true, "tail": "round"}],
	["ferrari_sf90", "Ferrari", "SF90 Stradale", "mid", 4.71, 1.97, 1.19, 986, 1570, 340, 2.5, 510000, "awd", {"grille": "mesh", "intakes": true, "tail": "bar"}],
	["ferrari_296", "Ferrari", "296 GTB", "mid", 4.57, 1.96, 1.19, 818, 1470, 330, 2.9, 322000, "rwd", {"grille": "mesh", "intakes": true, "tail": "bar"}],
	["ferrari_roma", "Ferrari", "Roma", "coupe", 4.66, 1.97, 1.30, 612, 1570, 320, 3.4, 222000, "rwd", {"grille": "mesh", "tail": "round"}],
	["ferrari_purosangue", "Ferrari", "Purosangue", "suv_coupe", 4.97, 2.03, 1.59, 715, 2033, 310, 3.3, 400000, "awd", {"grille": "mesh"}],
	["ferrari_laferrari", "Ferrari", "LaFerrari", "hyper", 4.70, 1.99, 1.12, 950, 1255, 350, 2.4, 3000000, "rwd", {"grille": "mesh", "intakes": true, "tail": "round"}],
	# --- McLaren
	["mclaren_720s", "McLaren", "720S", "mid", 4.54, 1.93, 1.20, 710, 1419, 341, 2.9, 300000, "rwd", {"grille": "none", "intakes": true, "wing": "lip"}],
	["mclaren_750s", "McLaren", "750S", "mid", 4.57, 1.93, 1.20, 740, 1389, 332, 2.8, 330000, "rwd", {"grille": "none", "intakes": true, "wing": "lip"}],
	["mclaren_artura", "McLaren", "Artura", "mid", 4.54, 1.91, 1.19, 671, 1498, 330, 3.0, 240000, "rwd", {"grille": "none", "intakes": true}],
	["mclaren_p1", "McLaren", "P1", "hyper", 4.59, 1.95, 1.19, 903, 1490, 350, 2.8, 1150000, "rwd", {"grille": "none", "intakes": true, "wing": "big"}],
	["mclaren_senna", "McLaren", "Senna", "hyper", 4.74, 1.96, 1.23, 789, 1198, 335, 2.8, 1000000, "rwd", {"grille": "none", "intakes": true, "wing": "big"}],
	# --- Bugatti
	["bugatti_chiron", "Bugatti", "Chiron", "hyper", 4.54, 2.04, 1.21, 1479, 1995, 400, 2.4, 3000000, "awd", {"grille": "horseshoe", "intakes": true, "tail": "bar"}],
	["bugatti_veyron", "Bugatti", "Veyron 16.4", "hyper", 4.46, 2.00, 1.21, 1001, 1890, 400, 2.5, 1900000, "awd", {"grille": "horseshoe", "tail": "round"}],
	["bugatti_divo", "Bugatti", "Divo", "hyper", 4.64, 2.02, 1.21, 1479, 1961, 380, 2.4, 5800000, "awd", {"grille": "horseshoe", "wing": "big", "intakes": true}],
	# --- Aston Martin
	["aston_db12", "Aston Martin", "DB12", "coupe", 4.73, 1.98, 1.30, 671, 1685, 325, 3.5, 245000, "rwd", {"grille": "aston"}],
	["aston_vantage", "Aston Martin", "Vantage", "coupe", 4.50, 1.98, 1.27, 656, 1605, 325, 3.4, 191000, "rwd", {"grille": "aston"}],
	["aston_dbx", "Aston Martin", "DBX707", "suv_coupe", 5.04, 2.00, 1.68, 697, 2245, 310, 3.3, 240000, "awd", {"grille": "aston"}],
	["aston_valkyrie", "Aston Martin", "Valkyrie", "hyper", 4.51, 1.92, 1.07, 1139, 1270, 350, 2.5, 3200000, "rwd", {"grille": "none", "intakes": true, "wing": "lip"}],
	# --- Bentley
	["bentley_conti", "Bentley", "Continental GT", "coupe", 4.85, 1.95, 1.40, 650, 2244, 335, 3.5, 240000, "awd", {"grille": "upright_mesh", "lights": "quad"}],
	["bentley_bentayga", "Bentley", "Bentayga", "suv", 5.13, 2.00, 1.74, 542, 2400, 290, 4.5, 200000, "awd", {"grille": "upright_mesh", "lights": "quad", "rails": true}],
	["bentley_spur", "Bentley", "Flying Spur", "sedan", 5.32, 1.98, 1.48, 626, 2437, 333, 3.8, 220000, "awd", {"grille": "upright_mesh", "lights": "quad"}],
	# --- Rolls-Royce
	["rr_phantom", "Rolls-Royce", "Phantom", "luxury", 5.76, 2.02, 1.65, 563, 2560, 250, 5.4, 460000, "rwd", {"grille": "upright"}],
	["rr_ghost", "Rolls-Royce", "Ghost", "luxury", 5.55, 1.98, 1.57, 563, 2490, 250, 4.8, 340000, "awd", {"grille": "upright"}],
	["rr_cullinan", "Rolls-Royce", "Cullinan", "boxy", 5.34, 2.00, 1.84, 563, 2660, 250, 5.2, 350000, "awd", {"grille": "upright"}],
	["rr_spectre", "Rolls-Royce", "Spectre", "coupe", 5.45, 2.08, 1.56, 577, 2975, 250, 4.5, 420000, "awd", {"grille": "upright", "ev": true}],
	# --- Maserati
	["maserati_mc20", "Maserati", "MC20", "mid", 4.67, 1.97, 1.22, 621, 1475, 325, 2.9, 240000, "rwd", {"grille": "trident", "intakes": true}],
	["maserati_ghibli", "Maserati", "Ghibli", "sedan", 4.97, 1.95, 1.46, 345, 1810, 267, 5.5, 80000, "rwd", {"grille": "trident"}],
	["maserati_levante", "Maserati", "Levante", "suv", 5.00, 1.98, 1.69, 345, 2109, 264, 6.0, 90000, "awd", {"grille": "trident"}],
	["maserati_gt", "Maserati", "GranTurismo", "coupe", 4.96, 1.96, 1.35, 542, 1795, 320, 3.5, 175000, "awd", {"grille": "trident"}],
	# --- Koenigsegg
	["kseg_jesko", "Koenigsegg", "Jesko", "hyper", 4.61, 2.03, 1.21, 1600, 1420, 400, 2.5, 3000000, "rwd", {"grille": "none", "wing": "big", "intakes": true}],
	["kseg_agera", "Koenigsegg", "Agera RS", "hyper", 4.29, 2.05, 1.12, 1160, 1395, 400, 2.8, 2500000, "rwd", {"grille": "none", "wing": "small", "intakes": true}],
	["kseg_regera", "Koenigsegg", "Regera", "hyper", 4.56, 2.05, 1.11, 1500, 1590, 400, 2.8, 2000000, "rwd", {"grille": "none", "intakes": true}],
	["kseg_gemera", "Koenigsegg", "Gemera", "coupe", 4.98, 2.00, 1.30, 1700, 1850, 400, 1.9, 1700000, "awd", {"grille": "none", "intakes": true}],
	# --- Tesla (Model S Plaid = "volt")
	["tesla_m3", "Tesla", "Model 3", "fastback", 4.72, 1.85, 1.44, 283, 1765, 225, 5.8, 40000, "rwd", {"grille": "none", "ev": true}],
	["tesla_mx", "Tesla", "Model X", "suv", 5.04, 2.00, 1.68, 670, 2450, 250, 3.8, 80000, "awd", {"grille": "none", "ev": true}],
	["tesla_my", "Tesla", "Model Y", "suv_coupe", 4.75, 1.92, 1.62, 384, 2000, 217, 5.0, 45000, "awd", {"grille": "none", "ev": true}],
	["tesla_cyber", "Tesla", "Cybertruck", "cyber", 5.68, 2.20, 1.79, 845, 3100, 209, 2.9, 100000, "awd", {"grille": "none", "ev": true, "lights": "strip", "tail": "bar"}],
	# --- Volkswagen (Golf = "bee")
	["vw_gti", "Volkswagen", "Golf GTI", "hatch", 4.28, 1.79, 1.46, 241, 1430, 250, 6.2, 32000, "fwd", {"grille": "bar", "exhaust": "quad"}],
	["vw_passat", "Volkswagen", "Passat", "sedan", 4.78, 1.83, 1.48, 174, 1500, 230, 8.4, 28000, "fwd", {"grille": "bar"}],
	["vw_tiguan", "Volkswagen", "Tiguan", "suv", 4.51, 1.84, 1.67, 184, 1700, 210, 8.5, 30000, "awd", {"grille": "bar", "rails": true}],
	["vw_id4", "Volkswagen", "ID.4", "suv", 4.58, 1.85, 1.63, 201, 2100, 160, 8.5, 40000, "rwd", {"grille": "none", "ev": true}],
	["vw_touareg", "Volkswagen", "Touareg", "suv", 4.88, 1.98, 1.70, 335, 2100, 250, 5.9, 60000, "awd", {"grille": "bar", "rails": true}],
	# --- Toyota (Camry = "mirado"/"taxi", Land Cruiser = "grizzly")
	["toyota_supra", "Toyota", "GR Supra", "coupe", 4.38, 1.85, 1.29, 382, 1540, 250, 4.1, 57000, "rwd", {"grille": "mesh", "wing": "lip"}],
	["toyota_gr86", "Toyota", "GR86", "coupe", 4.27, 1.78, 1.31, 228, 1270, 226, 6.1, 30000, "rwd", {"grille": "mesh"}],
	["toyota_corolla", "Toyota", "Corolla", "sedan", 4.63, 1.78, 1.43, 169, 1330, 200, 8.5, 22000, "fwd", {"grille": "mesh"}],
	["toyota_rav4", "Toyota", "RAV4", "suv", 4.60, 1.86, 1.69, 203, 1600, 190, 8.1, 30000, "awd", {"grille": "mesh", "rails": true}],
	["toyota_hilux", "Toyota", "Hilux", "pickup", 5.33, 1.86, 1.82, 201, 2100, 175, 10.5, 40000, "awd", {"grille": "bar"}],
	["toyota_prius", "Toyota", "Prius", "fastback", 4.60, 1.78, 1.43, 194, 1450, 180, 7.2, 28000, "fwd", {"grille": "none", "tail": "bar"}],
	# --- Honda
	["honda_civic", "Honda", "Civic", "sedan", 4.67, 1.80, 1.42, 158, 1300, 200, 8.2, 25000, "fwd", {"grille": "mesh"}],
	["honda_type_r", "Honda", "Civic Type R", "hatch", 4.59, 1.89, 1.41, 315, 1430, 275, 5.4, 45000, "fwd", {"grille": "mesh", "wing": "big", "exhaust": "center"}],
	["honda_accord", "Honda", "Accord", "fastback", 4.97, 1.86, 1.45, 192, 1550, 210, 7.5, 28000, "fwd", {"grille": "bar"}],
	["honda_crv", "Honda", "CR-V", "suv", 4.69, 1.86, 1.68, 190, 1600, 190, 8.5, 30000, "awd", {"grille": "bar", "rails": true}],
	["honda_nsx", "Honda", "NSX", "mid", 4.49, 1.94, 1.21, 573, 1725, 307, 2.9, 160000, "awd", {"grille": "mesh", "intakes": true}],
	# --- Nissan (GT-R = "strela")
	["nissan_370z", "Nissan", "370Z", "coupe", 4.25, 1.85, 1.32, 332, 1500, 250, 5.2, 30000, "rwd", {"grille": "mesh"}],
	["nissan_z", "Nissan", "Z", "coupe", 4.38, 1.85, 1.32, 400, 1570, 250, 4.5, 42000, "rwd", {"grille": "mesh", "tail": "bar"}],
	["nissan_r34", "Nissan", "Skyline GT-R R34", "sport_sedan", 4.60, 1.79, 1.36, 280, 1560, 250, 4.9, 180000, "awd", {"grille": "mesh", "tail": "round", "wing": "small"}],
	["nissan_patrol", "Nissan", "Patrol", "boxy", 5.17, 1.99, 1.94, 400, 2700, 210, 6.6, 70000, "awd", {"grille": "bar", "rails": true}],
	["nissan_qashqai", "Nissan", "Qashqai", "suv", 4.43, 1.84, 1.63, 158, 1400, 195, 9.9, 28000, "fwd", {"grille": "bar"}],
	["nissan_leaf", "Nissan", "Leaf", "hatch", 4.48, 1.79, 1.56, 147, 1580, 144, 7.9, 29000, "fwd", {"grille": "none", "ev": true}],
	# --- Mazda
	["mazda_mx5", "Mazda", "MX-5", "roadster", 3.92, 1.73, 1.23, 181, 1060, 219, 6.5, 29000, "rwd", {"grille": "mesh"}],
	["mazda_rx7", "Mazda", "RX-7 (FD)", "coupe", 4.29, 1.76, 1.23, 276, 1280, 250, 5.3, 60000, "rwd", {"grille": "none", "wing": "small", "tail": "round"}],
	["mazda_3", "Mazda", "Mazda3", "hatch", 4.46, 1.80, 1.44, 186, 1350, 210, 7.6, 24000, "fwd", {"grille": "mesh"}],
	["mazda_cx5", "Mazda", "CX-5", "suv", 4.58, 1.85, 1.68, 187, 1600, 200, 8.8, 28000, "awd", {"grille": "mesh"}],
	# --- Subaru
	["subaru_wrx", "Subaru", "WRX STI", "sport_sedan", 4.60, 1.80, 1.48, 305, 1530, 255, 5.2, 38000, "awd", {"grille": "mesh", "scoop": true, "wing": "big"}],
	["subaru_impreza", "Subaru", "Impreza", "hatch", 4.48, 1.78, 1.48, 152, 1400, 200, 9.0, 22000, "awd", {"grille": "mesh"}],
	["subaru_forester", "Subaru", "Forester", "suv", 4.64, 1.83, 1.73, 182, 1600, 195, 9.5, 28000, "awd", {"grille": "mesh", "rails": true}],
	["subaru_brz", "Subaru", "BRZ", "coupe", 4.27, 1.78, 1.31, 228, 1270, 226, 6.1, 30000, "rwd", {"grille": "mesh"}],
	# --- Ford (F-150 = "farmer", Bronco = "ranger", Transit = "courier")
	["ford_mustang", "Ford", "Mustang GT", "coupe", 4.81, 1.92, 1.38, 480, 1750, 250, 4.3, 45000, "rwd", {"grille": "mesh", "scoop": true, "tail": "vertical", "exhaust": "quad"}],
	["ford_gt", "Ford", "GT", "mid", 4.76, 2.00, 1.11, 660, 1385, 348, 3.0, 500000, "rwd", {"grille": "mesh", "intakes": true, "tail": "round", "wing": "lip"}],
	["ford_focus_rs", "Ford", "Focus RS", "hatch", 4.39, 1.82, 1.47, 350, 1530, 266, 4.7, 40000, "awd", {"grille": "mesh", "wing": "small"}],
	["ford_explorer", "Ford", "Explorer", "suv", 5.05, 2.00, 1.78, 300, 2000, 190, 6.5, 38000, "rwd", {"grille": "bar", "rails": true}],
	# --- Chevrolet
	["chevy_camaro", "Chevrolet", "Camaro ZL1", "coupe", 4.78, 1.90, 1.35, 650, 1800, 300, 3.5, 70000, "rwd", {"grille": "mesh", "scoop": true, "wing": "small"}],
	["chevy_corvette", "Chevrolet", "Corvette C8", "mid", 4.63, 1.93, 1.24, 495, 1530, 312, 2.9, 65000, "rwd", {"grille": "mesh", "intakes": true}],
	["chevy_tahoe", "Chevrolet", "Tahoe", "suv", 5.35, 2.06, 1.93, 355, 2500, 180, 7.0, 55000, "awd", {"grille": "bar", "rails": true}],
	["chevy_silverado", "Chevrolet", "Silverado", "pickup", 5.89, 2.06, 1.92, 355, 2300, 180, 7.0, 45000, "awd", {"grille": "bar"}],
	["chevy_malibu", "Chevrolet", "Malibu", "sedan", 4.93, 1.85, 1.46, 160, 1450, 200, 8.5, 25000, "fwd", {"grille": "bar"}],
	# --- Dodge (Challenger = "bison", Charger Pursuit = "police")
	["dodge_charger", "Dodge", "Charger SRT Hellcat", "sport_sedan", 5.10, 1.91, 1.48, 717, 2090, 315, 3.6, 75000, "rwd", {"grille": "mesh", "scoop": true, "tail": "bar"}],
	["dodge_viper", "Dodge", "Viper ACR", "coupe", 4.46, 1.95, 1.25, 645, 1530, 285, 3.4, 120000, "rwd", {"grille": "mesh", "scoop": true, "wing": "big"}],
	["dodge_durango", "Dodge", "Durango SRT", "suv", 5.11, 1.92, 1.80, 475, 2500, 250, 4.4, 65000, "awd", {"grille": "mesh", "tail": "bar", "scoop": true}],
	# --- Hyundai
	["hyundai_elantra", "Hyundai", "Elantra", "sedan", 4.68, 1.83, 1.41, 147, 1300, 200, 8.8, 22000, "fwd", {"grille": "mesh"}],
	["hyundai_tucson", "Hyundai", "Tucson", "suv", 4.63, 1.87, 1.66, 187, 1600, 190, 9.0, 28000, "awd", {"grille": "mesh", "rails": true}],
	["hyundai_ioniq5", "Hyundai", "Ioniq 5", "hatch", 4.64, 1.89, 1.61, 320, 2100, 185, 5.1, 45000, "awd", {"grille": "none", "ev": true}],
	["hyundai_i30n", "Hyundai", "i30 N", "hatch", 4.34, 1.80, 1.45, 276, 1450, 250, 5.9, 33000, "fwd", {"grille": "mesh", "wing": "small"}],
	["hyundai_santafe", "Hyundai", "Santa Fe", "boxy", 4.83, 1.90, 1.72, 281, 1900, 210, 7.0, 35000, "awd", {"grille": "bar", "rails": true}],
	# --- Kia
	["kia_rio", "Kia", "Rio", "hatch", 4.07, 1.72, 1.45, 120, 1150, 180, 10.2, 17000, "fwd", {"grille": "tiger"}],
	["kia_sportage", "Kia", "Sportage", "suv", 4.66, 1.87, 1.66, 187, 1600, 190, 9.0, 28000, "awd", {"grille": "tiger"}],
	["kia_stinger", "Kia", "Stinger GT", "fastback", 4.83, 1.87, 1.40, 368, 1800, 270, 4.9, 52000, "rwd", {"grille": "tiger", "exhaust": "quad"}],
	["kia_ev6", "Kia", "EV6 GT", "suv_coupe", 4.70, 1.89, 1.55, 576, 2200, 260, 3.5, 62000, "awd", {"grille": "none", "ev": true, "tail": "bar"}],
	["kia_sorento", "Kia", "Sorento", "suv", 4.81, 1.90, 1.70, 281, 1900, 210, 7.0, 35000, "awd", {"grille": "tiger", "rails": true}],
	# --- Škoda
	["skoda_octavia", "Škoda", "Octavia", "fastback", 4.69, 1.83, 1.47, 148, 1350, 225, 8.5, 26000, "fwd", {"grille": "bar"}],
	["skoda_octavia_rs", "Škoda", "Octavia RS", "fastback", 4.70, 1.83, 1.45, 245, 1450, 250, 6.7, 35000, "fwd", {"grille": "bar", "wing": "lip"}],
	["skoda_superb", "Škoda", "Superb", "fastback", 4.87, 1.86, 1.47, 268, 1600, 250, 5.6, 38000, "awd", {"grille": "bar"}],
	["skoda_kodiaq", "Škoda", "Kodiaq", "suv", 4.70, 1.88, 1.68, 187, 1750, 205, 8.0, 35000, "awd", {"grille": "bar", "rails": true}],
	["skoda_fabia", "Škoda", "Fabia", "hatch", 4.11, 1.78, 1.46, 108, 1150, 190, 10.0, 18000, "fwd", {"grille": "bar"}],
	# --- Volvo (FH16 truck = "hauler")
	["volvo_xc90", "Volvo", "XC90", "suv", 4.95, 1.96, 1.78, 455, 2300, 180, 5.3, 60000, "awd", {"grille": "bar", "tail": "vertical", "rails": true}],
	["volvo_xc60", "Volvo", "XC60", "suv", 4.71, 1.90, 1.66, 250, 1900, 180, 6.9, 45000, "awd", {"grille": "bar", "tail": "vertical", "rails": true}],
	["volvo_s60", "Volvo", "S60", "sedan", 4.76, 1.85, 1.43, 250, 1700, 180, 6.4, 42000, "awd", {"grille": "bar"}],
	["volvo_v60", "Volvo", "V60", "wagon", 4.76, 1.85, 1.43, 250, 1750, 180, 6.4, 45000, "awd", {"grille": "bar", "tail": "vertical", "rails": true}],
	["volvo_ex30", "Volvo", "EX30", "suv", 4.23, 1.84, 1.55, 428, 1900, 180, 3.6, 36000, "awd", {"grille": "none", "ev": true}],
	# --- Renault
	["renault_clio", "Renault", "Clio", "hatch", 4.05, 1.80, 1.44, 140, 1150, 190, 9.0, 20000, "fwd", {"grille": "mesh"}],
	["renault_megane_rs", "Renault", "Mégane R.S.", "hatch", 4.36, 1.87, 1.44, 296, 1430, 255, 5.7, 40000, "fwd", {"grille": "mesh", "exhaust": "center", "wing": "small"}],
	["renault_captur", "Renault", "Captur", "suv", 4.23, 1.80, 1.58, 140, 1300, 180, 10.2, 24000, "fwd", {"grille": "mesh"}],
	["renault_kangoo", "Renault", "Kangoo", "van", 4.49, 1.86, 1.84, 115, 1500, 170, 13.0, 28000, "fwd", {"grille": "mesh"}],
	# --- Peugeot
	["peugeot_208", "Peugeot", "208", "hatch", 4.06, 1.75, 1.43, 100, 1100, 190, 10.0, 20000, "fwd", {"grille": "mesh"}],
	["peugeot_308", "Peugeot", "308", "hatch", 4.37, 1.85, 1.44, 130, 1300, 210, 9.7, 28000, "fwd", {"grille": "mesh"}],
	["peugeot_3008", "Peugeot", "3008", "suv", 4.45, 1.84, 1.62, 130, 1450, 200, 10.0, 32000, "fwd", {"grille": "mesh"}],
	["peugeot_508", "Peugeot", "508 PSE", "fastback", 4.75, 1.86, 1.40, 355, 1850, 250, 5.2, 55000, "awd", {"grille": "mesh"}],
	# --- Opel
	["opel_corsa", "Opel", "Corsa", "hatch", 4.06, 1.77, 1.43, 100, 1100, 190, 10.0, 18000, "fwd", {"grille": "bar"}],
	["opel_astra", "Opel", "Astra", "hatch", 4.37, 1.86, 1.44, 130, 1300, 210, 9.7, 25000, "fwd", {"grille": "bar"}],
	["opel_insignia", "Opel", "Insignia", "fastback", 4.90, 1.86, 1.46, 200, 1550, 235, 7.5, 32000, "fwd", {"grille": "bar"}],
	["opel_mokka", "Opel", "Mokka", "suv", 4.15, 1.79, 1.53, 130, 1250, 200, 9.2, 25000, "fwd", {"grille": "bar"}],
]

## Existing game models (ids kept for saves and missions) become real cars with a matching body.
const EXISTING := {
	"bee": ["Volkswagen", "Golf", "hatch", 4.28, 1.79, 1.46, 148, 1300, 220, 8.5, 25000, "fwd", {"grille": "bar"}],
	"mirado": ["Toyota", "Camry", "sedan", 4.88, 1.84, 1.45, 203, 1550, 210, 7.9, 28000, "fwd", {"grille": "mesh"}],
	"kronos": ["Mercedes-Benz", "S 580 (S-Class)", "sedan", 5.29, 1.95, 1.50, 496, 2200, 250, 4.4, 125000, "awd", {"grille": "star"}],
	"grizzly": ["Toyota", "Land Cruiser 300", "boxy", 4.98, 1.98, 1.93, 409, 2600, 210, 6.7, 90000, "awd", {"grille": "bar", "rails": true}],
	"ranger": ["Ford", "Bronco", "boxy", 4.81, 1.93, 1.83, 330, 2100, 180, 6.6, 45000, "awd", {"grille": "bar", "lights": "round", "spare": true, "fenders": true}],
	"farmer": ["Ford", "F-150", "pickup", 5.89, 2.03, 1.96, 400, 2200, 180, 6.0, 50000, "awd", {"grille": "bar"}],
	"bison": ["Dodge", "Challenger SRT Hellcat", "coupe", 5.03, 1.92, 1.45, 717, 2030, 320, 3.6, 70000, "rwd", {"grille": "mesh", "scoop": true, "tail": "bar", "lights": "quad"}],
	"vesper": ["Porsche", "911 Turbo S", "rear911", 4.54, 1.90, 1.30, 640, 1640, 330, 2.7, 230000, "awd", {"grille": "none", "lights": "round", "tail": "bar", "wing": "small"}],
	"strela": ["Nissan", "GT-R", "coupe", 4.71, 1.90, 1.37, 565, 1752, 315, 2.8, 115000, "awd", {"grille": "mesh", "tail": "round", "wing": "small"}],
	"phantom": ["Lamborghini", "Aventador SVJ", "wedge", 4.94, 2.10, 1.14, 770, 1525, 350, 2.8, 520000, "awd", {"grille": "mesh", "intakes": true, "wing": "small", "exhaust": "center"}],
	"volt": ["Tesla", "Model S Plaid", "fastback", 4.97, 1.96, 1.44, 1020, 2160, 322, 2.1, 90000, "awd", {"grille": "none", "ev": true}],
	"taxi": ["Toyota", "Camry (такси)", "sedan", 4.88, 1.84, 1.45, 203, 1550, 210, 7.9, 28000, "fwd", {"grille": "mesh"}],
	"police": ["Dodge", "Charger Pursuit (полиция)", "sport_sedan", 5.04, 1.91, 1.48, 370, 1950, 240, 5.5, 0, "awd", {"grille": "mesh"}],
	"police_suv": ["Ford", "Police Interceptor Utility (полиция)", "suv", 5.05, 2.00, 1.78, 400, 2200, 220, 5.8, 0, "awd", {"grille": "bar"}],
	"armored": ["Cadillac", "Escalade (бронированный)", "suv", 5.38, 2.06, 1.93, 420, 3500, 185, 8.0, 0, "awd", {"grille": "bar"}],
}
## other vehicle types get real model names too (no invented makes)
const RENAMES := {
	"courier": "Ford Transit", "hauler": "Volvo FH16 (тягач)", "bus": "Mercedes-Benz Citaro (автобус)",
	"swat": "Lenco BearCat (спецназ)", "ambulance": "Mercedes-Benz Sprinter (скорая)", "tow": "Ford F-550 (эвакуатор)",
	"garbage": "Mack LR (мусоровоз)", 
	"mako": "Boston Whaler 270 Dauntless", "jetski": "Sea-Doo RXP-X", "police_boat": "Полицейский катер SAFE Boats",
	"kolibri": "Robinson R44", "police_heli": "Bell 407 (полиция)", "albatros": "Cessna 172 Skyhawk",
}
## Real motorcycles, scooters and bicycles (approximate public figures).
## [id, brand, model, style, length m, width m, height m, wheel radius m, hp (bicycles: rider force N), kg, top km/h, price $, extra]
## styles: sport, naked, adventure, cruiser, bagger, mx, scooter | bmx, mtb, road, ebike, folding
const BIKES := [
	["skat", "Yamaha", "YZF-R1", "sport", 2.06, 0.69, 1.15, 0.31, 200, 201, 299, 18000, {}],
	["yamaha_r3", "Yamaha", "YZF-R3", "sport", 2.09, 0.73, 1.14, 0.30, 42, 169, 180, 5500, {}],
	["yamaha_mt09", "Yamaha", "MT-09", "naked", 2.09, 0.82, 1.19, 0.31, 117, 189, 240, 10000, {}],
	["yamaha_yz450f", "Yamaha", "YZ450F", "mx", 2.17, 0.83, 1.29, 0.36, 60, 111, 150, 10000, {}],
	["yamaha_tmax", "Yamaha", "TMAX 560", "scooter", 2.20, 0.78, 1.42, 0.29, 47, 220, 160, 12000, {}],
	["kawasaki_zx10r", "Kawasaki", "Ninja ZX-10R", "sport", 2.08, 0.75, 1.18, 0.31, 203, 207, 299, 17500, {}],
	["kawasaki_h2", "Kawasaki", "Ninja H2", "sport", 2.09, 0.77, 1.13, 0.31, 228, 238, 337, 31000, {}],
	["kawasaki_ninja400", "Kawasaki", "Ninja 400", "sport", 1.99, 0.71, 1.11, 0.30, 45, 168, 190, 5300, {}],
	["kawasaki_z900", "Kawasaki", "Z900", "naked", 2.07, 0.84, 1.08, 0.31, 123, 212, 240, 9000, {}],
	["honda_cbr1000", "Honda", "CBR1000RR-R Fireblade SP", "sport", 2.10, 0.75, 1.14, 0.31, 214, 201, 299, 29000, {}],
	["honda_cb650r", "Honda", "CB650R", "naked", 2.12, 0.78, 1.07, 0.31, 94, 203, 220, 9000, {}],
	["honda_africa_twin", "Honda", "CRF1100L Africa Twin", "adventure", 2.33, 0.96, 1.39, 0.36, 101, 226, 200, 14500, {}],
	["honda_crf450r", "Honda", "CRF450R", "mx", 2.18, 0.83, 1.27, 0.36, 60, 111, 150, 10000, {}],
	["honda_goldwing", "Honda", "Gold Wing Tour", "bagger", 2.58, 0.93, 1.43, 0.33, 125, 390, 200, 28000, {"topbox": true}],
	["honda_pcx125", "Honda", "PCX 125", "scooter", 1.93, 0.74, 1.11, 0.27, 13, 132, 100, 3800, {}],
	["suzuki_gsxr1000", "Suzuki", "GSX-R1000R", "sport", 2.08, 0.71, 1.15, 0.31, 199, 203, 299, 18500, {}],
	["ducati_panigale_v4", "Ducati", "Panigale V4 S", "sport", 2.11, 0.81, 1.11, 0.31, 215, 195, 305, 31000, {}],
	["ducati_monster", "Ducati", "Monster", "naked", 2.08, 0.80, 1.11, 0.31, 111, 188, 240, 12000, {}],
	["bmw_s1000rr", "BMW Motorrad", "S 1000 RR", "sport", 2.07, 0.85, 1.21, 0.31, 207, 197, 303, 19000, {}],
	["bmw_r1250gs", "BMW Motorrad", "R 1250 GS", "adventure", 2.21, 0.95, 1.43, 0.34, 136, 249, 220, 18000, {}],
	["aprilia_rsv4", "Aprilia", "RSV4 Factory", "sport", 2.05, 0.75, 1.13, 0.31, 217, 202, 305, 26000, {}],
	["ktm_1290_superduke", "KTM", "1290 Super Duke R", "naked", 2.10, 0.86, 1.20, 0.31, 180, 200, 290, 20000, {}],
	["ktm_390_duke", "KTM", "390 Duke", "naked", 2.00, 0.84, 1.27, 0.30, 44, 165, 170, 5800, {}],
	["ktm_1290_adventure", "KTM", "1290 Super Adventure S", "adventure", 2.26, 0.95, 1.46, 0.34, 160, 245, 240, 20000, {}],
	["ktm_450sxf", "KTM", "450 SX-F", "mx", 2.18, 0.83, 1.27, 0.36, 63, 103, 150, 11000, {}],
	["triumph_street_triple", "Triumph", "Street Triple 765 RS", "naked", 2.07, 0.79, 1.08, 0.31, 128, 188, 250, 13000, {}],
	["triumph_bonneville", "Triumph", "Bonneville T120", "naked", 2.17, 0.80, 1.11, 0.32, 79, 236, 190, 12500, {}],
	["triumph_tiger900", "Triumph", "Tiger 900 Rally", "adventure", 2.30, 0.94, 1.45, 0.35, 94, 219, 210, 15500, {}],
	["chopper", "Harley-Davidson", "Fat Boy 114", "cruiser", 2.37, 0.94, 1.10, 0.33, 94, 317, 180, 21000, {}],
	["hd_street_glide", "Harley-Davidson", "Street Glide", "bagger", 2.43, 0.97, 1.32, 0.33, 105, 375, 180, 28000, {}],
	["hd_livewire", "Harley-Davidson", "LiveWire One", "naked", 2.14, 0.83, 1.08, 0.31, 100, 255, 177, 22000, {"ev": true}],
	["indian_scout", "Indian", "Scout", "cruiser", 2.31, 0.88, 1.07, 0.32, 100, 255, 190, 13000, {}],
	["zero_srf", "Zero", "SR/F", "naked", 2.11, 0.87, 1.05, 0.31, 110, 220, 200, 21000, {"ev": true}],
	["vespa_gts300", "Vespa", "GTS 300", "scooter", 1.95, 0.76, 1.37, 0.27, 24, 160, 128, 7500, {}],
	# bicycles: "hp" = rider (or motor-assisted) drive force in N, kg = bicycle only (the rider is added for physics)
	["bmx", "Mongoose", "Legion L100 (BMX)", "bmx", 1.60, 0.68, 1.00, 0.27, 700, 11, 38, 500, {}],
	["gt_performer", "GT", "Performer (BMX)", "bmx", 1.62, 0.70, 1.00, 0.27, 700, 11, 38, 450, {}],
	["trek_marlin7", "Trek", "Marlin 7", "mtb", 1.82, 0.76, 1.10, 0.37, 760, 14, 42, 900, {}],
	["giant_talon", "Giant", "Talon 1", "mtb", 1.80, 0.74, 1.10, 0.37, 750, 14, 42, 700, {}],
	["specialized_stumpjumper", "Specialized", "Stumpjumper", "mtb", 1.85, 0.78, 1.12, 0.37, 780, 14, 44, 4200, {}],
	["specialized_tarmac", "Specialized", "Tarmac SL8", "road", 1.70, 0.42, 1.05, 0.34, 840, 7, 58, 8000, {}],
	["trek_madone", "Trek", "Madone SL 6", "road", 1.70, 0.42, 1.05, 0.34, 830, 8, 57, 6000, {}],
	["cannondale_supersix", "Cannondale", "SuperSix EVO", "road", 1.70, 0.42, 1.05, 0.34, 830, 8, 56, 4500, {}],
	["cervelo_s5", "Cervélo", "S5", "road", 1.70, 0.42, 1.05, 0.34, 850, 8, 59, 8500, {}],
	["specialized_turbo_levo", "Specialized", "Turbo Levo (электро)", "ebike", 1.85, 0.78, 1.15, 0.37, 1150, 23, 45, 9000, {}],
	["vanmoof_s5", "VanMoof", "S5 (электро)", "ebike", 1.80, 0.62, 1.10, 0.35, 1100, 23, 40, 3500, {}],
	["brompton_c", "Brompton", "C Line (складной)", "folding", 1.40, 0.56, 1.00, 0.21, 620, 11, 32, 1800, {}],
]
const BIKE_PREMIUM := ["Ducati", "BMW Motorrad", "Harley-Davidson", "Indian", "Aprilia", "Zero"]

## physics/visual spec for a real two-wheeler
static func make_bike_spec(r: Array) -> Dictionary:
	var style: String = r[3]
	var bicycle := style in ["bmx", "mtb", "road", "ebike", "folding"]
	var feat: Dictionary = r[12]
	var hp := float(r[8])
	var kg := float(r[9])
	var ev := bool(feat.get("ev", false))
	var s := {"name": "%s %s" % [r[1], r[2]], "brand": r[1], "model": r[2], "kind": "bike", "cls": "bicycle" if bicycle else "moto",
		"price": int(r[11]), "drive": "rwd", "len": float(r[4]), "wid": float(r[5]), "hgt": float(r[6]), "wr": float(r[7]),
		"style": style, "seats": 1, "real": true, "top": float(r[10])}
	if bicycle:
		s["mass"] = kg + 80.0          # rider included: a 7 kg body alone would be unstable
		s["power"] = hp
		s["grip"] = {"mtb": 1.55, "road": 1.35, "bmx": 1.45, "ebike": 1.45, "folding": 1.3}.get(style, 1.4)
		s["brk"] = 0.9
		s["susp"] = 0.2 if style == "mtb" else 0.17
		s["sound"] = "bicycle"
		s["tank"] = 0.0
		s["kg"] = kg
	else:
		s["mass"] = kg
		s["power"] = clampf(hp * 21.0, 300.0, 4900.0)
		s["hp"] = int(hp)
		s["grip"] = {"sport": 1.75, "naked": 1.62, "adventure": 1.5, "cruiser": 1.35, "bagger": 1.3, "mx": 1.5, "scooter": 1.35}.get(style, 1.5)
		s["brk"] = {"sport": 1.35, "naked": 1.25, "adventure": 1.15, "cruiser": 0.95, "bagger": 0.95, "mx": 1.1, "scooter": 0.9}.get(style, 1.0)
		s["susp"] = {"adventure": 0.27, "mx": 0.32, "scooter": 0.18}.get(style, 0.22)
		s["sound"] = "engine_car" if ev else "engine_moto"
		s["tank"] = 0.0 if ev else {"sport": 17.0, "naked": 14.0, "adventure": 20.0, "cruiser": 19.0, "bagger": 22.0, "mx": 6.3, "scooter": 8.0}.get(style, 15.0)
		if ev:
			s["ev"] = true
	for k in feat.keys():
		if k != "ev":
			s[k] = feat[k]
	return s

## signature paints per brand (dealers/traffic pick these most of the time)
const BRAND_COLORS := {
	"Kawasaki": [Color(0.3, 0.75, 0.1), Color(0.05, 0.05, 0.06), Color(0.92, 0.92, 0.93)],
	"Ducati": [Color(0.78, 0.04, 0.04), Color(0.92, 0.92, 0.93), Color(0.05, 0.05, 0.06)],
	"Yamaha": [Color(0.08, 0.2, 0.7), Color(0.05, 0.05, 0.06), Color(0.92, 0.92, 0.93)],
	"Honda": [Color(0.8, 0.05, 0.05), Color(0.92, 0.92, 0.93), Color(0.05, 0.05, 0.06)],
	"KTM": [Color(0.95, 0.42, 0.02), Color(0.05, 0.05, 0.06)],
	"BMW Motorrad": [Color(0.92, 0.92, 0.93), Color(0.1, 0.25, 0.7), Color(0.05, 0.05, 0.06)],
	"Suzuki": [Color(0.1, 0.25, 0.75), Color(0.92, 0.92, 0.93), Color(0.05, 0.05, 0.06)],
	"Aprilia": [Color(0.05, 0.05, 0.06), Color(0.7, 0.05, 0.05)],
	"Harley-Davidson": [Color(0.04, 0.04, 0.05), Color(0.55, 0.06, 0.05), Color(0.1, 0.35, 0.4), Color(0.5, 0.5, 0.52)],
	"Indian": [Color(0.55, 0.05, 0.05), Color(0.04, 0.04, 0.05), Color(0.85, 0.82, 0.75)],
	"Triumph": [Color(0.05, 0.05, 0.06), Color(0.6, 0.62, 0.65), Color(0.1, 0.2, 0.45), Color(0.6, 0.05, 0.05)],
	"Zero": [Color(0.04, 0.04, 0.05), Color(0.6, 0.62, 0.65)],
	"Vespa": [Color(0.6, 0.85, 0.8), Color(0.92, 0.9, 0.82), Color(0.8, 0.1, 0.1), Color(0.95, 0.75, 0.2), Color(0.25, 0.35, 0.55)],
	"Mongoose": [Color(0.05, 0.05, 0.06), Color(0.8, 0.1, 0.1), Color(0.1, 0.4, 0.8)],
	"GT": [Color(0.92, 0.92, 0.93), Color(0.05, 0.05, 0.06), Color(0.9, 0.5, 0.05)],
	"Trek": [Color(0.05, 0.05, 0.06), Color(0.7, 0.05, 0.06), Color(0.1, 0.3, 0.6)],
	"Specialized": [Color(0.7, 0.04, 0.05), Color(0.05, 0.05, 0.06), Color(0.35, 0.4, 0.3)],
	"Cannondale": [Color(0.4, 0.8, 0.15), Color(0.05, 0.05, 0.06), Color(0.92, 0.92, 0.93)],
	"Cervélo": [Color(0.05, 0.05, 0.06), Color(0.85, 0.85, 0.86), Color(0.7, 0.1, 0.1)],
	"Giant": [Color(0.1, 0.3, 0.7), Color(0.05, 0.05, 0.06), Color(0.95, 0.55, 0.05)],
	"VanMoof": [Color(0.45, 0.47, 0.5), Color(0.08, 0.08, 0.09)],
	"Brompton": [Color(0.85, 0.15, 0.1), Color(0.1, 0.25, 0.45), Color(0.92, 0.9, 0.85), Color(0.2, 0.45, 0.3)],
	"Ferrari": [Color(0.75, 0.03, 0.03), Color(0.95, 0.78, 0.05), Color(0.05, 0.05, 0.06), Color(0.92, 0.92, 0.93)],
	"Lamborghini": [Color(0.45, 0.8, 0.1), Color(0.95, 0.45, 0.02), Color(0.95, 0.8, 0.05), Color(0.06, 0.06, 0.07), Color(0.92, 0.92, 0.93)],
	"McLaren": [Color(0.98, 0.45, 0.05), Color(0.1, 0.3, 0.75), Color(0.92, 0.92, 0.93), Color(0.06, 0.06, 0.07)],
	"Bugatti": [Color(0.05, 0.2, 0.6), Color(0.06, 0.06, 0.07), Color(0.55, 0.05, 0.08)],
	"Porsche": [Color(0.65, 0.66, 0.68), Color(0.8, 0.05, 0.05), Color(0.95, 0.8, 0.1), Color(0.06, 0.06, 0.07), Color(0.92, 0.92, 0.93)],
	"Tesla": [Color(0.95, 0.95, 0.96), Color(0.06, 0.06, 0.07), Color(0.6, 0.04, 0.06), Color(0.12, 0.25, 0.6), Color(0.45, 0.47, 0.5)],
	"Rolls-Royce": [Color(0.04, 0.04, 0.05), Color(0.75, 0.76, 0.78), Color(0.92, 0.92, 0.93), Color(0.08, 0.1, 0.25)],
	"Bentley": [Color(0.05, 0.2, 0.12), Color(0.04, 0.04, 0.05), Color(0.72, 0.73, 0.75)],
	"Aston Martin": [Color(0.05, 0.25, 0.15), Color(0.7, 0.71, 0.73), Color(0.04, 0.04, 0.05)],
	"Koenigsegg": [Color(0.95, 0.95, 0.96), Color(0.95, 0.5, 0.05), Color(0.06, 0.06, 0.07)],
	"Mercedes-AMG": [Color(0.55, 0.57, 0.6), Color(0.04, 0.04, 0.05), Color(0.92, 0.92, 0.93), Color(0.35, 0.45, 0.25)],
}
const PREMIUM_BRANDS := ["BMW", "Mercedes-Benz", "Mercedes-AMG", "Audi", "Porsche", "Lamborghini", "Ferrari", "McLaren", "Bugatti",
	"Aston Martin", "Bentley", "Rolls-Royce", "Maserati", "Koenigsegg", "Tesla"]

## physics/visual spec for a real car
static func make_spec(brand: String, model: String, body: String, L: float, W: float, H: float, hp: int, kg: int, top: float,
		z100: float, price: int, drive: String, feat: Dictionary) -> Dictionary:
	var sporty := body in ["mid", "wedge", "hyper"]
	var grip := clampf(1.25 + hp / 2600.0 + (0.4 if sporty else (0.15 if body in ["coupe", "rear911", "sport_sedan", "roadster"] else (-0.05 if body in ["suv", "boxy", "pickup", "cyber", "van"] else 0.0))), 1.15, 2.3)
	var wr: float = {"hatch": 0.32, "sedan": 0.33, "sport_sedan": 0.34, "fastback": 0.34, "wagon": 0.34, "coupe": 0.34, "rear911": 0.34, "roadster": 0.31,
		"mid": 0.35, "wedge": 0.35, "hyper": 0.36, "suv": 0.39, "suv_coupe": 0.38, "boxy": 0.42, "pickup": 0.42, "cyber": 0.44, "luxury": 0.38, "van": 0.36}.get(body, 0.34)
	var cls: String = {"hatch": "compact", "sedan": "sedan", "sport_sedan": "sedan", "fastback": "sedan", "wagon": "sedan", "luxury": "sedan",
		"coupe": "sport", "rear911": "sport", "roadster": "sport", "mid": "super", "wedge": "super", "hyper": "super",
		"suv": "suv", "suv_coupe": "suv", "boxy": "offroad", "pickup": "pickup", "cyber": "pickup", "van": "van"}.get(body, "sedan")
	var style: String = {"hatch": "hatch", "coupe": "sport", "rear911": "sport", "roadster": "sport", "mid": "super", "wedge": "super", "hyper": "super",
		"suv": "suv", "suv_coupe": "suv", "boxy": "suv", "pickup": "pickup", "cyber": "pickup", "van": "van"}.get(body, "sedan")
	var ev := bool(feat.get("ev", false))
	var s := {"name": "%s %s" % [brand, model], "brand": brand, "model": model, "kind": "car", "cls": cls, "price": price,
		"mass": float(kg), "power": 3500.0 + hp * 25.0, "top": minf(top, 400.0), "grip": grip, "brk": clampf(0.95 + hp / 1800.0 + (0.15 if sporty else 0.0) - (0.1 if kg > 2400 else 0.0), 0.85, 1.8),
		"drive": drive, "len": L, "wid": W, "hgt": H, "wr": wr, "style": style, "body": body,
		"sound": ("engine_car" if ev else ("engine_sport" if hp >= 300 and body not in ["pickup", "boxy", "van"] else ("engine_truck" if body in ["pickup", "boxy", "van"] else "engine_car"))),
		"seats": 2 if body in ["coupe", "mid", "wedge", "hyper", "roadster"] else 4, "hp": hp, "z100": z100, "real": true}
	if sporty:
		s["downforce"] = 1.0 + hp / 1500.0
	elif body in ["coupe", "rear911"]:
		s["downforce"] = 0.4
	if body in ["suv", "boxy", "pickup", "cyber", "luxury", "van"]:
		s["susp"] = 0.24
	if ev:
		s["tank"] = 0.0
		s["ev"] = true
	for k in feat.keys():
		if k != "ev":
			s[k] = feat[k]
	return s

static func apply(models: Dictionary) -> void:
	for id in EXISTING.keys():
		if not models.has(id):
			continue
		var e: Array = EXISTING[id]
		var base: Dictionary = models[id]
		var s := make_spec(e[0], e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8], e[9], e[10], e[11], e[12])
		for k in ["livery", "siren", "armor", "cls"]:
			if base.has(k):
				s[k] = base[k]
		if int(e[10]) == 0:
			s["price"] = base.get("price", 0)
		if base.has("livery") or base.has("siren"):
			s["name"] = "%s %s" % [e[0], e[1]]
		models[id] = s
	for id in RENAMES.keys():
		if models.has(id):
			models[id]["name"] = RENAMES[id]
	for r in CARS:
		models[r[0]] = make_spec(r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13])
	for r in BIKES:
		models[r[0]] = make_bike_spec(r)

static func brand_of(spec: Dictionary) -> String:
	return String(spec.get("brand", String(spec.get("name", "")).split(" ")[0]))
