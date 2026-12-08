extends "res://tests/scenes/revive_gameplay_tests.gd"
## Shared host: story and codex must own only one modal, while revival retains evidence.
func _initialize() -> void:
	PROFILE.override_path = "user://story-codex-revival.cfg"
	PROGRESS.override_path = "user://story-codex-revival-progress.cfg"
	PROFILE.ensure_loaded()
	PROFILE.inventory = {CATALOG.REVIVE_CARD:1}
	PROFILE.coins = 400
	PROFILE.save()
	run.call_deferred()
func run() -> void:
	await start()
	host._on_run_started()
	host.get_node("RunBindings").tutorial.skip()
	await physics()
	var story: Node = host._story
	var codex: Node = host.get_node("EnemyCodexController")
	check(story.inspect("castle_board"), "Story evidence opens through its real inspection port")
	check(paused and host._is_dungeon_modal_open(), "Story reader owns the shared pause")
	check(not codex.open_library(), "Codex cannot cover the story reader")
	story.reader.close()
	check(not paused and host._run_state == host.RunState.PLAYING, "Closing story resumes play")
	check(codex.open_library(), "Real codex opens after reading")
	check(not story.inspect("castle_board"), "Story cannot cover the codex")
	codex.close()
	check(not paused and not host._is_dungeon_modal_open(), "Closing codex releases its modal")
	var evidence: Dictionary = story.evidence.duplicate(true)
	await kill()
	check(host._run_state == host.RunState.REVIVE, "Death reaches the shared revival choice")
	check(not codex.open_library() and not story.inspect("castle_board"), "Death choice rejects both readers")
	host._revive.request_use()
	await physics()
	check(host._run_state == host.RunState.PLAYING and story.evidence == evidence, "Revival preserves the same story evidence")
	check(PROFILE.coins == 400 and PROFILE.inventory.get(CATALOG.REVIVE_CARD,0) == 0, "Only the used saved card is consumed")
	current_scene.queue_free()
	await frames()
	print("STORY_CODEX_REVIVAL: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
