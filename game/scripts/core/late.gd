class_name Late
extends RefCounted
## Classes that build on another class of the game (extends FirmBuild, OpenSite, PhoneSky…) are not named in the scripts that
## use them but asked for here: Late.of("PhoneSea").at(…). The engine keeps the whole parsed text of every script that is part
## of a circle with such an inheritance in it for as long as the game runs: that was more than 250 MB, most of the memory
## the game took. (Measured: naming a class is harmless, inheriting in a circle is not.)

static var _have := {}
static var _paths := {}
const ALL := ["CoastWorld", "EnergoWorld", "ExpoWorld", "FirmHub", "FirmMore", "FirmSea", "FirmStation", "FirmTower", "FirmYard", "ManorWorld", "NatParkWorld", "RaceAI", "TrainRooms",
	"RescueCrew", "ResortWorld", "JetCabin", "JetFlight", "BusRooms", "AtelierPanel", "PhoneAtelier", "PhoneCargo", "PhoneCity", "PhoneCorp", "PhoneEnergo", "PhoneExpo", "PhoneHq",
	"PhoneManor", "PhoneNatPark", "PhoneRail", "PhoneRegions", "PhoneRescue", "PhoneResort", "PhoneRobo", "PhoneSea", "PhoneSki", "PhoneSpace", "PhoneStreets", "PhoneTrips", "PhoneUnder"]

static func of(n: String) -> GDScript:
	var s: GDScript = _have.get(n)
	if s == null:
		if _paths.is_empty():
			for c: Dictionary in ProjectSettings.get_global_class_list():
				_paths[String(c["class"])] = String(c["path"])
		s = load(_paths[n])
		_have[n] = s
	return s

## all of them at once, while there is a loading screen: later on nobody waits for a page of the phone
static func warm() -> void:
	for n: String in ALL:
		of(n)
