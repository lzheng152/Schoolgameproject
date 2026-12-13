extends Node

## Retro WAV SFX manager that safely no-ops in headless mode.

const SFX_PATHS: Dictionary = {
	"step": "res://assets/audio/step.wav",
	"wait": "res://assets/audio/wait.wav",
	"bump": "res://assets/audio/bump.wav",
	"ui_click": "res://assets/audio/ui_click.wav",
	"day_transition": "res://assets/audio/day_transition.wav",
	"chop": "res://assets/audio/chop.wav",
	"mine": "res://assets/audio/mine.wav",
	"fish": "res://assets/audio/fish.wav",
	"gather": "res://assets/audio/gather.wav",
	"equip": "res://assets/audio/equip.wav",
	"craft": "res://assets/audio/craft.wav",
	"cook": "res://assets/audio/cook.wav",
	"eat": "res://assets/audio/eat.wav",
	"hit": "res://assets/audio/hit.wav",
	"crit": "res://assets/audio/crit.wav",
	"dodge": "res://assets/audio/dodge.wav",
	"enemy_die": "res://assets/audio/enemy_die.wav",
	"stairs": "res://assets/audio/stairs.wav",
	"chest": "res://assets/audio/chest.wav",
	"withstand": "res://assets/audio/withstand.wav",
	"build": "res://assets/audio/build.wav",
	"door": "res://assets/audio/door.wav",
	"save": "res://assets/audio/save.wav",
	"coin": "res://assets/audio/coin.wav",
	"dismantle": "res://assets/audio/dismantle.wav",
	"spell_cast": "res://assets/audio/spell_cast.wav",
	"spell_heal": "res://assets/audio/spell_heal.wav",
	"spell_blink": "res://assets/audio/spell_blink.wav",
	"bow_shot": "res://assets/audio/bow_shot.wav",
	"throw_knife": "res://assets/audio/throw_knife.wav",
	"party_bond": "res://assets/audio/party_bond.wav",
}

var _streams: Dictionary = {}
var _player: AudioStreamPlayer = null
var _is_headless: bool = false


func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"
	if _is_headless:
		return
	_player = AudioStreamPlayer.new()
	_player.name = "SfxPlayer"
	add_child(_player)
	for key: String in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)


func is_headless_mode() -> bool:
	return _is_headless


func play_sfx(sfx_name: String) -> bool:
	if _is_headless:
		return false
	if _player == null or not _streams.has(sfx_name):
		return false
	_player.stream = _streams[sfx_name]
	_player.play()
	return true
