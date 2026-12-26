extends RefCounted
## Species IDs are stable across rooms, saves and visual-only previews.
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const THIRD = preload("res://addons/ziyuan_level03/catalog.gd")
const FOURTH = preload("res://addons/ziyuan_level04/room_catalog.gd")
const WITCH = preload("res://addons/ziyuan_level04/catalog.gd")
const NIGHT = preload("res://addons/ziyuan_level07/catalog.gd")
const FOUNDRY = preload("res://addons/ziyuan_level06/catalog.gd")
const PALACE = preload("res://addons/ziyuan_level05/catalog.gd")
const PALACE_ROSTERS = preload("res://scenes/dungeon/level05/palace_combat.gd")
const EARLY = preload("res://data/enemy_balance.gd")
const IDS: Array[String] = ["ruin_guard", "gatekeeper", "silk_spider", "brood_spider", "broodling", "scorpion", "bone_axe", "bone_spike", "tomb_sword", "chain_jailer", "sand_king", "dawn_shade", "sun_puppet", "iron_thistle", "raven_roost", "witch", "spore_guard", "palace_maid", "headless_guard", "crown_shadow", "lightless_king", "night_smith", "slag_beast", "charred_knight", "night_furnace", "faceless_shade", "light_devourer", "shadow_elder", "hui"]
const ENTRIES := {
	"ruin_guard": {"name":"骸骨巡守", "level":1, "role":"近战守卫", "lore":"旧巡逻路线早已被尘土掩埋，持剑的骸骨却仍在回廊中往返。它记得职责，已经忘记了王国。", "skills":"追击斩击：靠近后起剑，向面前挥出一击。", "tips":"观察起剑动作，向侧面闪避；等挥剑结束再反击。", "model":"res://assets/characters/kaykit/skeletons/Skeleton_Warrior.glb", "scale":0.618},
	"gatekeeper": {"name":"遗迹守门者", "level":1, "role":"首领 · 重装近战", "lore":"青铜甲胄下的守门者从未得到撤退的命令。它用最后的力量，守着一扇早已无人问津的门。", "skills":"近身重斩；蓄力冲锋：锁定前方后快速突进。", "tips":"与冲锋方向错开，利用收招近身；贴身时留意重斩。", "model":"res://assets/characters/kaykit/BronzeGatekeeper.tscn", "scale":1.168},
	"silk_spider": {"name":"丝蛛", "level":2, "role":"远程牵制", "lore":"洞穴的蛛网牵着每一道气流。丝蛛伏在断裂的石刻旁，等待闯入者走进它精心编织的距离。", "skills":"蛛丝射击：蓄力后喷出蛛丝，命中使目标短暂减速。", "tips":"借石柱阻挡蛛丝，侧移避开射线，再切入收招。", "model":"res://scenes/enemies/CryptSpiderModel.tscn"},
	"brood_spider": {"name":"母蛛", "level":2, "role":"召唤压制", "lore":"母蛛把遗迹变成了孵化巢。只要它仍能呼唤，石缝里的幼蛛就会不断涌出。", "skills":"孵化召唤：蓄力后放出一批幼蛛。", "tips":"每只母蛛最多同时维持四只幼蛛。召唤结束后，它会停顿约一秒，趁机反击。", "model":"res://scenes/enemies/VenomSpiderModel.tscn"},
	"broodling": {"name":"幼蛛", "level":2, "role":"召唤物 · 接触即消耗", "lore":"刚破壳的幼蛛循着母蛛的振动奔来。它还没有坚硬的甲壳，却已经懂得如何追逐温热的足迹。", "skills":"追踪扑咬：接触目标后攻击一次并消失；撞到障碍也会消失。", "tips":"保持移动，借障碍物截断追踪；别在蛛群中停留。"},
	"scorpion": {"name":"灾厄巨蝎", "level":2, "role":"首领 · 尾击与毒刺", "lore":"矿道深处的巨蝎以碎石为巢，尾钩上凝着遗迹残留的毒光。它转身时，整座石厅都能听见甲壳摩擦。", "skills":"尾部重击、毒刺齐射、双连刺和双钳夹击。", "tips":"躲开双钳下方的红圈，趁它落空时反击。打中钳子会把三成伤害传给本体。", "model":"res://scenes/bosses/DreadScorpionModel.tscn"},
	"bone_axe": {"name":"骨斧斥候", "level":3, "role":"近战压迫", "lore":"斥候沿低潮露出的石路巡行，骨斧一次次划过同一条磨痕。潮水带走了名字，没能带走它的杀意。", "skills":"骨斧横劈：追近目标后蓄力挥斧。", "tips":"侧移避开斧面，抓住收招反击。", "model":"res://addons/ziyuan_level03/models/BoneAxeModel.tscn"},
	"bone_spike": {"name":"枯筋腐尸", "level":3, "role":"远程封路", "lore":"潮气让腐尸的筋骨绷得更紧。它在水线后徘徊，用腐质弹赶走每一个靠近工坊的人。", "skills":"腐质弹：保持距离并发射弹丸，也会横移或后撤。", "tips":"利用墙柱接近，等一轮射击结束再追击。", "model":"res://addons/ziyuan_level03/models/BoneSpikeModel.tscn"},
	"tomb_sword": {"name":"长剑墓卫", "level":3, "role":"直线突刺", "lore":"墓卫的剑刃比它的记忆更完整。它把蓄能工房当成墓室，将每个闯入者都视作盗墓人。", "skills":"长剑突刺：蓄势后沿直线出剑。", "tips":"横向错开突刺；引它撞上障碍，在收招破绽中进攻。", "model":"res://addons/ziyuan_level03/models/TombSwordModel.tscn"},
	"chain_jailer": {"name":"双链执刑官", "level":3, "role":"精英 · 环形扫场", "lore":"维修井里回荡着锁链拖过地面的声音。执刑官已分不清囚徒与访客，只剩下挥链的本能。", "skills":"双链扫击：连续正反挥动锁链，覆盖周围空间。", "tips":"不要在链鞭外圈久留，找准连击间隙穿入或后撤。", "model":"res://addons/ziyuan_level03/models/ChainJailerModel.tscn"},
	"sand_king": {"name":"沙缚王", "level":3, "role":"首领 · 三式沙咒", "lore":"被潮沙掩埋的工坊坊主一直守在最后一道闸庭。", "skills":"飞行沙咒、近身重踏与咒术连攻；半血后节奏加快。", "tips":"保持侧向移动躲沙咒，贴身时预留闪避；低血阶段更要耐心等待收招。", "model":"res://addons/ziyuan_level03/models/SandKingModel.tscn"},
	"dawn_shade": {"name":"曦影", "level":4, "role":"虚影 · 分身迷惑", "lore":"清晨的薄光在旧观测窗里凝成模糊的人影。没有实体的它，仿佛还在重复某次未完成的值班。", "skills":"镜像迷惑：受击分出假身；晨光致盲：短暂扰乱视野。", "tips":"辨认真身，击散假身后集中攻击；视线受扰时继续移动。"},
	"sun_puppet": {"name":"赤阳傀儡", "level":4, "role":"热浪压迫", "lore":"烈阳把木傀儡的纹路烧成金红色。头顶那团摇晃的日斑，是观测站正午时刻遗留的余温。", "skills":"热浪冲击：蓄力后向周围释放扩散的热浪。", "tips":"观察木躯蓄力，留出距离；侧移或闪避穿过波前。"},
	"iron_thistle": {"name":"白芒尖蓟", "level":4, "role":"扎根阻挡", "lore":"尖蓟在暴晒中疯长，铁一般的茎秆拦住了栈道。刺尖反射白光，像一排永不熄灭的警戒灯。", "skills":"飞刺弹幕；近身刺丛爆发。", "tips":"借掩体挡飞刺，绕开正面；近身时注意刺丛，分段进攻。"},
	"raven_roost": {"name":"群鸦归巢", "level":4, "role":"群体 · 分散偷袭", "lore":"暮色落在空巢上，归鸦却迟迟不肯安静。它们散成黑影，又在同一声啼鸣里聚成一支箭。", "skills":"四散偷袭与聚拢冲击交替进行，整群共用生命。", "tips":"留意聚拢方向，别被夹在鸦群中心；击中任意乌鸦都可削减共享生命。"},
	"witch": {"name":"袍冠女巫", "level":4, "role":"首领 · 孢子咒术", "lore":"她是日晷观测站的守灯人黎。她在穹顶试炼带火种上山的旅人。", "skills":"孢弹与毒池、三点孢弹、召唤孢子守卫、藤蔓横扫；半血后进入二阶段。", "tips":"连续移动躲孢弹，尽快离开毒池；处理守卫后抓住施法收招，利用障碍躲藤蔓。"},
	"spore_guard": {"name":"孢子守卫", "level":4, "role":"召唤物 · 近身扑咬", "lore":"女巫的孢子在地面结成短命的守卫。它们循着召唤者的意志行动，消散后只留下一阵干燥的尘息。", "skills":"近身扑咬：短暂蓄力后扑向目标。", "tips":"侧移避开扑击，在扑空后的停顿清理；召唤物不掉落金币。"},
	"palace_maid": {"name":"宫灯侍女", "level":5, "role":"远程夺能", "lore":"侍女照旧提灯巡行。灯芯一亮，光却往王座流去。", "skills":"前探夺火，或射出夺能烛火。", "tips":"用礼仪屏风挡住飞烛，等她收灯再靠近。"},
	"headless_guard": {"name":"无头宫卫", "level":5, "role":"近战突刺", "lore":"早已没人还能喊口令。它们齐步走过宴厅，继续执行熄灯那晚的王令。", "skills":"正反双斩，或蓄力后踏步突刺。", "tips":"躲开第一刀后先别靠近。等第二刀挥空再反击，遇到突刺就向侧面闪避。"},
	"crown_shadow": {"name":"冠影", "level":5, "role":"精英 · 避光", "lore":"影爪拖着断裂的冠齿，在黯掉的灯之间爬行。", "skills":"伏地扑袭，避光时可发射冠齿。", "tips":"点灯迫使冠影后退，利用掩体避开飞齿，再抢扑空的收招。"},
	"lightless_king": {"name":"无光之王", "level":5, "role":"首领 · 王冠附身", "lore":"王座周围的光都被日蚀冠吸走。你靠近时，王冠里有人抢着说话。", "skills":"扇列烛光、执杖前探、王冠离体与吸灯。半血后朝贡增强。", "tips":"石柱能挡飞烛。补亮王座厅两盏宫灯，抓住离冠收招打出双倍伤害。"},
	"night_smith": {"name":"铸夜工", "level":6, "role":"近战突袭", "lore":"他死在投料台前。交班铃沉寂了百年，他手里的料斗却从没停下。", "skills":"反复投料，接近或受击后追扑。贴身时掀起料斗。", "tips":"看他收肘、压低料斗时向侧面闪避，趁他弯腰收斗反击。"},
	"slag_beast": {"name":"炉渣兽", "level":6, "role":"滚动封路", "lore":"炉渣结了一层又一层的壳。裂缝亮起时，里面的东西开始爬行。", "skills":"收起四肢直线翻滚，沿途留下持续三秒的地火。", "tips":"见它缩头就横移，绕过余火追击。立柱能截住翻滚。"},
	"charred_knight": {"name":"焦铁骑士", "level":6, "role":"精英 · 重压", "lore":"他是第一批试穿日蚀甲的人。炉门打开时，已经分不清哪一层是铁，哪一层是皮肉。", "skills":"中距离挺肩冲撞，近身交替挥出两记重拳。", "tips":"避开第一拳后别急着回头。等双臂垂落，收招时受到双倍伤害。"},
	"night_furnace": {"name":"吞光夜炉", "level":6, "role":"首领 · 活熔炉", "lore":"炉底裂口的伤夜一直往上涌。炉内有人叫着彼此的名字，直到今天。", "skills":"扇形喷吐黑火，紫焰会折返并吞去火种能量。半血裂壳，独眼横扫。", "tips":"让立柱挡住回流紫焰。独眼扫过后，从已经熄灭的一侧切入。"},
	"faceless_shade": {"name":"无面影", "level":7, "role":"近身撕咬", "lore":"伤夜先抹去了名字，又擦掉了五官。它还记得人走路时，肩膀怎样一高一低。", "skills":"斜行靠近，抬脸张颚。贴身啃咬，稍远时错步前扑。", "tips":"空白的脸向后仰时横移。它合颚后会低头停顿。"},
	"light_devourer": {"name":"噬光者", "level":7, "role":"扑灭古灯", "lore":"它循光而来，一双翅膀合拢，几百年没断过的灯火便没了声息。", "skills":"优先扑向亮灯。蚀光时挨打会侧飞反扑，随后重新寻灯。无灯可扑时俯冲追人。", "tips":"合翼时命中可救灯。等它转向再横移躲开俯冲，靠近暗灯按 E 重燃。"},
	"shadow_elder": {"name":"影主", "level":7, "role":"精英 · 借影", "lore":"许多影子聚作一位老者，长须垂到胸前。它一抬手，你脚下便轻了。", "skills":"抽走你的影子，令它沿原路反扑。双袖还会放出两束向内合拢的星光。", "tips":"看见自己的影子立起就离开原位。冰棱可以截住回扑的影子。"},
	"hui": {"name":"晦", "level":7, "role":"首领 · 抢光", "lore":"有意识的夜。它曾替小满护住一小片安静的夜域，也曾把无辜的人吞进伤口。", "skills":"角间垂落星流，双翼掀起弦月。半血时吞灭两灯，伤夜遮住第三灯。", "tips":"先击散南灯残影，再按 E 重燃。灯下可避侵蚀，三灯齐亮时更容易击破外壳。"},
}
const ALIASES := {"res://scenes/enemies/MeleeEnemy.gd":"ruin_guard", "res://scenes/bosses/RuinGatekeeper.gd":"gatekeeper", "res://scenes/bosses/ruin_colossus.gd":"scorpion"}

