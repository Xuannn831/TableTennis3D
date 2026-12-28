extends Node

const Ball := preload("res://scripts/ball.gd")
const RATE: int = 24000
var _players: Array[AudioStreamPlayer] = []

func _ready() -> void:
	# Short damped resonances with a noisy attack, baked only once.
	for frequency: float in [850.0, 1360.0, 330.0]:
		var player := AudioStreamPlayer.new()
		player.stream = _click(frequency)
		add_child(player)
		_players.append(player)

func _click(hz: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(3600)
	var random := RandomNumberGenerator.new()
	random.seed = 42
	for i in range(1800):
		var t: float = float(i) / RATE
		var phase: float = hz * TAU * t
		var sample: float = (sin(phase) + 0.46 * sin(phase * 2.37)) * exp(-112.0 * t)
		sample += random.randf_range(-0.8, 0.8) * exp(-410.0 * t)
		data.encode_s16(i * 2, int(13700.0 * sample))
	stream.data = data
	return stream

func play(kind: Ball.Hit, speed: float) -> void:
	if speed < 0.55 or DisplayServer.get_name() == "headless":
		return
	var index: int = 2
	if kind == Ball.Hit.TABLE:
		index = 0
	elif kind == Ball.Hit.PADDLE or kind == Ball.Hit.RETURN:
		index = 1
	var player: AudioStreamPlayer = _players[index]
	player.volume_db = clampf(-17.0 + speed * 1.8, -17, -3)
	player.pitch_scale = clampf(0.92 + 0.023 * speed, 0.92, 1.23)
	player.play()
