class_name Firm
extends RefCounted
## The common engine of the player's enterprises: hotels, malls, museums, parks, resorts, power stations… Each stands on a
## plot in the city or a site on a private island (Land keeps the record) and is made of parts that are bought one by
## one. Visitors come by themselves: how many depends on the place, the season, the price, the name, the parts; how much
## they leave depends on what there is to buy and on the staff. Every hour earns into the till, midnight settles the day.

const TAX := 0.08
const UPKEEP := 0.0022       # of what the building has cost, a day
const DIESEL := 0.004        # the same for current from a diesel set, on an island without a power station
const MANAGER := 260
## fits: which places; base: the empty building; want: visitors a day at an ordinary place; cap, spend: of the building itself
const KINDS := {
	"hotel": {"name": "Отель", "fits": ["plot", "big"], "base": 460000, "want": 105.0, "cap": 0, "spend": 0.0, "open": [0, 24], "who": "Гостей", "pay": "Номер",
		"names": ["Гранд Океан", "Белая Чайка", "Мирадо Палас", "Лазурный"], "staff": {"admin": 2}},
	"tower": {"name": "Небоскрёб", "fits": ["plot"], "base": 1500000, "want": 128.0, "cap": 0, "spend": 0.0, "open": [0, 24], "who": "Жильцов и фирм", "pay": "Аренда",
		"names": ["Вертикаль", "Маяк", "Северная Звезда", "Панорама"], "staff": {"admin": 1, "guard": 1}},
	"mall": {"name": "Торговый центр", "fits": ["plot"], "base": 820000, "want": 1250.0, "cap": 500, "spend": 1.0, "open": [9, 23], "who": "Покупателей", "pay": "Средний чек",
		"names": ["Мирадо Молл", "Галерея", "Пять Морей", "Орион"], "staff": {"admin": 1, "guard": 2, "clean": 2}},
	"museum": {"name": "Автомобильный музей", "fits": ["plot", "big"], "base": 340000, "want": 330.0, "cap": 0, "spend": 0.0, "open": [9, 21], "who": "Посетителей", "pay": "Билет",
		"names": ["Музей Скорости", "Железные Кони", "Век Моторов", "Автограф"], "staff": {"cash": 1, "guard": 1}},
	"park": {"name": "Парк развлечений", "fits": ["plot", "big"], "base": 280000, "want": 640.0, "cap": 260, "spend": 26.0, "open": [10, 23], "who": "Посетителей", "pay": "Вход",
		"names": ["Мирадолэнд", "Орбита", "Карнавал", "Солнечный Берег"], "staff": {"cash": 2, "clean": 2}},
	"cafe": {"name": "Ресторан", "fits": ["mid"], "base": 190000, "want": 150.0, "cap": 90, "spend": 62.0, "open": [9, 24], "who": "Гостей", "pay": "Средний счёт",
		"names": ["Лагуна", "Коралл", "Золотая Рыбка", "Закат"], "staff": {"cook": 2, "waiter": 3}},
	"spa": {"name": "Спа-центр", "fits": ["mid"], "base": 210000, "want": 90.0, "cap": 40, "spend": 105.0, "open": [9, 22], "who": "Гостей", "pay": "Посещение",
		"names": ["Нимфа", "Тёплый Камень", "Орхидея", "Источник"], "staff": {"admin": 1, "master": 1}},
	"villas": {"name": "Виллы", "fits": ["mid"], "base": 60000, "want": 17.0, "cap": 0, "spend": 0.0, "open": [0, 24], "who": "Гостей", "pay": "Вилла",
		"names": ["Белый Песок", "Тишина", "Пальмовая Роща", "Бриз"], "staff": {"admin": 1}},
	"beach": {"name": "Пляжный клуб", "fits": ["mid"], "base": 80000, "want": 260.0, "cap": 150, "spend": 20.0, "open": [8, 24], "who": "Гостей", "pay": "Лежак",
		"names": ["Прибой", "Синяя Волна", "Манго", "Сёрф"], "staff": {"guard": 1, "waiter": 1}},
	"power": {"name": "Электростанция", "fits": ["mid"], "base": 70000, "want": 0.0, "cap": 0, "spend": 0.0, "open": [0, 24], "who": "МВт·ч", "pay": "Тариф",
		"names": ["Чистая Энергия", "Ветер", "Солнце", "Искра"], "staff": {"tech": 1}},
	"pad": {"name": "Вертолётная площадка", "fits": ["pad"], "base": 95000, "want": 26.0, "cap": 16, "spend": 260.0, "open": [8, 21], "who": "Пассажиров", "pay": "Экскурсия",
		"names": ["Стрекоза", "Высота", "Колибри", "Небо"], "staff": {"pilot": 1}},
	"strip": {"name": "Аэродром", "fits": ["run"], "base": 1300000, "want": 34.0, "cap": 26, "spend": 640.0, "open": [6, 23], "who": "Пассажиров", "pay": "Сбор",
		"names": ["Южный Ветер", "Альбатрос", "Горизонт", "Крыло"], "staff": {"tech": 2, "pilot": 1}},
	"marina": {"name": "Яхтенная марина", "fits": ["pier"], "base": 160000, "want": 40.0, "cap": 10, "spend": 230.0, "open": [6, 23], "who": "Яхт и гостей", "pay": "Стоянка",
		"names": ["Тихая Гавань", "Морской Узел", "Якорь", "Парус"], "staff": {"dock": 2}},
	"auction": {"name": "Аукционный дом", "fits": ["plot"], "base": 420000, "want": 260.0, "cap": 90, "spend": 26.0, "open": [10, 22], "who": "Гостей", "pay": "Вход",
		"names": ["Золотой Молоток", "Первая Ставка", "Наследие", "Кларион"], "staff": {"auct": 1, "cash": 1, "guard": 1}},
	"lab": {"name": "Исследовательский центр", "fits": ["plot"], "base": 520000, "want": 26.0, "cap": 8, "spend": 1100.0, "open": [8, 21], "who": "Заказчиков", "pay": "Испытание",
		"names": ["Вектор", "Импульс", "Прорыв", "Квант"], "staff": {"sci": 2, "admin": 1}},
	"workshop": {"name": "Автомастерская", "fits": ["plot"], "base": 240000, "want": 62.0, "cap": 14, "spend": 390.0, "open": [8, 22], "who": "Клиентов", "pay": "Ремонт",
		"names": ["Автодоктор", "Пятый Цилиндр", "Гаечный Ключ", "Механика"], "staff": {"mech": 2, "cash": 1}},
	"aqua": {"name": "Океанариум", "fits": ["plot", "big"], "base": 620000, "want": 430.0, "cap": 140, "spend": 30.0, "open": [9, 21], "who": "Посетителей", "pay": "Билет",
		"names": ["Синяя Бездна", "Нептун", "Риф", "Океан"], "staff": {"cash": 2, "zoo": 1, "clean": 1}},
	"garden": {"name": "Ботанический сад", "fits": ["plot", "big"], "base": 180000, "want": 330.0, "cap": 150, "spend": 15.0, "open": [8, 21], "who": "Посетителей", "pay": "Билет",
		"names": ["Эдем", "Зелёный Лист", "Магнолия", "Тихий Сад"], "staff": {"garden": 2, "cash": 1}},
	"uni": {"name": "Университет", "fits": ["plot"], "base": 900000, "want": 270.0, "cap": 110, "spend": 130.0, "open": [8, 20], "who": "Студентов", "pay": "Обучение",
		"names": ["Мирадо Университет", "Академия Залива", "Политех", "Новая Школа"], "staff": {"prof": 3, "admin": 2, "clean": 1}},
	"film": {"name": "Киностудия", "fits": ["plot"], "base": 800000, "want": 170.0, "cap": 80, "spend": 42.0, "open": [9, 23], "who": "Гостей", "pay": "Экскурсия",
		"names": ["Мираж Пикчерс", "Сапфир Фильм", "Третий Дубль", "Закат Студио"], "staff": {"oper": 1, "actor": 2, "host": 1, "admin": 1}},
	"tv": {"name": "Телеканал", "fits": ["plot"], "base": 700000, "want": 70.0, "cap": 50, "spend": 14.0, "open": [0, 24], "who": "Гостей студии", "pay": "Реклама",
		"names": ["Мирадо ТВ", "Залив ТВ", "Прайм Сити", "Волна ТВ"], "staff": {"host": 2, "oper": 1, "admin": 1}},
	"fashion": {"name": "Дом моды", "fits": ["plot"], "base": 380000, "want": 250.0, "cap": 80, "spend": 74.0, "open": [10, 22], "who": "Покупателей", "pay": "Покупка",
		"names": ["Веласка", "Дом Мирадо", "Атлас", "Лейла"], "staff": {"tailor": 1, "seller": 1, "cash": 1, "model": 3}},
	"tech": {"name": "Технологическая компания", "fits": ["plot"], "base": 760000, "want": 130.0, "cap": 50, "spend": 120.0, "open": [9, 21], "who": "Покупателей", "pay": "Покупка",
		"names": ["Мирасофт", "Нейрон", "Байтлаб", "Синтез"], "staff": {"prog": 4, "admin": 1}},
	"port": {"name": "Грузовой порт", "fits": ["quay"], "base": 1900000, "want": 420.0, "cap": 40, "spend": 58.0, "open": [0, 24], "who": "Грузов и гостей", "pay": "Портовый сбор",
		"names": ["Мирадо Порт", "Южные Ворота", "Синий Причал", "Большая Вода"], "staff": {"dock": 3, "admin": 1, "guard": 1}},
	"yacht": {"name": "Яхт-клуб", "fits": ["club"], "base": 780000, "want": 170.0, "cap": 40, "spend": 58.0, "open": [8, 24], "who": "Членов клуба и гостей", "pay": "Взнос",
		"names": ["Роял Мирадо", "Семь Ветров", "Белый Парус", "Адмирал"], "staff": {"admin": 1, "waiter": 1, "dock": 1}},
	"hub": {"name": "Логистический центр", "fits": ["plot"], "base": 420000, "want": 150.0, "cap": 28, "spend": 120.0, "open": [0, 24], "who": "Клиентов склада", "pay": "Хранение",
		"names": ["Мирадо Логистик", "Точка Сборки", "Большой Склад", "Перекрёсток"], "staff": {"dock": 2, "admin": 1, "guard": 1}},
	"station": {"name": "Спасательная станция", "fits": ["plot"], "base": 390000, "want": 190.0, "cap": 30, "spend": 130.0, "open": [8, 22], "who": "Гостей и учеников", "pay": "Курсы",
		"names": ["Станция 01", "Красные Ворота", "Феникс", "Южный Пост"], "staff": {"guard": 1, "admin": 1, "oper": 1}},
}
const ORDER := ["hotel", "tower", "mall", "museum", "park", "auction", "workshop", "aqua", "garden", "uni", "film", "tv", "fashion", "tech", "lab", "cafe", "spa", "villas", "beach", "power", "pad", "strip", "marina", "port", "yacht", "hub", "station"]
## name, price of one, how many at most, places a day, money from each visitor (of its own places, or of everybody when it
## has none), how much it draws, staff, what it is
const PARTS := {
	"tower": {
		"flat": ["Пять жилых этажей", 1100000, 6, 40, 330.0, 8.0, {"clean": 1}, "Квартиры с видом на город"],
		"office": ["Пять офисных этажей", 1400000, 6, 60, 285.0, 9.0, {"clean": 1, "guard": 1}, "Фирмы платят больше, чем семьи"],
		"pent": ["Пентхаус", 1600000, 1, 4, 4600.0, 14.0, {"butler": 1}, "Целый этаж под крышей, ваш личный тоже здесь"],
		"shops": ["Магазины внизу", 520000, 1, 0, 34.0, 7.0, {"seller": 2}, "Булочная, цветы и аптека для жильцов"],
		"deck": ["Смотровая площадка", 700000, 1, 90, 58.0, 16.0, {"guide": 1}, "Весь Сан-Мирадо с крыши"],
		"garage": ["Паркинг у дома", 380000, 1, 0, 22.0, 6.0, {"guard": 1}, "Места для жильцов и гостей"],
	},
	"hotel": {
		"std": ["Этаж стандартных номеров", 95000, 8, 24, 250.0, 5.0, {"maid": 1}, "12 номеров"],
		"lux": ["Этаж номеров «Комфорт»", 165000, 5, 16, 540.0, 8.0, {"maid": 1}, "8 номеров с балконами"],
		"suite": ["Этаж люксов", 330000, 3, 8, 1750.0, 14.0, {"maid": 1, "butler": 1}, "4 люкса с террасами"],
		"rest": ["Ресторан", 130000, 1, 0, 48.0, 10.0, {"cook": 2, "waiter": 2}, "Кухня и зал на первом этаже"],
		"pool": ["Бассейн с террасой", 90000, 1, 0, 16.0, 12.0, {"guard": 1}, "Лежаки и бар у воды"],
		"spa": ["Спа", 120000, 1, 0, 34.0, 10.0, {"master": 2}, "Сауна и массаж"],
		"bar": ["Бар на крыше", 85000, 1, 0, 26.0, 10.0, {"barman": 1}, "Вид на весь город"],
		"conf": ["Конференц-зал", 110000, 1, 0, 30.0, 6.0, {"admin": 1}, "Деловые гости в будни"],
	},
	"mall": {
		"food": ["Супермаркет", 160000, 1, 160, 9.0, 10.0, {"seller": 3}, "Продукты каждый день"],
		"clothes": ["Одежда", 120000, 1, 120, 8.0, 9.0, {"seller": 2}, "Одежда и обувь"],
		"tech": ["Техника", 200000, 1, 120, 12.0, 10.0, {"seller": 2}, "Телефоны, компьютеры, приставки"],
		"toys": ["Игрушки", 90000, 1, 80, 5.0, 6.0, {"seller": 1}, "Игрушки и книги"],
		"jewel": ["Ювелирный", 260000, 1, 60, 13.0, 7.0, {"seller": 2, "guard": 1}, "Часы и украшения"],
		"court": ["Фуд-корт", 150000, 1, 200, 11.0, 12.0, {"cook": 3, "clean": 1}, "Столы и пять кухонь"],
		"cinema": ["Кинотеатр", 320000, 1, 240, 10.0, 18.0, {"admin": 1, "cash": 1}, "Большой экран, сеансы весь день"],
		"sport": ["Спорттовары", 110000, 1, 80, 6.0, 6.0, {"seller": 1}, "Мячи, ракетки, форма"],
	},
	"museum": {
		"hall": ["Выставочный зал", 150000, 4, 170, 42.0, 6.0, {"guard": 1}, "Шесть машин на подиумах"],
		"rare": ["Закрытый VIP-зал", 300000, 1, 0, 14.0, 14.0, {"guard": 2}, "Три самые редкие машины на вращающихся кругах"],
		"cafe": ["Кафе", 60000, 1, 0, 9.0, 4.0, {"barman": 1}, "Кофе и пирожные"],
		"gift": ["Сувениры", 50000, 1, 0, 8.0, 3.0, {"seller": 1}, "Модели, открытки, футболки"],
		"guide": ["Экскурсоводы", 25000, 1, 0, 7.0, 8.0, {"guide": 2}, "Рассказывают о каждой машине"],
		"light": ["Световое шоу", 80000, 1, 0, 0.0, 12.0, {}, "Цветные прожекторы над залами"],
	},
	"park": {
		"wheel": ["Колесо обозрения", 380000, 1, 260, 13.0, 22.0, {"oper": 1}, "37 метров, двенадцать кабин"],
		"coaster": ["Американские горки", 780000, 1, 360, 24.0, 40.0, {"oper": 2}, "Вокруг всего парка, два круто падающих спуска"],
		"carousel": ["Карусель", 110000, 1, 180, 7.0, 9.0, {"oper": 1}, "Лошадки и кареты"],
		"tower": ["Башня падения", 260000, 1, 180, 13.0, 18.0, {"oper": 1}, "Вверх на 35 метров — и вниз"],
		"ship": ["Пиратский корабль", 170000, 1, 180, 9.0, 12.0, {"oper": 1}, "Качается почти до переворота"],
		"splash": ["Водная горка", 320000, 1, 220, 13.0, 20.0, {"oper": 1}, "Лодка падает в бассейн, брызги до небес"],
		"food": ["Кафе", 70000, 1, 0, 11.0, 6.0, {"cook": 1, "waiter": 1}, "Хот-доги, вата, мороженое"],
		"gift": ["Тир и призы", 60000, 1, 0, 7.0, 6.0, {"seller": 1}, "Мишки и шары"],
	},
	"cafe": {
		"terrace": ["Терраса", 50000, 1, 60, 62.0, 8.0, {"waiter": 1}, "Столы под зонтами"],
		"kitchen": ["Кухня шеф-повара", 80000, 1, 0, 16.0, 14.0, {"cook": 1}, "Авторское меню"],
		"bar": ["Бар", 45000, 1, 0, 14.0, 7.0, {"barman": 1}, "Соки, коктейли без градуса"],
		"music": ["Живая музыка", 30000, 1, 0, 4.0, 12.0, {"artist": 1}, "Каждый вечер"],
	},
	"spa": {
		"pools": ["Термальные бассейны", 100000, 1, 30, 105.0, 12.0, {"guard": 1}, "Три купели под открытым небом"],
		"sauna": ["Сауны", 60000, 1, 0, 24.0, 8.0, {"master": 1}, "Финская, турецкая, русская"],
		"massage": ["Массаж", 50000, 1, 0, 42.0, 8.0, {"master": 2}, "Четыре кабинета"],
		"garden": ["Сад камней", 30000, 1, 0, 0.0, 12.0, {}, "Тишина и вода"],
	},
	"villas": {
		"villa": ["Вилла", 150000, 4, 4, 980.0, 6.0, {"maid": 1}, "Две спальни и терраса"],
		"pool": ["Свои бассейны", 90000, 1, 0, 260.0, 14.0, {}, "Бассейн у каждой виллы"],
		"butler": ["Дворецкие", 35000, 1, 0, 190.0, 8.0, {"butler": 2}, "Завтрак в постель"],
	},
	"beach": {
		"bar": ["Бар под пальмами", 40000, 1, 0, 15.0, 8.0, {"barman": 1}, "Кокосы со льдом"],
		"sport": ["Водный спорт", 75000, 1, 0, 14.0, 12.0, {"guard": 1}, "Гидроциклы и доски"],
		"stage": ["Сцена", 110000, 1, 0, 12.0, 16.0, {"artist": 2}, "Концерты под звёздами"],
		"lounge": ["Беседки", 50000, 1, 60, 46.0, 8.0, {"waiter": 1}, "Тень, диваны, напитки"],
	},
	"power": {
		"wind": ["Ветряк", 180000, 4, 0, 62.0, 0.0, {}, "До 62 МВт·ч в день, зависит от ветра"],
		"solar": ["Солнечные панели", 130000, 4, 0, 44.0, 0.0, {}, "До 44 МВт·ч в день, зависит от неба"],
		"store": ["Накопитель", 140000, 2, 0, 0.0, 0.0, {}, "Продаёт запас вечером, когда дорого: +15 %"],
	},
	"pad": {
		"taxi": ["Воздушное такси", 120000, 1, 16, 340.0, 8.0, {"pilot": 1}, "Возит гостей с материка"],
		"lounge": ["Зал ожидания", 40000, 1, 0, 30.0, 6.0, {"admin": 1}, "Кофе и вид на море"],
	},
	"strip": {
		"terminal": ["Терминал", 320000, 1, 40, 640.0, 14.0, {"admin": 2, "guard": 1}, "Зал, кофе, выдача багажа"],
		"hangar": ["Ангар", 180000, 1, 4, 1500.0, 4.0, {"tech": 1}, "Стоянка самолётов, ваш всегда готов"],
		"lights": ["Огни полосы", 80000, 1, 10, 640.0, 4.0, {}, "Рейсы и ночью"],
	},
	"marina": {
		"berths": ["Ещё причалы", 110000, 2, 12, 230.0, 6.0, {"dock": 1}, "По двенадцать мест"],
		"ferry": ["Паром", 220000, 1, 60, 38.0, 10.0, {"dock": 1, "pilot": 1}, "Туристы с материка каждый час"],
		"club": ["Яхт-клуб", 150000, 1, 0, 70.0, 14.0, {"waiter": 1, "admin": 1}, "Регаты и прогулки"],
	},
	"auction": {
		"hall": ["Большой зал", 140000, 1, 80, 26.0, 12.0, {"guard": 1}, "Ещё четыре ряда кресел, два лота в день сверху"],
		"vip": ["VIP-ложи", 120000, 1, 10, 210.0, 12.0, {"waiter": 1}, "Богатые покупатели поднимают цены"],
		"expert": ["Эксперты", 70000, 1, 0, 7.0, 8.0, {"expert": 2}, "Проверяют каждую машину: скрытых дефектов нет"],
		"online": ["Торги в сети", 90000, 1, 0, 9.0, 10.0, {"admin": 2}, "Ставки со всего мира"],
		"yard": ["Двор лотов", 60000, 1, 40, 26.0, 8.0, {"guard": 1}, "Машины на улице, три лота в день сверху"],
		"cafe": ["Кафе", 50000, 1, 0, 9.0, 4.0, {"barman": 1}, "Кофе и пирожные"],
	},
	"lab": {
		"engine": ["Моторный стенд", 220000, 1, 4, 1300.0, 8.0, {"sci": 1, "tech": 1}, "Открытия: мощность машин вашей марки"],
		"aero": ["Аэротруба", 380000, 1, 4, 2000.0, 12.0, {"sci": 1}, "Открытия: скорость и прижим"],
		"tyre": ["Шинный барабан", 160000, 1, 4, 1050.0, 6.0, {"sci": 1}, "Открытия: сцепление"],
		"battery": ["Лаборатория батарей", 260000, 1, 4, 1500.0, 9.0, {"sci": 1}, "Открытия: электростанции дают больше"],
		"mat": ["Лаборатория материалов", 200000, 1, 4, 1200.0, 7.0, {"sci": 1}, "Открытия: заводу нужно меньше материалов"],
		"robot": ["Лаборатория роботов", 340000, 1, 4, 1900.0, 11.0, {"sci": 2}, "Открытия: линии заводов быстрее"],
	},
	"workshop": {
		"lift": ["Подъёмник", 60000, 3, 10, 390.0, 6.0, {"mech": 1}, "Ещё один бокс"],
		"tune": ["Тюнинг-цех", 140000, 1, 6, 1300.0, 12.0, {"mech": 1}, "Диски, турбины, подвеска"],
		"paint": ["Покрасочная камера", 120000, 1, 6, 850.0, 8.0, {"mech": 1}, "Любой цвет за час"],
		"wash": ["Мойка", 70000, 1, 40, 26.0, 7.0, {"clean": 1}, "Щётки и пена"],
		"detail": ["Детейлинг", 80000, 1, 6, 560.0, 8.0, {"mech": 1}, "Полировка и химчистка под навесом"],
		"tow": ["Эвакуатор", 90000, 1, 8, 250.0, 8.0, {"mech": 1}, "Привозит сломанные машины со всего города"],
	},
	"aqua": {
		"tunnel": ["Туннель с акулами", 420000, 1, 180, 32.0, 26.0, {"zoo": 1, "guard": 1}, "Стеклянный туннель под водой"],
		"reef": ["Коралловый риф", 240000, 1, 100, 26.0, 16.0, {"zoo": 1}, "Сотня ярких рыб"],
		"jelly": ["Зал медуз", 180000, 1, 80, 22.0, 14.0, {"zoo": 1}, "Светятся в темноте"],
		"dolphin": ["Дельфинарий", 460000, 1, 200, 34.0, 30.0, {"zoo": 2}, "Бассейн под открытым небом и трибуны"],
		"cafe": ["Кафе", 60000, 1, 0, 8.0, 4.0, {"barman": 1}, "Кофе и пирожные"],
		"gift": ["Сувениры", 50000, 1, 0, 7.0, 4.0, {"seller": 1}, "Плюшевые акулы"],
	},
	"garden": {
		"palm": ["Тропическая оранжерея", 220000, 1, 120, 16.0, 18.0, {"garden": 1}, "Пальмы под стеклянным сводом"],
		"cactus": ["Дом кактусов", 90000, 1, 60, 11.0, 8.0, {"garden": 1}, "Пустыня под стеклом"],
		"butterfly": ["Дом бабочек", 120000, 1, 70, 15.0, 14.0, {"garden": 1}, "Садятся прямо на руки"],
		"rose": ["Розарий", 60000, 1, 60, 8.0, 9.0, {"garden": 1}, "Шесть больших клумб"],
		"lake": ["Озеро с мостом", 140000, 1, 60, 9.0, 14.0, {"garden": 1}, "Кувшинки и красный мостик"],
		"japan": ["Японский сад", 110000, 1, 60, 11.0, 12.0, {"garden": 1}, "Сакура, камни, ворота"],
		"cafe": ["Чайный домик", 70000, 1, 0, 7.0, 5.0, {"barman": 1, "waiter": 1}, "Травяной чай и пироги"],
	},
	"uni": {
		"eng": ["Инженерный факультет", 320000, 1, 60, 150.0, 12.0, {"prof": 2}, "Исследования идут быстрее. Курсы: вождение, механика"],
		"med": ["Медицинский факультет", 420000, 1, 50, 210.0, 14.0, {"prof": 2}, "Вас лечат вдвое дешевле. Курсы: медицина, сила"],
		"econ": ["Экономический факультет", 260000, 1, 70, 140.0, 10.0, {"prof": 2}, "Все предприятия работают лучше. Курсы: торговля"],
		"it": ["Факультет информатики", 300000, 1, 70, 160.0, 13.0, {"prof": 2}, "Технологические продукты лучше. Курсы: точность"],
		"air": ["Авиационный факультет", 520000, 1, 30, 340.0, 14.0, {"prof": 1, "pilot": 1}, "Курсы: пилотирование"],
		"lib": ["Библиотека", 140000, 1, 0, 5.0, 10.0, {"admin": 1}, "Тысячи книг"],
		"dorm": ["Общежитие", 280000, 1, 90, 45.0, 10.0, {"guard": 1, "clean": 1}, "Студенты со всей страны"],
		"sport": ["Спортплощадка", 90000, 1, 0, 3.0, 8.0, {}, "Курсы: бег и дыхание"],
	},
	"film": {
		"stage": ["Ещё павильон", 360000, 2, 0, 6.0, 12.0, {"oper": 1, "tech": 1}, "Ещё один фильм одновременно"],
		"city": ["Улица-декорация", 180000, 1, 60, 28.0, 12.0, {"guard": 1}, "Город из фанеры для боевиков"],
		"fx": ["Цех спецэффектов", 280000, 1, 0, 3.0, 10.0, {"tech": 2}, "Зелёный экран: можно снимать фантастику"],
		"post": ["Монтажная", 160000, 1, 0, 0.0, 5.0, {"prog": 2}, "Фильмы выходят быстрее и лучше, мультфильмы"],
		"costume": ["Костюмерная", 90000, 1, 0, 2.0, 5.0, {"tailor": 1}, "Исторические фильмы"],
		"premiere": ["Летний кинотеатр", 120000, 1, 60, 24.0, 12.0, {"cash": 1}, "Премьеры под открытым небом"],
	},
	"tv": {
		"show": ["Студия шоу", 320000, 1, 40, 22.0, 16.0, {"host": 1, "oper": 1}, "Вечернее шоу и викторина со зрителями"],
		"sport": ["Спортивная редакция", 180000, 1, 0, 0.0, 10.0, {"host": 1}, "Спорт и гонки в прямом эфире"],
		"ads": ["Рекламный отдел", 120000, 1, 0, 0.0, 4.0, {"admin": 3}, "Реклама +25 %, больше гостей у всех ваших предприятий"],
		"sat": ["Спутниковые антенны", 260000, 1, 0, 0.0, 12.0, {"tech": 1}, "Зрителей на 30 % больше"],
		"screens": ["Экраны на улицах", 200000, 1, 0, 0.0, 12.0, {"tech": 1}, "Ваш канал на больших экранах в городе"],
	},
	"fashion": {
		"atelier": ["Ателье", 140000, 1, 0, 14.0, 10.0, {"tailor": 3}, "Коллекции лучше, вечерние платья"],
		"shoes": ["Обувь", 120000, 1, 40, 52.0, 8.0, {"seller": 1}, "Стена обуви и свои коллекции"],
		"jewel": ["Украшения", 240000, 1, 0, 18.0, 10.0, {"seller": 1, "guard": 1}, "Витрины с золотом"],
		"online": ["Магазин в сети", 90000, 1, 60, 44.0, 8.0, {"admin": 2}, "Доставка по всей стране"],
	},
	"tech": {
		"soft": ["Отдел разработки", 140000, 3, 0, 4.0, 6.0, {"prog": 4}, "Ещё один продукт одновременно"],
		"dc": ["Дата-центр", 420000, 1, 20, 480.0, 10.0, {"tech": 2}, "Двадцать пять серверных шкафов, облако для компаний"],
		"phones": ["Линия смартфонов", 380000, 1, 40, 170.0, 14.0, {"tech": 3}, "Свои телефоны"],
		"game": ["Игровая студия", 180000, 1, 0, 9.0, 8.0, {"prog": 2, "artist": 1}, "Видеоигры и автоматы для гостей"],
		"robot": ["Роботы", 340000, 1, 10, 620.0, 12.0, {"sci": 1, "tech": 1}, "Домашние помощники"],
	},
	"port": {
		"box": ["Контейнерный терминал", 1100000, 2, 90, 190.0, 14.0, {"dock": 2, "oper": 1}, "Портовый кран и штабеля: ещё 60 мест для грузов, можно работать крановщиком"],
		"store": ["Склад", 380000, 2, 40, 120.0, 6.0, {"dock": 2}, "Стеллажи под крышей: ещё 60 мест, заказы выполняются быстрее"],
		"auto": ["Автотерминал", 420000, 1, 24, 210.0, 7.0, {"oper": 1, "guard": 1}, "Машины ваших заводов уходят за океан: там за них платят больше"],
		"pass": ["Паромный вокзал", 520000, 1, 260, 17.0, 12.0, {"admin": 1, "guard": 1}, "Новый зал у причала 6: на ваших паромах больше пассажиров"],
		"cruise": ["Круизный терминал", 980000, 1, 240, 34.0, 18.0, {"admin": 2, "guard": 1}, "Терминал у причала 5: на ваших лайнерах больше гостей"],
		"dock": ["Ремонтный док", 560000, 1, 6, 1250.0, 6.0, {"mech": 2}, "Чужие суда платят за ремонт, ваши чинят на 40 % дешевле"],
		"fuel": ["Топливный причал", 310000, 1, 14, 330.0, 4.0, {"tech": 1}, "Ваши корабли тратят на топливо на 15 % меньше"],
	},
	"yacht": {
		"dock": ["Причалы клуба", 420000, 2, 24, 290.0, 12.0, {"dock": 1}, "Понтоны у марины: места сдаются другим владельцам, ремонт ваших яхт дешевле"],
		"sale": ["Салон яхт", 520000, 1, 4, 2400.0, 10.0, {"seller": 1}, "Продажа катеров и яхт; вам новая яхта на 6 % дешевле"],
		"fix": ["Верфь", 340000, 1, 5, 980.0, 6.0, {"mech": 2}, "Ремонт и покраска яхт на берегу"],
		"food": ["Ресторан «Кают-компания»", 260000, 1, 70, 44.0, 12.0, {"cook": 1, "waiter": 1}, "Терраса над морем"],
		"lounge": ["Клубные комнаты", 240000, 1, 0, 16.0, 11.0, {"barman": 1}, "Кожаные кресла, камин, бар и полезные знакомства"],
		"race": ["Регаты", 180000, 1, 60, 22.0, 13.0, {"host": 1}, "Гонки катеров вокруг буёв: участвуйте и вы"],
		"tour": ["Экскурсии", 150000, 1, 36, 64.0, 8.0, {"pilot": 1, "guide": 1}, "Катер с капитаном и гидом выходит в море"],
	},
	"hub": {
		"store": ["Склад", 210000, 3, 26, 118.0, 8.0, {"dock": 1}, "Стеллажи до потолка: ещё 80 тонн для своих товаров, остальное место сдаётся"],
		"bays": ["Стоянка и ворота", 130000, 3, 0, 8.0, 5.0, {"dock": 1}, "Ещё шесть своих грузовиков"],
		"sort": ["Сортировочная линия", 240000, 1, 22, 96.0, 9.0, {"oper": 2}, "Конвейер для посылок"],
		"cool": ["Холодильная камера", 190000, 1, 12, 190.0, 6.0, {"tech": 1}, "Фрукты, рыбу и лекарства можно хранить"],
		"fix": ["Ремонтный бокс", 120000, 1, 5, 330.0, 4.0, {"mech": 1}, "Ваши грузовики чинят на 40 % дешевле"],
		"fuel": ["Своя заправка", 110000, 1, 0, 6.0, 3.0, {}, "Топливо для своих грузовиков дешевле на 28 %"],
	},
	"station": {
		"bays": ["Боксы для машин", 140000, 3, 8, 30.0, 6.0, {}, "Ещё три спасательные машины"],
		"train": ["Учебный полигон", 230000, 1, 40, 150.0, 14.0, {"tech": 1}, "Башня и очаги: учения экипажей дешевле и лучше, курсы для всех желающих"],
		"radio": ["Диспетчерский центр", 180000, 1, 10, 60.0, 5.0, {"oper": 1}, "Живое табло и радиомачта: экипажи доезжают на 12 % быстрее"],
		"fix": ["Ремонтный бокс", 130000, 1, 6, 260.0, 4.0, {"mech": 1}, "Машины службы чинят на 40 % дешевле"],
		"pad": ["Вертолётная площадка", 210000, 1, 12, 170.0, 8.0, {}, "Место для спасательного вертолёта"],
	},
}
const ROLES := {"admin": ["Администратор", 110], "maid": ["Горничная", 75], "butler": ["Дворецкий", 150], "cook": ["Повар", 120], "waiter": ["Официант", 80], "barman": ["Бармен", 90],
	"guard": ["Охранник", 100], "clean": ["Уборщик", 65], "cash": ["Кассир", 80], "seller": ["Продавец", 85], "guide": ["Экскурсовод", 95], "oper": ["Оператор", 95], "master": ["Мастер", 120],
	"tech": ["Техник", 130], "pilot": ["Пилот", 240], "dock": ["Матрос", 90], "artist": ["Артист", 140],
	"prof": ["Профессор", 190], "sci": ["Учёный", 210], "mech": ["Механик", 125], "actor": ["Актёр", 180], "host": ["Ведущий", 200], "prog": ["Программист", 180], "tailor": ["Портной", 115], "model": ["Модель", 160],
	"garden": ["Садовник", 85], "zoo": ["Смотритель", 110], "auct": ["Аукционист", 220], "expert": ["Эксперт", 170]}
