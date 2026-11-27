extends Node

signal phase_changed(phase: String)
var phase := "start"
var seconds := 0.0
var hour := 15.0
var rain := false
var weather_left := 68.0
var kills := 0
var gathered := 0

func reset() -> void:
	phase = "start"
	seconds = 0.0
	hour = 15.0
	rain = false
	weather_left = randf_range(55,85)
	kills = 0
	gathered = 0

func set_phase(value: String) -> void:
	phase = value
	phase_changed.emit(value)

func advance(delta: float) -> void:
	seconds += delta
	hour = fmod(15.0 + seconds / 14.0, 24.0)
	weather_left -= delta
	if weather_left <= 0:
		rain = not rain
		weather_left = randf_range(24,52) if rain else randf_range(60,120)

func summary() -> Dictionary:
	return {"seconds":seconds,"days":1+floori(seconds/336),"kills":kills,"gathered":gathered,"hour":hour,"rain":rain}
