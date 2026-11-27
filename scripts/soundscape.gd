extends Node

const RATE := 16000
var clips: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var cursor := 0
var wind := AudioStreamPlayer.new()
var rain := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 9881
	for id: String in ["step","gather","forge","hit","hurt","use","build"]:
		clips[id] = synth(id,0.34)
	for i in 6:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	for layer in [wind,rain]:
		add_child(layer)
		layer.stream = synth("wind" if layer == wind else "rain",2.0)
		layer.volume_db = -28 if layer == wind else -65
		layer.play()

func weather(wet: bool, active: bool) -> void:
	wind.volume_db = -22 if active else -31
	rain.volume_db = -21 if wet and active else -65

func cue(id: String) -> void:
	var voice := voices[cursor]
	cursor = (cursor+1)%voices.size()
	voice.stream = clips[id]
	voice.volume_db = -15 if id == "step" else -9
	voice.pitch_scale = rng.randf_range(0.92,1.07)
	voice.play()

func synth(id: String,duration: float) -> AudioStreamWAV:
	var count := int(duration*RATE)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var filtered := 0.0
	for i in count:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1,1)
		filtered = lerpf(filtered,noise,0.08)
		var env := minf(1,t*180)*exp(-15*t)
		var sample := 0.0
		match id:
			"step": sample = (sin(TAU*68*t)*0.4+filtered)*env
			"gather": sample = (sin(TAU*290*t)*0.4+filtered)*env
			"forge": sample = (sin(TAU*710*t)+sin(TAU*1073*t)*0.5)*env*0.4
			"hit","hurt": sample = (filtered+sin(TAU*(115*t-140*t*t))*0.6)*env
			"build": sample = (filtered+sin(TAU*152*t)*0.7)*env
			"use": sample = sin(TAU*(320*t+530*t*t))*env*0.5
			"wind": sample = filtered*(0.6+0.25*cos(TAU*t/duration))
			"rain": sample = (noise*0.22+filtered)*0.65
		bytes.encode_s16(i*2,int(clampf(sample,-1,1)*30000))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = bytes
	if id in ["wind","rain"]:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = count
	return wave