## what an island gains from the ways to get there: tourists a day
const WAYS := {"pier": 26.0, "marina": 24.0, "ferry": 85.0, "pad": 14.0, "taxi": 30.0, "strip": 70.0, "terminal": 110.0, "lights": 25.0}
const LOOKS := {"wall": ["f4f1ea", "e9d8b8", "d98c6a", "8fb7c9", "9db59a", "5a6472", "2b2f3a", "c9b6d6"], "accent": ["0f766e", "d4a017", "b4232a", "1d4ed8", "ea580c", "15803d", "7c3aed", "111827"],
	"light": ["ffd9a0", "ffffff", "9fd8ff", "ff9ecb", "a7f3a0"]}

static func st() -> Dictionary:
	return Game.life["firm"]

static func is_kind(k: String) -> bool:
	return KINDS.has(k)

static func rec(id: String) -> Dictionary:
	return Land.site(id)

## own enterprises, those of the city first
static func owned() -> Array:
	return Land.st().keys().filter(func(i: String) -> bool: return KINDS.has(String(Land.st()[i].get("kind", ""))))

static func of_kind(k: String) -> Array:
	return owned().filter(func(i: String) -> bool: return String(Land.st()[i]["kind"]) == k)

static func has_kind(k: String) -> bool:
	return Land.st().values().any(func(b: Dictionary) -> bool: return String(b.get("kind", "")) == k)

