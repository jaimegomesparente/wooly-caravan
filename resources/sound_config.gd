class_name SoundConfig
extends Resource
## Settings of the sound effects and the music played by the `Sound` autoload.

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
## Volume (dB) of each sound effect or music, by name (0 when missing): balances the sounds
## without editing the files.
@export var volumes: Dictionary[StringName, float] = {}