# Map prototypes use these IDs; the collection and saved defeats use Ziyuan's IDs.
const DEPTHS_ALIASES := {"smelter":"night_smith", "slag":"slag_beast", "furnace":"night_furnace", "eater":"light_devourer", "hollow":"hui"}

static func canonical_id(id: String) -> String:
	return DEPTHS_ALIASES.get(id, id)

static func identify(actor: Node) -> String:
	if not is_instance_valid(actor): return ""
	var script: Script = actor.get_script()
	while script != null:
		var path := script.resource_path
		if path == "res://scenes/dungeon/depths/night_actor.gd":
			return canonical_id(actor.enemy_id) if DEPTHS_ALIASES.has(actor.enemy_id) else ""
		if path == "res://scenes/enemies/spider_combat.gd": return "silk_spider" if actor.attack_kind == 0 else "brood_spider"
		if path == "res://scenes/skills/creature_projectile.gd": return "broodling" if actor.kind == 1 else ""
		if path in ["res://addons/ziyuan_level03/enemy.gd", "res://addons/ziyuan_level04/room_enemy.gd", "res://addons/ziyuan_level04/witch.gd", "res://addons/ziyuan_level04/spore_guard.gd", "res://addons/ziyuan_level05/enemy.gd", "res://addons/ziyuan_level06/enemy.gd", "res://addons/ziyuan_level07/enemy.gd"]:
			return actor.enemy_id if actor.enemy_id in IDS else ""
		if ALIASES.has(path): return ALIASES[path]
		script = script.get_base_script()
	return ""

