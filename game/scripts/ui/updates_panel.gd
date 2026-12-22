class_name UpdatesPanel
extends Control
## «Что нового» / «Обновления»: every update of the game with its description. Opens by itself once after each
## update, later with the button in the main menu. A new update = a new entry at the top of LIST.

signal closed

## [version, date, name, [what is new]], the newest first
const LIST := [
	["3.1", "22.12.2026", "Гонки", [
		"Автодром на западном берегу: две трассы, боксы, трибуны со зрителями и прямая скорости 3,1 км",
		"Гонки с умными соперниками: кольцевые, городские по перекрытым улицам, на выбывание, на время и драг",
		"Пять классов машин — от обычных до экстремальных прототипов; машину можно взять напрокат",
		"Шесть чемпионатов с таблицами, очками и призами до 3 миллионов",
		"Своя гоночная команда: пилоты, механики, инженер, спонсоры и боксы",
		"Полигон: разгон, максималка, тормоза, змейка, сцепление, мокрая полоса и снежный зал — и сравнение настроек",
		"Приложение «Автоспорт» в телефоне и шесть новых достижений",
		"Водитель сидит под крышей, а не торчит из неё; стоящая машина больше не катится назад"]],
	["3.0", "22.12.2026", "Автомобильная империя", [
		"19 участков по всей карте: купите землю или готовое здание и стройте своё",
		"Свой автосалон: размер, архитектура, цвета, свет, новые залы, цены, скидки, реклама и продавцы",
		"Живые покупатели: заходят, сравнивают машины, спрашивают продавцов и уезжают на купленном",
		"Свой завод: линии сборки, рабочие, материалы, партии — видно, как машина собирается шаг за шагом",
		"Личный подземный паркинг: этажи, сотни мест, лифты, ворота, камеры и залы для редких машин",
		"Просмотр коллекции и быстрый переход к любой своей машине",
		"Сохранения сами переходят из старой версии игры; окно «Перенос сохранений» в меню «Загрузить»",
		"У всех машин видны колёса и колёсные арки"]],
	["2.5", "22.12.2026", "Своя марка машин и языки", [
		"Конструктор: своя марка, логотип и машины — кузов, двигатель, шины, подвеска, салон, раскраска",
		"Гоночные настройки для своих и настоящих машин: сухая трасса, дождь, снег, драг, предел",
		"Одиннадцать видов шин, разные двигатели — от городских до экспериментального",
		"Приложение «Автоимперия» в телефоне",
		"Игра на 58 языках: кнопка «Язык» в главном меню и в настройках",
		"Можно добавить любой свой язык через таблицу"]],
	["2.2", "22.12.2026", "Карта: исправления", [
		"Кирпичные стены больше не рябят издалека",
		"Пассажиры метро и жильцы домов не застревают у выхода: обходят ограждения и скамейки"]],
	["2.1", "22.12.2026", "Деньги без границ", [
		"Денег может быть намного больше 2 миллиардов — до 9 квадриллионов",
		"Окно читера: кнопки «+1 миллиард», «+1 триллион» и «Максимум денег»"]],
	["2.0", "22.12.2026", "LIFE & CITY — симулятор жизни", [
		"Банк: счёт, карта, банкоматы, переводы и кредиты",
		"Смартфон (Tab): звонки, сообщения, карта, банк, работа, недвижимость и машины",
		"Покупка, продажа и обмен машин, подержанные авто, гаражи и коллекция",
		"Свой бизнес: сотрудники, зарплаты, расходы и прибыль",
		"Квартиры, дома, особняки и офисы: мебель, аренда и доход",
		"Живой город: жители с распорядком дня, часы пик, пробки и происшествия",
		"Штрафы, арест и тюрьма; скорая помощь, страховка и работа врачом",
		"Спорт, рыбалка, автоконкурсы, кафе и развлекательный центр",
		"Времена года, снег и туман; погода влияет на управление машиной",
		"Опыт, навыки, репутация и достижения",
		"Водители пропускают пешеходов, исправлены десятки мест на карте",
		"Кнопка «Обновления» в главном меню и это окно"]],
	["1.6", "22.12.2026", "Стабильность", [
		"Игру проверяет «случайный игрок»: он нажимает всё подряд и ищет ошибки",
		"Все 20 миссий выдерживают смерть, арест, побег и выход в меню в любой момент",
		"Сломанные машины исчезают, задания и сохранения работают надёжнее"]],
	["1.5", "21.12.2026", "Тюнинг, третья глава и светлые ночи", [
		"Тюнинг: турбина, тормоза, подвеска и подсветка днища любого цвета",
		"Новые сюжетные миссии третьей главы",
		"Ночью стало светлее, яркость ночи можно выбрать в настройках",
		"Фары светят шире, машины и мотоциклы больше не заносит на малой скорости",
		"Припасы в окне читера: патроны ко всему оружию или к одному"]],
	["1.4", "20.12.2026", "Большая карта, поезда и метро", [
		"Город в пустыне, остров Лагуна с курортом и море вокруг всей карты",
		"Скоростной поезд с острым носом; за поезд можно зацепиться и ехать снаружи",
		"Подземное метро: 3 линии и 14 станций с пассажирами",
		"Вторая глава сюжета и настройка уровня насилия",
		"РПГ, гранатомёт, новые гранаты и мины C4",
		"Машины тонут в воде, дороги и дома на склонах стоят ровно"]],
	["1.3", "19.12.2026", "Красивее и быстрее, трюки на мотоциклах", [
		"Мягкие тени, свет фонарей и новое небо — при меньшей нагрузке на компьютер",
		"Вилли, стоппи, сальто, бочка и банни-хоп",
		"46 настоящих моделей мотоциклов, скутеров и велосипедов"]],
	["1.2", "17.12.2026", "Настоящие машины, заправки и окно читера", [
		"Настоящие марки и модели автомобилей",
		"У каждой машины свой бак: заправки, касса и побег без оплаты",
		"Окно читера: деньги, машины, люди, погода, телепорт, полиция"]],
	["1.1", "17.12.2026", "Работа, больница и оптимизация", [
		"12 профессий и район «Кастильо» с больницей",
		"Маршрут GPS по клику на карте",
		"Игра быстрее на слабых компьютерах: город загружается по частям",
		"Исправлены люди, идущие задом наперёд, и машины, едущие сами"]],
	["1.0", "16.12.2026", "Первая версия", [
		"Открытый город Сан-Мирадо, созданный кодом",
		"Машины, мотоциклы, лодки, вертолёт и самолёт",
		"Первые 10 сюжетных миссий, полиция, оружие, магазины и сохранения"]],
]

