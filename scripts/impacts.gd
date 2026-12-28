extends Node

const Ball := preload("res://scripts/ball.gd")
const RATE: int = 24000
enum Sound { TABLE, BLADE, BRUSH, NET, WON, LOST }
var players: Array[AudioStreamPlayer] = []
var muted: bool = false

func _ready() -> void:
	for i in range(6):
		var player := AudioStreamPlayer.new()
		player.stream = _bake(i)
		player.max_polyphony = 3
		add_child(player)
		players.append(player)

func _bake(kind: int) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	var count: int = 8400 if kind >= Sound.WON else 3000
	data.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 891
	var prev: float = 0
	var low: float = 0
	for i in range(count):
		var t: float = float(i)/RATE
		var time: float = TAU*t
		var noise: float = rng.randf_range(-1,1)
		low = lerpf(low,noise,0.22)
		var value: float = 0.0
		match kind:
			Sound.TABLE:
				value = (sin(774*time)+0.42*sin(1580*time))*exp(-91*t)+noise*0.46*exp(-540*t)
			Sound.BLADE:
				value = sin(time*(475-1300*t))*exp(-85*t)+0.64*sin(2220*time)*exp(-320*t)+low*exp(-122*t)
			Sound.BRUSH:
				value = (noise-prev)*exp(-42*t)
			Sound.NET:
				value = low*(1+0.44*sin(53*time))*exp(-37*t)
			Sound.WON, Sound.LOST:
				var hz: float = 880 if kind == Sound.WON else 390
				value = (sin(hz*time)+0.36*sin(hz*1.505*time))*exp(-16*t)
		prev = noise
		value *= minf(1,i/9.0)*minf(1,(count-i)/100.0)
		data.encode_s16(i*2,clampi(roundi(value*14800),-32767,32767))
	clip.data = data
	return clip

func toggle() -> void:
	muted = not muted
	if muted:
		for voice in players:
			voice.stop()

func _sound(index: int, gain: float, pitch: float = 1.0) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	var voice: AudioStreamPlayer = players[index]
	voice.volume_db = gain
	voice.pitch_scale = pitch
	voice.play()

func play(kind: Ball.Hit, speed: float, spin: float) -> void:
	var gain: float = clampf(-18 + speed*2,-19,-3)
	var pitch: float = clampf(0.86+0.047*speed,0.86,1.3)
	if kind == Ball.Hit.TABLE:
		_sound(Sound.TABLE,gain,pitch)
	elif kind == Ball.Hit.PADDLE or kind == Ball.Hit.RETURN:
		_sound(Sound.BLADE,gain,pitch)
		if spin >= 110:
			_sound(Sound.BRUSH,-19,clampf(spin/230,0.85,1.25))
	else:
		_sound(Sound.NET,-10)

func point(won: bool) -> void:
	_sound(Sound.WON if won else Sound.LOST,-12)