## is there an enterprise of this kind with this part?
static func has_part(k: String, p: String) -> bool:
	return Land.st().values().any(func(b: Dictionary) -> bool: return String(b.get("kind", "")) == k and part(b, p) > 0)

static func place_kind(id: String) -> String:
	return String(Land.place(id).get("size", "plot"))

static func kinds_for(id: String) -> Array:
	return ORDER.filter(func(k: String) -> bool: return place_kind(id) in KINDS[k]["fits"])

static func isle(id: String) -> String:
	return PrivateIsles.isle_of(id) if PrivateIsles.is_site(id) else ""

# ------------------------------------------------------------------ the building
static func new_building(kind: String, name := "") -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var b := {"kind": kind, "name": name if name != "" else String((k["names"] as Array)[(owned().size() + Game.day) % 4]), "parts": {}, "own": {}, "slots": [], "show": [], "price": 1.0, "wage": 1.0,
		"staff": {}, "auto": true, "manager": false, "rep": 55.0, "ads": 0, "till": 0.0, "day": {"vis": 0.0, "rev": 0.0}, "log": [], "total": 0,
		"look": {"wall": LOOKS["wall"][0], "accent": LOOKS["accent"][ORDER.find(kind) % 8], "light": LOOKS["light"][0]}}
	match kind:
		"hotel": b["parts"] = {"std": 2}
		"tower": b["parts"] = {"flat": 1, "office": 1}
		"museum": b["parts"] = {"hall": 1}
		"villas": b["parts"] = {"villa": 1}
		"power": b["parts"] = {"wind": 1}
		"park":
			b["parts"] = {"carousel": 1}
			b["slots"] = ["carousel", "", "", "", "", ""]
	b["staff"] = need(b)
	return b

