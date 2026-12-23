extends Node
## Audio: pooled 2D/3D one-shots, ambience beds, voice-over, NPC barks and the in-car radio.

const AUDIO_DIR := "res://assets/audio/"
const MUSIC_DIR := "res://assets/music/"
const VOICE_DIR := "res://assets/voice/"
const STATIONS := [
	{"id": "neon", "name": "Неон FM 101.5", "genre": "Синтвейв", "tracks": 3, "dj": ["dj_neon_1", "dj_neon_2"]},
	{"id": "beat", "name": "Бит Сити 98.7", "genre": "Хип-хоп", "tracks": 3, "dj": ["dj_beat_1", "dj_beat_2"]},
	{"id": "latino", "name": "Соль Латино 105.2", "genre": "Латино", "tracks": 2, "dj": ["dj_latino_1"]},
	{"id": "chill", "name": "Чилл Вэйв 89.1", "genre": "Lo-fi", "tracks": 3, "dj": ["dj_chill_1"]},
	{"id": "rock", "name": "Рок Хайвэй 94.3", "genre": "Рок", "tracks": 2, "dj": ["dj_rock_1"]},
	{"id": "custom", "name": "Своё радио", "genre": "Ваша музыка (папка assets/music)", "tracks": 0, "dj": []},
]

var sounds := {}
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _p3_idx := 0
var _p2_idx := 0
var ambient := {}           # name -> AudioStreamPlayer
var ambient_target := {}    # name -> linear volume target
var music_player: AudioStreamPlayer
var radio_player: AudioStreamPlayer
var voice_player: AudioStreamPlayer
var radio_station := -1
var radio_on := false
var _station_streams := []  # per station: Array of [stream, length]
var _custom_loaded := false
var barks := {}
var dialogue := {}
var _radio_clock := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().has("--server"):
		set_process(false)
		return               # (the online server makes no sound)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool2d.append(p)
	for i in 28:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.unit_size = 8.0
		p3.max_distance = 160.0
		p3.attenuation_filter_cutoff_hz = 9000.0
		p3.panning_strength = 0.9
		add_child(p3)
		_pool3d.append(p3)
	music_player = AudioStreamPlayer.new(); music_player.bus = "Music"; add_child(music_player)
	radio_player = AudioStreamPlayer.new(); radio_player.bus = "Radio"; add_child(radio_player)
	radio_player.finished.connect(_on_radio_finished)
	voice_player = AudioStreamPlayer.new(); voice_player.bus = "Voice"; add_child(voice_player)
	_load_sounds()
	_load_texts()

