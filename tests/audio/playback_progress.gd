extends RefCounted

# Capture before the action, then check after its normal observation interval.
# Mixing runs on a separate clock. A late buffer is fine, a new playback is not.
var _player: AudioStreamPlayer
var _playback_id: int
var _position: float

func _init(player: AudioStreamPlayer) -> void:
	_player = player
	if player.has_stream_playback():
		_playback_id = player.get_stream_playback().get_instance_id()
		_position = player.get_playback_position()

func advanced() -> bool:
	var deadline := Time.get_ticks_msec() + 400
	while is_instance_valid(_player) and _player.playing and not _player.stream_paused:
		if not _player.has_stream_playback() or _player.get_stream_playback().get_instance_id() != _playback_id:
			return false
		if _player.get_playback_position() > _position:
			return true
		if Time.get_ticks_msec() >= deadline:
			break
		await _player.get_tree().process_frame
	return false