static func part(b: Dictionary, p: String) -> int:
	return int((b["parts"] as Dictionary).get(p, 0))

static func cost(b: Dictionary) -> int:
	var c := int(KINDS[b["kind"]]["base"])
	for p: String in b["parts"]:
		c += int(PARTS[b["kind"]][p][1]) * part(b, p)
	return c

## floors of a hotel all together; how many the place carries
static func floors(b: Dictionary) -> int:
	return part(b, "std") + part(b, "lux") + part(b, "suite")

static func max_floors(id: String) -> int:
	return 8 if PrivateIsles.is_site(id) else 14

static func build(id: String, plan: Dictionary) -> String:
	var kind := String(plan["kind"])
	if not Land.owned(id):
		return "Сначала купите этот участок."
	if Land.kind_of(id) != "":
		return "Здесь уже стоит здание."
	if not kind in kinds_for(id):
		return "На этом участке такое здание не поместится."
	if not Game.spend(cost(plan), "Строительство: %s «%s»" % [KINDS[kind]["name"], plan["name"]]):
		return "Не хватает денег: нужно $%s." % Life.fmt(cost(plan))
	Land.build(id, plan.duplicate(true))
	return ""

static func can_add(id: String, p: String) -> String:
	var b := rec(id)
	var r: Array = PARTS[b["kind"]][p]
	if part(b, p) >= int(r[2]):
		return "Больше здесь не построить."
	if String(b["kind"]) == "hotel" and p in ["std", "lux", "suite"] and floors(b) >= max_floors(id):
		return "Выше строить нельзя: предел %d этажей." % max_floors(id)
	if String(b["kind"]) == "park" and p != "coaster" and not "" in (b["slots"] as Array):
		return "Все шесть площадок заняты."
	return ""