static func entry(id: String) -> Dictionary:
	if not ENTRIES.has(id): return {}
	var data: Dictionary = ENTRIES[id].duplicate(true)
	data.id = id
	data.stats = stats(id)
	return data

static func stats(id: String) -> Dictionary:
	var source: Dictionary = {}
	if THIRD.ENEMIES.has(id): source = THIRD.definition(id)
	elif FOURTH.ENEMIES.has(id): source = FOURTH.definition(id)
	elif WITCH.ENEMIES.has(id): source = WITCH.definition(id)
	elif NIGHT.ENEMIES.has(id): source = NIGHT.definition(id)
	elif FOUNDRY.ENEMIES.has(id): source = FOUNDRY.definition(id)
	elif PALACE.ENEMIES.has(id):
		# 图鉴默认显示首次出现时的数值，实战再记录实际个体。
		for roster: Array in PALACE_ROSTERS.ROSTERS.values():
			for slot: Dictionary in roster:
				if slot.id == id:
					var hp: int = Motion.level_hp(slot.hp, 5) if slot.get("support", false) else slot.hp
					return {"hp":hp, "damage":slot.damage, "speed":PALACE.ENEMIES[id].speed}
		source = PALACE.definition(id)
	else: source = EARLY.definition(id)
	if source.is_empty(): return {}
	var max_hp: int = source.hp
	if THIRD.ENEMIES.has(id) and id != "sand_king":
		max_hp = Motion.level_hp(max_hp, 3)
	elif (FOURTH.ENEMIES.has(id) and id not in ["raven_roost", "dawn_echo"]) or id == "spore_guard":
		max_hp = Motion.level_hp(max_hp, 4)
	return {"hp":max_hp, "damage":source.damage, "speed":source.speed}

