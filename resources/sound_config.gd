@tool
class_name SoundConfig
extends Resource
## Settings of the sound effects and the music played by the `Sound` autoload.

const SFX_DIR := "res://audio/sfx/"
const MUSIC_DIR := "res://audio/music/"
const EXTENSIONS: PackedStringArray = ["wav", "ogg", "mp3"]

## Each sound effect plays at a pitch drawn within +/- pitch_spread (0.1: 10%), so repeats differ.
@export_range(0.0, 0.5) var pitch_spread: float = 0.1
## The same sound effect never starts again sooner than this (s): a whole flock startled at once
## makes one sound.
@export var repeat_interval: float = 0.05
## Sounds played at a place in the world, heard from the shepherd: how much they pan to the side
## they come from (0 none, 1 full), how far (px) from him they fade out to silence, and the curve of
## that fade (the volume is (1 - distance / max_distance) ^ attenuation: 1 straight, higher fades
## faster near him, lower keeps them loud farther).
@export_range(0.0, 1.0) var panning_strength: float = 0.5
@export var max_distance: float = 320.0
@export_exp_easing("attenuation") var attenuation: float = 1.0
## Time (s) of the crossfade from one music to the next.
@export var music_fade: float = 1.0
## Volume and pitch of each sound effect or music (unchanged when missing): balances the sounds
## without editing the files. Each has a Play button.
@export var sounds: Array[SoundTuning] = []
@export_tool_button("Add the sounds found in audio/", "Add") var add_button: Callable = add_found


## The tuning of the sound `sound_name`, or null.
func tuning(sound_name: StringName) -> SoundTuning:
	for entry in sounds:
		if entry and entry.name == sound_name:
			return entry
	return null


## Adds an entry for each sound of audio/sfx and audio/music not listed yet (variants `_2`... are
## one sound).
func add_found() -> void:
	var names: Array[StringName] = []
	for dir in [SFX_DIR, MUSIC_DIR]:
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() not in EXTENSIONS:
				continue
			var sound_name := file.get_basename()
			var number := sound_name.get_slice("_", sound_name.get_slice_count("_") - 1)
			if number.is_valid_int() and sound_name.get_slice_count("_") > 1:
				sound_name = sound_name.trim_suffix("_" + number)
			if StringName(sound_name) not in names and tuning(sound_name) == null:
				names.append(StringName(sound_name))
	names.sort()
	var added := sounds.duplicate()
	for sound_name in names:
		var entry := SoundTuning.new()
		entry.name = sound_name
		added.append(entry)
	sounds = added
	notify_property_list_changed()
	emit_changed()


## The streams of `path` (without extension) and of its variants `path_1` (or the plain file),
## `path_2`...
static func find_streams(path: String) -> Array[AudioStream]:
	var found: Array[AudioStream] = []
	var single := _load(path)
	if single:
		found.append(single)
	# `path_1` may be missing (the plain file standing for it): the variants go on from `path_2`.
	var number := 1
	var variant := _load("%s_%d" % [path, number])
	while variant or number == 1:
		if variant:
			found.append(variant)
		number += 1
		variant = _load("%s_%d" % [path, number])
	return found


static func _load(path: String) -> AudioStream:
	for extension in EXTENSIONS:
		var file := path + "." + extension
		if ResourceLoader.exists(file):
			return load(file) as AudioStream
	return null