## buy a part; slot: where in the park it goes (-1: the first free place)
static func add(id: String, p: String, slot := -1) -> String:
	var e := can_add(id, p)
	if e != "":
		return e
	var b := rec(id)
	var r: Array = PARTS[b["kind"]][p]
	if not Game.spend(int(r[1]), "%s: %s" % [b["name"], r[0]]):
		return "Не хватает денег: нужно $%s." % Life.fmt(int(r[1]))
	(b["parts"] as Dictionary)[p] = part(b, p) + 1
	if String(b["kind"]) == "park" and p != "coaster":
		var sl: Array = b["slots"]
		if slot < 0 or slot >= sl.size() or String(sl[slot]) != "":
			slot = sl.find("")
		sl[slot] = p
	for role: String in (r[6] if String(b["kind"]) != "mall" else {}):
		(b["staff"] as Dictionary)[role] = int((b["staff"] as Dictionary).get(role, 0)) + int(r[6][role])
	Progress.add_xp(40, "biz")
	Land.changed(id)
	return ""

## take a part away again: half of its price comes back
static func remove(id: String, p: String) -> String:
	var b := rec(id)
	if part(b, p) <= 0:
		return "Этого здесь нет."
	if p in ["flat", "office"] and part(b, "flat") + part(b, "office") <= 1 or p in ["std", "lux", "suite"] and floors(b) <= 1 or p in ["hall", "villa", "wind"] and part(b, p) <= 1 and String(b["kind"]) in ["museum", "villas"]:
		return "Последнее убрать нельзя."
	var r: Array = PARTS[b["kind"]][p]
	b["parts"][p] = part(b, p) - 1
	if String(b["kind"]) == "park" and p != "coaster":
		b["slots"][(b["slots"] as Array).find(p)] = ""
	if bool(b["auto"]):
		b["staff"] = need(b)
	Bank.credit(int(r[1]) / 2, "%s: продано, %s" % [b["name"], r[0]])
	Land.changed(id)
	return ""

