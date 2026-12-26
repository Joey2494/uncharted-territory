extends RefCounted
## InputMap is the authority for both input and displayed key caps. A room letter
## (e.g. "前往 E 巨蝎大厅") is not an action key.
const ACTIONS := {
	"W":"move_forward","A":"move_left","S":"move_backward","D":"move_right",
	"E":"interact","R":"use_health_potion","J":"attack","K":"reload_weapon",
	"L":"character_skill","I":"switch_weapon","M":"open_map","N":"open_journal",
	"P":"open_shop","F":"use_attack_rune","G":"use_guard_rune","SPACE":"dodge"
}
static var _pattern: RegEx

static func key(action: StringName) -> String:
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				return OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode).to_upper()
	return "—"

static func matches(event: InputEvent, action: StringName) -> bool:
	if event.is_action(action): return true
	if not event is InputEventKey: return false
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	return OS.get_keycode_string(code).to_upper() == key(action)

static func pressed(event: InputEvent, action: StringName) -> bool:
	if event.is_action_pressed(action): return true
	return event is InputEventKey and event.pressed and not event.echo and matches(event,action)

static func text(source: String) -> String:
	if _pattern == null:
		_pattern = RegEx.create_from_string("(?:(?:按下|按住|松开|按|键|点击|轻触|长按|短按|改用|使用|通过|再按|用|点) *|^|[【（(「［\\[/·])([EIRJKLMPNFG])(?=[^a-zA-Z0-9]|$)")
	var result := source
	var matches := _pattern.search_all(source)
	matches.reverse()
	for hit in matches:
		result = result.left(hit.get_start(1)) + key(ACTIONS[hit.get_string(1)]) + result.substr(hit.get_end(1))
	if "W、A、S、D" in result: result = result.replace("W、A、S、D",caps("W A S D").replace(" ","、"))
	if "WASD" in result: result = result.replace("WASD",caps("W A S D").replace(" ",""))
	if "按空格" in result or "Space" in result:
		result = result.replace("按空格","按 "+key("dodge")).replace("Space",key("dodge"))
	return result

static func caps(tokens: String) -> String:
	var result := PackedStringArray()
	for token in tokens.split(" "):
		result.append(key(ACTIONS[token]) if ACTIONS.has(token) else token)
	return " ".join(result)
