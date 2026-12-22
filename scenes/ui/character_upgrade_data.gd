extends RefCounted
## Empty display schema until the authoritative upgrade service is ready.
const CATALOG := preload("res://scenes/player/character_catalog.gd")
static func empty_snapshot(id: String) -> Dictionary:
	return {"level_text":"等级 —","experience_text":"经验 — / —","experience_value":0,"experience_max":1,
		"growth_text":"升级信息尚未就绪","status_text":"升级信息尚未就绪","resource_text":"升级资源 —","context":{},
		"attributes":[
			{"id":"attack","title":"攻击力","value_text":"属性等级 —","description":"强化角色攻击属性","cost_text":"消耗 —","enabled":false},
			{"id":"health","title":"生命值","value_text":"属性等级 —","description":"强化角色生命属性","cost_text":"消耗 —","enabled":false},
			{"id":"shield","title":"护盾值","value_text":"属性等级 —","description":"强化角色护盾属性","cost_text":"消耗 —","enabled":false},
			{"id":"speed","title":"移动速度","value_text":"属性等级 —","description":"强化角色移动属性","cost_text":"消耗 —","enabled":false}],
		"skills":[{"id":"active","title":CATALOG.ability_definition(id).name,"value_text":"技能等级 —","description":"提升角色专属技能","cost_text":"消耗 —","enabled":false},
			{"id":"mastery","title":"角色精通","value_text":"精通等级 —","description":"提升角色战斗精通","cost_text":"消耗 —","enabled":false}]}