## the rides of a park change places
static func swap(id: String, a: int, z: int) -> void:
	var sl: Array = rec(id)["slots"]
	var t: Variant = sl[a]
	sl[a] = sl[z]
	sl[z] = t
	Land.changed(id)

static func rename(id: String, t: String) -> String:
	t = t.strip_edges()
	if t.length() < 2:
		return "Слишком короткое название."
	rec(id)["name"] = t.left(24)
	Land.changed(id)
	return ""

static func set_look(id: String, key: String, v: Variant) -> void:
	rec(id)["look"][key] = v
	Land.changed(id)

# ------------------------------------------------------------------ staff
static func need(b: Dictionary) -> Dictionary:
	var out: Dictionary = (KINDS[b["kind"]]["staff"] as Dictionary).duplicate()
	for p: String in b["parts"]:
		if String(b["kind"]) == "mall" and not bool((b["own"] as Dictionary).get(p, false)):
			continue            # (the tenant brings his own people)
		var r: Dictionary = PARTS[b["kind"]][p][6]
		for role: String in r:
			out[role] = int(out.get(role, 0)) + int(r[role]) * part(b, p)
	return out

static func staff_n(b: Dictionary) -> int:
	var n := 0
	for r in b["staff"]:
		n += int(b["staff"][r])
	return n + int(bool(b["manager"]))

static func wages(b: Dictionary) -> int:
	var w := 0.0
	for r: String in b["staff"]:
		w += int(b["staff"][r]) * int(ROLES[r][1])
	return int(w * float(b["wage"])) + (MANAGER if bool(b["manager"]) else 0)

## 1 with everybody there and paid as usual
static func service(b: Dictionary) -> float:
	var nd := need(b)
	var f := 0.0
	for r: String in nd:
		f += clampf(float(int((b["staff"] as Dictionary).get(r, 0))) / float(int(nd[r])), 0.0, 1.0)
	f = f / nd.size() if not nd.is_empty() else 1.0
	return f * clampf(0.55 + 0.45 * float(b["wage"]), 0.6, 1.15) * (1.06 if bool(b["manager"]) else 1.0) * (1.0 + Works.boost("service") + Corp.boost("service") + (0.03 if has_part("uni", "econ") else 0.0))

static func hire(id: String, role: String, by: int) -> String:
	var b := rec(id)
	var n := int((b["staff"] as Dictionary).get(role, 0)) + by
	if n < 0:
		return "Увольнять некого."
	if by > 0 and n > int(need(b).get(role, 0)):
		return "Больше людей здесь не нужно."
	b["auto"] = false
	b["staff"][role] = n
	return ""

# ------------------------------------------------------------------ demand and money
## how many people pass: the city's plots as they are, an island lives on its tourists
static func flow(id: String) -> float:
	var i := isle(id)
	if i != "":
		return tourism(i) / 150.0
	return Land.traffic(id) * sqrt(Land.wealth(id))

## tourists who come to the island in a day
static func tourism(i: String) -> float:
	var n: float = WAYS["pier"]
	var draw := 0.0
	for id: String in PrivateIsles.sites(i):
		var b := rec(id)
		if not KINDS.has(String(b.get("kind", ""))):
			continue
		draw += pull(b)
		if WAYS.has(b["kind"]):
			n += float(WAYS[b["kind"]])
		for p: String in b["parts"]:
			if WAYS.has(p):
				n += float(WAYS[p])
	return n * (0.45 + minf(draw / 160.0, 1.6)) * season(true)

static func season(sea: bool) -> float:
	match Season.now():
		"summer": return 1.25 if sea else 1.1
		"winter": return 0.75 if sea else 0.95
	return 1.0

static func pull(b: Dictionary) -> float:
	var t := 8.0
	for p: String in b["parts"]:
		var n := part(b, p)
		t += float(PARTS[b["kind"]][p][5]) * (1.0 + 0.45 * (n - 1))
	if String(b["kind"]) == "museum":
		t += show_pull(b)
	return t

## the cars in the museum: dear ones, rare ones, different makes
static func show_pull(b: Dictionary) -> float:
	var t := 0.0
	var makes := {}
	for m: String in shown(b):
		var s := VehicleCatalog.spec(m)
		t += clampf(1.2 * log(maxf(float(s["price"]), 5000.0) / 5000.0), 0.4, 6.0) * (0.35 if makes.has(m) else 1.0)
		makes[m] = true
	return t

## models in the halls: what the player has put there, otherwise borrowed cars of other makers
static func shown(b: Dictionary) -> Array:
	var out: Array = (b["show"] as Array).filter(func(m: String) -> bool: return VehicleCatalog.all().has(m))
	return out.slice(0, show_room(b))

## "650 л.с. • 320 км/ч" (the made-up makes have no horse-power on paper)
static func car_line(m: String) -> String:
	var s := VehicleCatalog.spec(m)
	return ("%d л.с. • " % int(s["hp"]) if s.has("hp") else "") + "%d км/ч" % int(s["top"])

static func show_room(b: Dictionary) -> int:
	return part(b, "hall") * 6 + part(b, "rare") * 3