static func create_model(id: String) -> Node3D:
	var data := entry(id)
	if data.is_empty(): return null
	var model: Node3D
	if data.has("model"):
		var rig: Node3D = (load(data.model) as PackedScene).instantiate()
		if id in ["ruin_guard", "gatekeeper"]:
			model = Node3D.new()
			rig.name = "Rig"
			model.add_child(rig)
			var animator := AnimationPlayer.new()
			animator.root_node = NodePath("../Rig")
			var library: AnimationLibrary = load("res://assets/characters/kaykit/skeletons/animations/warrior.tres" if id == "ruin_guard" else "res://assets/characters/kaykit/animations/locomotion.tres")
			animator.add_animation_library("idle", library)
			animator.autoplay = "idle/Idle_A"
			model.add_child(animator)
		else: model = rig
		model.scale *= float(data.get("scale", 1.0))
	elif id in NIGHT.IDS:
		model = load("res://addons/ziyuan_level07/visual.gd").new()
		model.enemy_id = id
	elif id in FOUNDRY.IDS:
		model = load("res://addons/ziyuan_level06/visual.gd").new()
		model.enemy_id = id
	elif id in PALACE.IDS:
		model = load("res://addons/ziyuan_level05/visual.gd").new()
		model.enemy_id = id
	elif id == "broodling": model = load("res://scenes/enemies/broodling_visual.gd").new()
	elif id == "witch": model = load("res://addons/ziyuan_level04/witch_model.gd").new()
	elif id == "spore_guard":
		model = load("res://addons/ziyuan_level04/visual.gd").new()
		model.build(id, Color.WHITE)
	else:
		model = load("res://addons/ziyuan_level04/room_visual.gd").new()
		model.enemy_id = id
	return model
