extends Node
## Device preferences, independent of save slots and New Game.
var _file := "user://audio.cfg"
const CHANNELS := ["Master", "Music", "Ambience", "Voices", "Effects"]
var levels := {}
var audible := {}


func _ready() -> void:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			_file = "user://test_audio.cfg"
	for channel: String in CHANNELS:
		if AudioServer.get_bus_index(channel) < 0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, channel)
			AudioServer.set_bus_send(index, "Master")
	load_levels()


func load_levels() -> void:
	var config := ConfigFile.new()
	config.load(_file)
	for channel: String in CHANNELS:
		audible[channel] = clampi(int(config.get_value("restore", channel, 100)), 1, 100)
		set_level(channel, int(config.get_value("volume", channel, 100)), false)


func set_level(channel: String, value: int, persist := true) -> void:
	var percent := clampi(value, 0, 100)
	var index := AudioServer.get_bus_index(channel)
	levels[channel] = percent
	if percent > 0:
		audible[channel] = percent
	AudioServer.set_bus_mute(index, percent == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxi(1, percent) / 100.0))
	if persist:
		var config := ConfigFile.new()
		for key: String in CHANNELS:
			config.set_value("volume", key, levels[key])
			config.set_value("restore", key, audible[key])
		if config.save(_file) != OK:
			push_warning("Could not save audio settings")


func toggle(channel: String) -> void:
	set_level(channel, audible[channel] if levels[channel] == 0 else 0)