static func cap(b: Dictionary) -> int:
	var c := int(KINDS[b["kind"]]["cap"])
	for p: String in b["parts"]:
		c += int(PARTS[b["kind"]][p][3]) * part(b, p)
	return c

## visitors a day
static func want(id: String, b: Dictionary) -> float:
	var k: Dictionary = KINDS[b["kind"]]
	var w := float(k["want"]) * flow(id) * (0.55 + pull(b) / 75.0)
	w *= lerpf(0.4, 1.4, clampf(float(b["rep"]) / 100.0, 0.0, 1.0))
	w *= pow(float(b["price"]), -1.7)
	if int(b["ads"]) > 0:
		w *= 1.35
	if isle(id) == "":
		w *= season(false)
	if String(b["kind"]) == "workshop":
		w *= 1.0 + 0.08 * mini(of_kind("workshop").size() - 1, 8)       # (a chain: people know the name)
	w *= 1.0 + Works.boost("want") + TvShow.push() + Rescue.calm() + Cosmos.boost("net")
	if String(b["kind"]) in ["park", "beach", "garden"] and Game.weather in ["rain", "heavy_rain", "storm", "snow", "blizzard"]:
		w *= 0.45
	if int(b.get("fed", 0)) > Game.day:
		w *= 1.08       # (well supplied by one's own trucks)
	w *= Regions.k(Regions.of_site(id)) * (1.0 + Corp.boost("want")) * CityGrow.crowd(id)
	return w * float((st()["market"] as Dictionary).get(b["kind"], 1.0)) * (1.1 if Progress.has_perk("business") else 1.0)

## money a day when so many come (without the costs)
static func takings(b: Dictionary, n: float) -> float:
	var kd := String(b["kind"])
	var k: Dictionary = KINDS[kd]
	var all := maxi(cap(b), 1)
	var full := clampf(n / all, 0.0, 1.0)
	var t := full * int(k["cap"]) * float(k["spend"])
	if kd == "power":
		return 0.0
	for p: String in b["parts"]:
		var r: Array = PARTS[kd][p]
		if kd in ["mall", "park"]:
			# everybody goes everywhere: a shop or a ride gets its share of all the visitors
			var m := 1.0
			if kd == "mall":
				m = 1.0 if bool((b["own"] as Dictionary).get(p, false)) else 0.62
			t += full * all * float(r[4]) * m
		elif int(r[3]) > 0:
			t += full * int(r[3]) * part(b, p) * float(r[4])
		else:
			t += full * all * float(r[4])
	return t * float(b["price"]) * clampf(service(b), 0.25, 1.2) * Tower.k(b)

## MWh a day from wind and sun as they are now, and what the player's island uses up himself
static func energy(b: Dictionary) -> float:
	if String(b["kind"]) != "power":
		return 0.0
	var wind: float = {"clear": 0.55, "cloudy": 0.75, "rain": 0.9, "heavy_rain": 1.0, "storm": 1.0, "fog": 0.25, "snow": 0.7, "blizzard": 1.0}.get(Game.weather, 0.6)
	var sun: float = {"clear": 1.0, "cloudy": 0.65, "rain": 0.35, "heavy_rain": 0.2, "storm": 0.15, "fog": 0.45, "snow": 0.4, "blizzard": 0.15}.get(Game.weather, 0.6)
	return (part(b, "wind") * float(PARTS["power"]["wind"][4]) * wind + part(b, "solar") * float(PARTS["power"]["solar"][4]) * sun) * (1.0 + Works.boost("energy"))

static func used(b: Dictionary) -> float:
	return cost(b) / 60000.0 if String(b["kind"]) != "power" else 0.0

## of the island: [made, used] MWh a day
static func grid(i: String) -> Vector2:
	var v := Vector2.ZERO
	for id: String in PrivateIsles.sites(i):
		var b := rec(id)
		if KINDS.has(String(b.get("kind", ""))):
			v += Vector2(energy(b), used(b))
	return v

## a day of the building itself: repairs, current
static func upkeep(id: String, b: Dictionary) -> int:
	var u := cost(b) * UPKEEP * (1.0 - Works.boost("upkeep")) * (1.0 - Corp.boost("upkeep"))
	var i := isle(id)
	if i != "" and String(b["kind"]) != "power":
		var g := grid(i)
		u += cost(b) * DIESEL * clampf(1.0 - g.x / maxf(g.y, 1.0), 0.0, 1.0)
	elif i == "" and String(b["kind"]) != "power":
		u -= used(b) * Energo.BASE * (1.0 - Energo.own_price())          # (current from one's own network)
	return maxi(int(u), 0)

static func gross(id: String, b: Dictionary) -> float:
	if String(b["kind"]) == "power":
		var g := energy(b)
		var i := isle(id)
		if i != "":
			g = maxf(g - grid(i).y * g / maxf(maxf(grid(i).x, g), 1.0), 0.0)
		return g * 112.0 * float(b["price"]) * (1.0 + 0.15 * part(b, "store")) * clampf(service(b), 0.3, 1.1)
	return takings(b, minf(want(id, b), cap(b))) * premium(isle(id)) + (TvShow.income(b) if String(b["kind"]) == "tv" else Works.income(b))

## guests of a private island pay more: the more there is on it, the more it is a resort
static func premium(i: String) -> float:
	return 1.0 if i == "" else 1.35 + 1.5 * minf(tourism(i) / 900.0, 1.0)

static func estimate(id: String) -> int:
	var b := rec(id)
	return int((gross(id, b) + (Auction.commission(b) if String(b["kind"]) == "auction" else 0.0)) * (1.0 - TAX)) - wages(b) - upkeep(id, b)

static func total_estimate() -> int:
	var t := 0
	for id: String in owned():
		t += estimate(id)
	return t

static func is_open(b: Dictionary, h := -1.0) -> bool:
	var o: Array = KINDS[b["kind"]]["open"]
	var t := Game.time_hours if h < 0.0 else h
	return t >= float(o[0]) and t < float(o[1])

## visitors who are there at this hour
static func here(id: String) -> int:
	var b := rec(id)
	if not is_open(b) or String(b["kind"]) == "power":
		return 0
	var n := minf(want(id, b), cap(b))
	if String(b["kind"]) in ["hotel", "villas", "tower"]:
		return roundi(n)
	return roundi(n * curve(b) / hours(b) * 2.0)

static func hours(b: Dictionary) -> float:
	var o: Array = KINDS[b["kind"]]["open"]
	return float(o[1]) - float(o[0])

## busy in the afternoon, quiet at both ends of the day (the middle value over the open hours is 1)
static func curve(b: Dictionary) -> float:
	if String(b["kind"]) in ["hotel", "villas", "power", "tower"]:
		return 1.0
	var o: Array = KINDS[b["kind"]]["open"]
	var x := (Game.time_hours - float(o[0])) / hours(b)
	return clampf(0.35 + 1.02 * sin(PI * clampf(x, 0.0, 1.0)), 0.3, 1.4)

static func tick(h: float) -> void:
	for id: String in owned():
		var b := rec(id)
		Works.tick(id, b, h)
		if not is_open(b):
			continue
		var f := h / hours(b) * curve(b)
		var n := minf(want(id, b), cap(b)) if String(b["kind"]) != "power" else energy(b)
		var g := gross(id, b) * f * randf_range(0.85, 1.15)
		b["till"] = float(b["till"]) + g
		b["day"]["vis"] = float(b["day"]["vis"]) + n * f
		b["day"]["rev"] = float(b["day"]["rev"]) + g
		var goal := 48.0 + 52.0 * (service(b) - 0.62) + pull(b) * 0.16 - 55.0 * (float(b["price"]) - 1.0)
		b["rep"] = clampf(move_toward(float(b["rep"]), goal, h * 0.45), 5.0, 100.0)

