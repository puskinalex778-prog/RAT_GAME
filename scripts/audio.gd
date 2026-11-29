extends Node
## Музыка, звуковые эффекты и голосовая озвучка обучения/комментариев (шины Music, SFX и Voice).
## Озвучка автоматически подхватывает файлы из res://assets/audio/voice/<id>.ogg / .mp3 / .wav (например из Fish Audio)!

const SOUNDS := ["squeak", "coin", "click", "pop", "chime", "water", "crunch", "call", "shutter", "sparkle", "swish"]
const VOICE_EXTS := ["ogg", "mp3", "wav"]

var streams := {}
var voice_cache := {}
var players: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var voice_player: AudioStreamPlayer
var _idx := 0
var _music_target_db := -4.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for s in SOUNDS:
		var st = load("res://assets/audio/%s.wav" % s)
		if st:
			streams[s] = st
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	voice_player = AudioStreamPlayer.new()
	voice_player.bus = "Voice"
	voice_player.finished.connect(_on_voice_finished)
	add_child(voice_player)

	music = AudioStreamPlayer.new()
	music.bus = "Music"
	var ms = load("res://assets/audio/music_loop.wav")
	if ms is AudioStreamWAV:
		ms.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ms.loop_begin = 0
		ms.loop_end = int(ms.get_length() * ms.mix_rate)
	music.stream = ms
	add_child(music)
	Game.apply_settings()
	music.volume_db = _music_target_db
	music.play()

func _process(delta: float) -> void:
	if music and is_instance_valid(music):
		var want_db := -11.5 if is_voice_playing() else _music_target_db
		music.volume_db = lerpf(music.volume_db, want_db, minf(1.0, delta * 5.0))

func play(name: String, pitch := 1.0) -> void:
	if not streams.has(name):
		return
	var p := players[_idx]
	_idx = (_idx + 1) % players.size()
	p.stream = streams[name]
	p.pitch_scale = pitch
	p.play()

func _load_voice_stream(id: String) -> AudioStream:
	if voice_cache.has(id):
		return voice_cache[id]
	for ext in VOICE_EXTS:
		var path := "res://assets/audio/voice/%s.%s" % [id, ext]
		if ResourceLoader.exists(path):
			var st := load(path) as AudioStream
			if st:
				voice_cache[id] = st
				return st
	voice_cache[id] = null
	return null

## Проиграть голосовой комментарий по ID (если файл присутствует в assets/audio/voice/)
func play_voice(id: String, interrupt := true) -> bool:
	if id == "" or voice_player == null:
		return false
	if not interrupt and voice_player.playing:
		return false
	var st := _load_voice_stream(id)
	if st == null:
		return false
	voice_player.stop()
	voice_player.stream = st
	voice_player.play()
	return true

## Проиграть обучающий комментарий 1 раз за сохранение
func play_voice_once(id: String) -> bool:
	if Game.flag("voice_" + id):
		return false
	Game.state.flags["voice_" + id] = true
	return play_voice(id, true)

func stop_voice() -> void:
	if voice_player and voice_player.playing:
		voice_player.stop()

func is_voice_playing() -> bool:
	return voice_player != null and voice_player.playing

func _on_voice_finished() -> void:
	pass