var _scroll: ScrollContainer

static func version() -> String:
	return String(LIST[0][0])

## is there an update this player has not been shown yet?
static func unseen() -> bool:
	return String(Settings.g("seen_version")) != version()

static func mark_seen() -> void:
	Settings.set_value("seen_version", version(), false)
	Settings.save_config()

## fresh: opened by itself after an update
func setup(fresh: bool) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_top", 40)
	mc.add_theme_constant_override("margin_bottom", 40)
	add_child(mc)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(980, 0)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.09, 1.0)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(20)
	sb.border_color = Color(1.0, 0.35, 0.55, 0.6)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	mc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UIStyle.label("ЧТО НОВОГО" if fresh else "ОБНОВЛЕНИЯ", 34, UIStyle.ACCENT, true))
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	_scroll.add_child(list)
	for i in LIST.size():
		var u: Array = LIST[i]
		var head := UIStyle.label("Версия %s  •  %s%s" % [u[0], u[1], "  •  НОВОЕ" if i == 0 else ""], 17, UIStyle.ACCENT2 if i == 0 else Color(0.65, 0.65, 0.72))
		list.add_child(head)
		list.add_child(UIStyle.label(String(u[2]), 25, Color.WHITE, true))
		for line in u[3]:
			var l := UIStyle.label("•  " + String(line), 19, Color(0.88, 0.88, 0.92))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			list.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size.y = 16
		list.add_child(gap)
	var b := UIStyle.button("Понятно" if fresh else "Закрыть", close, 24)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	b.grab_focus.call_deferred()

func close() -> void:
	closed.emit()
	queue_free()

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif e.is_action_pressed("ui_down", true) or e.is_action_pressed("ui_up", true) or e.is_action_pressed("ui_page_down", true) or e.is_action_pressed("ui_page_up", true):
		var far := e.is_action_pressed("ui_page_down", true) or e.is_action_pressed("ui_page_up", true)
		var down := e.is_action_pressed("ui_down", true) or e.is_action_pressed("ui_page_down", true)
		_scroll.scroll_vertical += (400 if far else 70) * (1 if down else -1)
		get_viewport().set_input_as_handled()