static func daily() -> void:
	market_day()
	Auction.midnight()
	var all := 0
	var list := owned()
	for id: String in list:
		var b := rec(id)
		if bool(b["auto"]) or bool(b["manager"]):
			b["staff"] = need(b)
		var rev := int(float(b["till"]))
		var w := wages(b)
		var u := upkeep(id, b)
		var tax := int(maxi(rev, 0) * TAX)
		Works.daily(b)
		Tower.daily(b)
		var p := rev - w - u - tax
		b["till"] = 0.0
		b["total"] = int(b["total"]) + p
		(b["log"] as Array).push_front({"d": Game.day - 1, "vis": int(float(b["day"]["vis"])), "rev": rev, "wage": w, "up": u, "tax": tax, "profit": p})
		if (b["log"] as Array).size() > 7:
			(b["log"] as Array).resize(7)
		b["day"] = {"vis": 0.0, "rev": 0.0}
		b["ads"] = maxi(int(b["ads"]) - 1, 0)
		if bool(b["manager"]) and int(b["ads"]) == 0 and p > ad_cost(b) * 4 and Game.spend(ad_cost(b), "Реклама: " + String(b["name"])):
			b["ads"] = 3
		all += p
		if p > 0:
			Bank.credit(p, "Прибыль: " + String(b["name"]))
			Progress.count("biz_profit", p)
			Progress.add_xp(10 + mini(p / 200, 80), "biz")
		elif p < 0 and Game.charge(-p, "Убыток: " + String(b["name"])) > 0:
			b["rep"] = maxf(5.0, float(b["rep"]) - 8.0)
			PhoneData.message("biz", "«%s»: нечем платить людям и за ремонт. Дела идут хуже." % b["name"], true)
	if not list.is_empty():
		PhoneData.message("biz", "Империя, итог дня: предприятий %d, %s$%s." % [list.size(), "+" if all >= 0 else "−", Life.fmt(absi(all))])

static func ad_cost(b: Dictionary) -> int:
	return maxi(1500, int(cost(b) * 0.008))

static func advertise(id: String) -> String:
	var b := rec(id)
	if int(b["ads"]) >= 9:
		return "Реклама уже оплачена на %d дней вперёд." % int(b["ads"])
	if not Game.spend(ad_cost(b), "Реклама: " + String(b["name"])):
		return "Нужно $%s." % Life.fmt(ad_cost(b))
	b["ads"] = int(b["ads"]) + 3
	return ""

# ------------------------------------------------------------------ the market: other companies
## name, what they do, worth in millions at the beginning
const RIVALS := [["Кейн Холдинг", "hotel", 940.0], ["Палма Групп", "mall", 610.0], ["Вега Авто", "museum", 380.0], ["Карнавал Инк", "park", 295.0], ["Лагуна Резортс", "beach", 520.0],
	["Мирадо Энерго", "power", 760.0], ["Норд Марин", "port", 440.0], ["Гурман и Ко", "cafe", 120.0], ["Скай Лайн", "strip", 830.0], ["Уайт Спа", "spa", 90.0],
	["Дом «Кларк и сын»", "auction", 210.0], ["Быстрый Ключ", "workshop", 140.0], ["Залив Студиос", "film", 690.0], ["Сити Медиа", "tv", 880.0], ["Вокс Системс", "tech", 1320.0], ["Мадам Дюваль", "fashion", 270.0]]

static func rivals() -> Dictionary:
	var r: Dictionary = st()["rivals"]
	for q: Array in RIVALS:
		if not r.has(q[0]):
			r[q[0]] = float(q[2])
	return r

## the others grow, shrink and fight for customers: demand in every trade goes up and down
static func market_day() -> void:
	var r := rivals()
	var m: Dictionary = st()["market"]
	for q: Array in RIVALS:
		r[q[0]] = maxf(float(r[q[0]]) * randf_range(0.985, 1.022), 5.0)
	for k: String in ORDER:
		m[k] = clampf(move_toward(float(m.get(k, 1.0)), 1.0, 0.03) + randf_range(-0.03, 0.03), 0.8, 1.2)
	if owned().is_empty() or randf() > 0.3:
		return
	var id := String(owned()[randi() % owned().size()])
	var kd := String(rec(id)["kind"])
	for q2: Array in RIVALS:
		if q2[1] == kd:
			if randf() < 0.55:
				m[kd] = maxf(float(m[kd]) - 0.14, 0.75)
				PhoneData.message("biz", "Компания «%s» снизила цены: %s. Клиентов у вас меньше, помогут реклама и хорошая работа." % [q2[0], String(KINDS[kd]["name"]).to_lower()])
			else:
				m[kd] = minf(float(m[kd]) + 0.14, 1.25)
				PhoneData.message("biz", "Компания «%s» закрыла одно из своих мест: %s. Её клиенты идут к вам." % [q2[0], String(KINDS[kd]["name"]).to_lower()])

# ------------------------------------------------------------------ the whole empire
## [what, how many, people, profit of the last day] for everything the player runs
static func books() -> Array:
	var out := []
	var last := func(l: Array) -> int: return int((l[0] as Dictionary).get("profit", 0)) if not l.is_empty() else 0
	var by := {}
	for id: String in owned():
		var b := rec(id)
		var q: Array = by.get(b["kind"], [String(KINDS[b["kind"]]["name"]), 0, 0, 0])
		by[b["kind"]] = [q[0], int(q[1]) + 1, int(q[2]) + staff_n(b), int(q[3]) + int(last.call(b["log"]))]
	for k: String in ORDER:
		if by.has(k):
			out.append(by[k])
	var d := ["Автосалоны", 0, 0, 0]
	for i: String in Land.of_kind("dealer"):
		var b2 := Dealers.st(i)
		d = [d[0], int(d[1]) + 1, int(d[2]) + (b2["staff"] as Array).size(), int(d[3]) + int(last.call(b2["log"]))]
	var f := ["Автозаводы", 0, 0, 0]
	for i2: String in Land.of_kind("factory"):
		var b3 := Factory.st(i2)
		f = [f[0], int(f[1]) + 1, int(f[2]) + _heads(b3), int(f[3]) + int(last.call(b3["log"]))]
	var z := ["Городские предприятия", 0, 0, 0]
	for i3 in Business.owned():
		z = [z[0], int(z[1]) + 1, int(z[2]) + Business.staff_count(String(i3)), int(z[3]) + int(last.call(Business.st(String(i3))["log"]))]
	for q2: Array in [d, f, z]:
		if int(q2[1]) > 0:
			out.append(q2)
	return out + Corp.book() + Energo.book() + Wings.book() + Rotor.book() + Fleet.book() + Rail.book() + Transit.book() + Haul.book() + Rescue.book() + OwnCity.book() + Cosmos.book() + UnderCity.book() + Ski.book() + Robo.book() + Atelier.book() + Expo.book() + Resort.book() + NatPark.book()

static func _heads(b: Dictionary) -> int:
	var c := 0
	for r in b["staff"]:
		c += int(b["staff"][r])
	return c

## everything the player has, in dollars
static func worth() -> int:
	var t := Game.funds() + Land.total_value() + Corp.worth() + Energo.worth() + Wings.worth() + Rotor.worth() + Fleet.worth() + Harbour.worth() + Rail.worth() + Transit.worth() + Haul.worth() + Rescue.worth() + OwnCity.worth() + Cosmos.worth() + UnderCity.worth() + Ski.worth() + Robo.worth() + Atelier.total_worth() + Expo.worth() + Manor.worth() + Resort.worth() + NatPark.worth() + Hq.worth() + Regions.worth()
	for i: String in PrivateIsles.st():
		t += int(PrivateIsles.st()[i].get("paid", 0))
	for p in Game.owned_properties:
		t += int(PropertyCatalog.info(String(p)).get("price", 0))
	for v: Dictionary in Game.owned_vehicles:
		t += int(VehicleCatalog.spec(String(v["model"]))["price"]) * 7 / 10
	return t

## [[name, millions, is it the player], …] the richest first
static func ranking() -> Array:
	var out := [["Ваша империя", worth() / 1000000.0, true]]
	for q: String in rivals():
		out.append([q, float(rivals()[q]), false])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	return out