func _list(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if ClassDB.class_has_method("ResourceLoader", "list_directory"):
		for f in ResourceLoader.list_directory(dir):
			out.append(f)
	else:
		var d := DirAccess.open(dir)
		if d:
			for f in d.get_files():
				out.append(f.trim_suffix(".import").trim_suffix(".remap"))
	return out

func _load_sounds() -> void:
	for f in _list(AUDIO_DIR):
		if f.ends_with(".ogg") and not sounds.has(f.get_basename()):
			var s: AudioStream = load(AUDIO_DIR + f)
			if s:
				var nm := f.get_basename()
				if nm.begins_with("engine_") or nm.begins_with("amb_") or nm in ["skid", "siren_wail", "siren_yelp", "horn_loop", "bicycle", "phone_ring", "train_loop", "turbo_whine"]:
					if s is AudioStreamOggVorbis:
						(s as AudioStreamOggVorbis).loop = true
				sounds[nm] = s
	for st in STATIONS:
		var arr := []
		for i in int(st["tracks"]):
			var p := MUSIC_DIR + "radio_%s_%d.ogg" % [st["id"], i]
			if ResourceLoader.exists(p):
				var s: AudioStream = load(p)
				arr.append([s, s.get_length()])
		_station_streams.append(arr)

func _load_texts() -> void:
	var f := FileAccess.open("res://data/barks.json", FileAccess.READ)
	if f:
		barks = JSON.parse_string(f.get_as_text())
	f = FileAccess.open("res://data/dialogue.json", FileAccess.READ)
	if f:
		dialogue = JSON.parse_string(f.get_as_text())

func has_sound(name: String) -> bool:
	return sounds.has(name)

func play(name: String, vol_db := 0.0, pitch := 1.0, bus := "SFX") -> AudioStreamPlayer:
	if not sounds.has(name):
		return null
	var p := _pool2d[_p2_idx]
	_p2_idx = (_p2_idx + 1) % _pool2d.size()
	p.stream = sounds[name]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.bus = bus
	p.play()
	return p

func play_at(name: String, pos: Vector3, vol_db := 0.0, pitch := 1.0, max_dist := 160.0) -> AudioStreamPlayer3D:
	if not sounds.has(name):
		return null
	# don't bother with sounds far from the listener
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(pos) > max_dist * max_dist:
		return null
	var p := _pool3d[_p3_idx]
	_p3_idx = (_p3_idx + 1) % _pool3d.size()
	p.stream = sounds[name]
	p.global_position = pos
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.play()
	return p

## Creates a looping 3D emitter owned by the caller (engines, sirens).
func make_emitter(parent: Node3D, name: String, vol_db := 0.0, max_dist := 120.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.max_distance = max_dist
	p.unit_size = 10.0
	p.volume_db = vol_db
	p.attenuation_filter_cutoff_hz = 8000.0
	if sounds.has(name):
		p.stream = sounds[name]
	parent.add_child(p)
	return p

# ---------------------------------------------------------------- ambience
func set_ambient(name: String, vol: float) -> void:
	if not sounds.has(name):
		return
	if not ambient.has(name):
		var p := AudioStreamPlayer.new()
		p.bus = "Ambient"
		p.stream = sounds[name]
		p.volume_db = -60.0
		add_child(p)
		ambient[name] = p
	ambient_target[name] = vol

func stop_all_ambient() -> void:
	for k in ambient_target.keys():
		ambient_target[k] = 0.0

func _process(delta: float) -> void:
	for k in ambient_target.keys():
		var p: AudioStreamPlayer = ambient[k]
		var target: float = ambient_target[k]
		var cur := db_to_linear(p.volume_db) if p.playing else 0.0
		cur = move_toward(cur, target, delta * 0.5)
		if cur <= 0.001:
			if p.playing:
				p.stop()
		else:
			if not p.playing:
				p.play(randf() * maxf(p.stream.get_length() - 1.0, 0.0))
			p.volume_db = linear_to_db(cur)
	_radio_clock += delta
	voice_player.stream_paused = get_tree().paused   # nobody goes on talking behind the pause menu

# ---------------------------------------------------------------- music
func play_music(name: String, vol_db := -4.0) -> void:
	var p := MUSIC_DIR + name + ".ogg"
	if not ResourceLoader.exists(p):
		return
	var s: AudioStream = load(p)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	music_player.stream = s
	music_player.volume_db = vol_db
	music_player.play()

func stop_music() -> void:
	music_player.stop()

# ---------------------------------------------------------------- radio
func _load_custom_music() -> void:
	if _custom_loaded:
		return
	_custom_loaded = true
	var arr := []
	var d := DirAccess.open(Settings.music_dir)
	if d:
		for f in d.get_files():
			var path := Settings.music_dir + "/" + f
			var s: AudioStream = null
			if f.to_lower().ends_with(".ogg"):
				s = AudioStreamOggVorbis.load_from_file(path)
			elif f.to_lower().ends_with(".mp3"):
				s = AudioStreamMP3.load_from_file(path)
			elif f.to_lower().ends_with(".wav"):
				s = AudioStreamWAV.load_from_file(path)
			if s:
				arr.append([s, s.get_length()])
	_station_streams[STATIONS.size() - 1] = arr

func station_name(i: int) -> String:
	if i < 0:
		return "Радио выключено"
	return String(STATIONS[i]["name"])

func radio_set(i: int) -> void:
	if i == STATIONS.size() - 1:
		_load_custom_music()
	radio_station = i
	if i < 0 or (_station_streams[i] as Array).is_empty():
		radio_player.stop()
		if i >= 0 and (_station_streams[i] as Array).is_empty():
			Game.notify.emit("Своё радио: положите MP3/OGG в папку assets/music рядом с игрой", 4.0)
		return
	if radio_on:
		_radio_play_live()

## "Live" radio: each station keeps playing while you're not listening, like a real broadcast.
func _radio_play_live() -> void:
	var arr: Array = _station_streams[radio_station]
	if arr.is_empty():
		return
	var total := 0.0
	for e in arr:
		total += float(e[1])
	var tpos := fmod(_radio_clock + radio_station * 137.0, total)
	for e in arr:
		if tpos < float(e[1]):
			radio_player.stream = e[0]
			radio_player.play(tpos)
			return
		tpos -= float(e[1])

func _on_radio_finished() -> void:
	if not radio_on or radio_station < 0:
		return
	var st: Dictionary = STATIONS[radio_station]
	var djs: Array = st["dj"]
	if not djs.is_empty() and randf() < 0.5:
		play_voice(String(djs[randi() % djs.size()]), "radio")
	var arr: Array = _station_streams[radio_station]
	if arr.is_empty():
		return
	var e: Array = arr[randi() % arr.size()]
	radio_player.stream = e[0]
	radio_player.play()

func radio_enable(on: bool) -> void:
	radio_on = on
	if on:
		if radio_station < 0:
			radio_station = randi() % (STATIONS.size() - 1)
		radio_set(radio_station)
	else:
		radio_player.stop()

func radio_cycle(dir: int) -> String:
	var n := STATIONS.size()
	var i := radio_station + dir
	if i >= n:
		i = -1
	elif i < -1:
		i = n - 1
	radio_set(i)
	play("ui_click", -10.0)
	return station_name(i)

# ---------------------------------------------------------------- voice
func line_text(id: String) -> Array:
	## returns [speaker_name, text, color]
	var lines: Dictionary = dialogue.get("lines", {})
	if not lines.has(id):
		return ["", id, Color.WHITE]
	var l: Array = lines[id]
	var sp: Dictionary = (dialogue.get("speakers", {}) as Dictionary).get(l[0], {})
	return [String(sp.get("name", l[0])), String(l[1]), Color(String(sp.get("color", "#ffffff")))]

func play_voice(id: String, _speaker := "") -> float:
	var lines: Dictionary = dialogue.get("lines", {})
	var path := VOICE_DIR + id + ".ogg"
	if lines.has(id) and String((lines[id] as Array)[0]) == "alex":
		var body := String(Game.appearance.get("body", "m"))
		path = VOICE_DIR + id + ("_f.ogg" if body == "f" else "_m.ogg")
	if not ResourceLoader.exists(path):
		return 0.0
	var s: AudioStream = load(path)
	voice_player.stream = s
	voice_player.play()
	return s.get_length()

func stop_voice() -> void:
	voice_player.stop()

func bark(cat: String, female: bool, pos: Vector3) -> String:
	if not barks.has(cat):
		return ""
	var arr: Array = barks[cat]
	var i := randi() % arr.size()
	var name := "bark_%s_%d_%s" % [cat, i, "f" if female else "m"]
	var path := VOICE_DIR + name + ".ogg"
	if ResourceLoader.exists(path):
		if not sounds.has(name):
			sounds[name] = load(path)
		play_at(name, pos, 2.0, randf_range(0.95, 1.05), 45.0)
	return String(arr[i])
