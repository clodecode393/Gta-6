class_name CityNews
extends RefCounted
## The news app: what the player and the city really did today, the weather to come, prices - and a few
## headlines of the day (the same all day long).

const HEADLINES := ["Мэрия обещает закончить ремонт набережной «к следующей весне». Какой именно — не уточняется.",
	"Рыбаки жалуются: чайки научились открывать термосы.", "Метро перевезло миллионного пассажира. Он спешил и не стал фотографироваться.",
	"Скоростной поезд снова пришёл вовремя. Пассажиры в замешательстве.", "Учёные: белки в парке Пальметто умеют обходить турникеты.",
	"Кофейня «У Мии» признана самой уютной в Мидтауне.", "В Саут-Сайде открыли новую баскетбольную площадку: играют даже ночью.",
	"Полиция напоминает: зимой нужны зимние шины, а летом — голова.", "Цены на жильё в Даунтауне снова выросли. Кошельки жителей — нет.",
	"Пёс по кличке Бампер три дня сам катался на автобусе №4.", "Фестиваль уличной музыки: музыкантов просят не играть под окнами мэрии. Они играют.",
	"В Пуэбло-Секо выпал первый за десять лет град. Фермеры собрали его в холодильники.", "Врачи больницы Святой Марии просят: «Не прыгайте с поездов».",
	"Таксопарк «Звезда» ищет водителей. Требование одно: знать, где тормоз.", "Кейн Девелопмент отрицает всё. Даже погоду.",
	"На аукционе продан гараж с десятью машинами. Ключи нашли в одиннадцатой."]

static func today(world: GameWorld) -> Array:
	var out := []
	out.append(["Погода", "%s, %s. %s" % [Season.name_now(), world.sky.weather_name().to_lower(), forecast(world)]])
	var free := CarMarket.ads().size()
	out.append(["Авторынок", "Частных объявлений: %d. У Сэла на площадке %d машин." % [free, CarMarket.lot().size()]])
	var last := 0
	for m in Game.races_won:
		last += 1
	if last > 0:
		out.append(["Спорт", "Неизвестный гонщик выиграл уже %d из %d уличных гонок. Полиция «проверяет информацию»." % [last, Activities.RACES.size()]])
	if Business.owned().size() > 0:
		out.append(["Экономика", "«%s» — один из самых заметных бизнесов района, говорят эксперты." % Business.title(String(Business.owned()[Game.day % Business.owned().size()]))])
	if Progress.reputation() >= 45:
		out.append(["Люди", "Жители всё чаще вспоминают добрым словом того, кто не прошёл мимо."])
	elif Progress.reputation() <= -45:
		out.append(["Криминал", "Свидетели описывают опасного жителя города. Приметы подозрительно точны."])
	if world.life != null and world.life.city != null and world.life.city.has_method("news"):
		out.append_array(world.life.city.call("news"))
	for k in 3:
		out.append(["Город", HEADLINES[absi(hash("%d-%d" % [Game.day, k])) % HEADLINES.size()]])
	return out

static func forecast(world: GameWorld) -> String:
	var n := world.sky.next_weather if world.sky.next_weather != "" else world.sky.weather
	return "Дальше: %s (через %d ч)." % [String(SkyWeather.WEATHER_NAMES.get(n, n)).to_lower(), maxi(1, roundi(world.sky.next_change))]
