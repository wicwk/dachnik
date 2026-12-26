extends Node
## Short effects and two filtered versions of the same continuous wind synthesis.
## All players inherit pause mode so the whole mix stops with the game.

const BANK := "res://assets/foley/"
const COUNTS := {"snow":4, "packed":4, "wood":4, "dig":3,
	"gate":1, "door":1, "switch":1, "item":1}
const LEVEL := {"snow":.34, "packed":.27, "wood":.25, "dig":.45,
	"gate":.37, "door":.37, "switch":.39, "item":.23}
var _samples := {}
var _last := {}
var _voices: Array[AudioStreamPlayer] = []
var _index := 0
var _air: AudioStreamPlayer
var _shelter: AudioStreamPlayer
var _exposure := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for key in COUNTS:
		var list: Array[AudioStream] = []
		for i in COUNTS[key]:
			list.append(load(BANK + key + str(i) + ".wav"))
		_samples[key] = list
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_air = _wind_player("wind_out", .075)
	_shelter = _wind_player("wind_in", 0.0)


func _wind_player(key: String, level: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	var audio: AudioStreamOggVorbis = load(BANK + key + ".ogg")
	audio.loop = true
	p.stream = audio
	p.volume_linear = level
	p.play()
	return p


func play(key: String) -> void:
	if not _samples.has(key):
		return
	var count: int = COUNTS[key]
	var slot := 0
	if count > 1:
		# Vary the samples without repeating on consecutive steps.
		slot = _rng.randi_range(0, count - 2 if _last.has(key) else count - 1)
		if slot >= _last.get(key, count):
			slot += 1
		_last[key] = slot
	var voice := _voices[_index]
	_index = (_index + 1) % _voices.size()
	voice.stream = _samples[key][slot]
	voice.volume_linear = LEVEL[key]
	voice.pitch_scale = _rng.randf_range(.956, 1.042)
	voice.play()


func wind(inside: bool, shut: bool, delta: float) -> void:
	var target := (0.0 if shut else .42) if inside else 1.0
	_exposure = lerpf(_exposure, target, 1.0 - exp(-5.3*delta))
	_air.volume_linear = .075 * _exposure
	_shelter.volume_linear = .021 * (1.0 - _exposure)
