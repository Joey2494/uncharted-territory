extends "res://scripts/integration/adventure_site.gd"
## 灯机先展示点灯选择，再按一次 E 才真正接回火种。
var chapter

func try_interact(player: CharacterBody3D) -> bool:
	if not can_interact(player) or chapter == null: return false
	if chapter.lamp_lit: return false
	if not chapter.lamp_choice_seen:
		return story.inspect(record_id)
	chapter.light_lamp()
	return true
