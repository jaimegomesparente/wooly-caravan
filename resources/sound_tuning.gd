@tool
class_name SoundTuning
extends Resource
## Volume and pitch of one sound effect or music, by its name (its file name without the extension
## and the variant number), listed in `SoundConfig.sounds`; Play hears it right away in the editor.

## The sound's name: `throw` for `audio/sfx/throw.wav`, `wolf_howl` for `wolf_howl.wav` and
## `wolf_howl_2.wav`.
@export var name: StringName = &""
## Volume added to the file's (dB): -6 halves it, +6 doubles it.
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Pitch of a sound effect (1 the file's, 2 an octave higher, 0.5 an octave lower), around which
## SoundConfig.pitch_spread still varies each play. Not used for a music.
@export_range(0.25, 2.0, 0.01) var pitch: float = 1.0
@export_tool_button("Play", "Play") var play_button: Callable = play


## Plays the sound (a variant picked at random) once in the editor, at this volume and pitch.
func play() -> void:
	var streams := SoundConfig.find_streams(SoundConfig.SFX_DIR + name)
	var music := streams.is_empty()
	if music:
		streams = SoundConfig.find_streams(SoundConfig.MUSIC_DIR + name)
	if streams.is_empty():
		push_warning("No file for the sound '%s'." % name)
		return
	var player := AudioStreamPlayer.new()
	player.stream = streams.pick_random()
	player.bus = &"Music" if music else &"Sfx"
	player.volume_db = volume_db
	player.pitch_scale = 1.0 if music else pitch
	player.finished.connect(player.queue_free)
	(Engine.get_main_loop() as SceneTree).root.add_child(player)
	player.play()
