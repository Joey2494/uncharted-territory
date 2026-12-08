extends RefCounted
## Presentation fixtures only. IDs/model keys are stable; no combat values or saves are read/written.
enum Discovery { UNDISCOVERED, DISCOVERED, DEFEATED }
const FILTERS: Array[String] = ["全部", "普通敌人", "精英敌人", "首领 Boss"]
# Presentation adapter for actual combat flags, never inferred from mock stats or model shape:
# spider_combat.gd: attack_kind == 1 is elite (RuinSentinel.tscn); Crawler defaults to 0.
# addons/ziyuan_level03/enemy.gd: tomb_sword / chain_jailer are elite; sand_king is_boss().
# RuinColossus.tscn: the scorpion belongs to the bosses group.
const ENEMY_CATEGORIES := {
	"crypt_spider":"普通敌人", "bone_axe":"普通敌人", "bone_spike":"普通敌人",
	"venom_spider":"精英敌人", "tomb_sword":"精英敌人", "chain_jailer":"精英敌人",
	"dread_scorpion":"首领 Boss", "sand_king":"首领 Boss",
}
# All current authored faces point down local -Z. The viewer camera is on +Z.
# Presentation-only yaw; never rotate the source scene or an enemy actor.
const FRONT_YAWS := {
	"crypt_spider": PI, "venom_spider": PI, "dread_scorpion": PI,
	"bone_axe": PI, "bone_spike": PI, "tomb_sword": PI,
	"chain_jailer": PI, "sand_king": PI,
}
const MODELS := {
	"crypt_spider": preload("res://scenes/enemies/CryptSpiderModel.tscn"),
	"venom_spider": preload("res://scenes/enemies/VenomSpiderModel.tscn"),
	"dread_scorpion": preload("res://scenes/bosses/DreadScorpionModel.tscn"),
	"bone_axe": preload("res://addons/ziyuan_level03/models/BoneAxeModel.tscn"),
	"bone_spike": preload("res://addons/ziyuan_level03/models/BoneSpikeModel.tscn"),
	"tomb_sword": preload("res://addons/ziyuan_level03/models/TombSwordModel.tscn"),
	"chain_jailer": preload("res://addons/ziyuan_level03/models/ChainJailerModel.tscn"),
	"sand_king": preload("res://addons/ziyuan_level03/models/SandKingModel.tscn"),
}

static func mock_entries() -> Array[Dictionary]:
	var records: Array[Dictionary] = [
		entry("crypt_spider", "墓穴猎蛛", "穴居异兽", 2, "古堡下层 · 遗迹裂隙", "石缝间细密的丝线，是这些穴居猎手留下的路标。它们在无光的廊道中等待震动，以节肢敲击地面寻找闯入者。", "敏捷猎手", "坚硬甲壳", "近距离", "扑咬、交替挥足；接近目标后突然缩短距离。", "引出扑击后从侧翼接近，留意挥足后的停顿。"),
		entry("venom_spider", "蚀毒哨蛛", "穴居异兽", 1, "古堡下层 · 潮湿墓道", "幽绿色的毒囊在腹下缓慢鼓动。与猎蛛不同，它们守在通道边缘，以腐蚀性的分泌物驱离入侵者。", "远程骚扰", "毒囊 / 甲壳", "中距离", "毒液喷射、近身撕咬；持续压迫狭窄通道。", "避开正面喷射，趁攻击间隙接近侧腹。"),
		entry("bone_axe", "骨斧斥候", "不死守卫", 2, "王陵外围 · 墓门", "断裂的战旗早已褪色，斥候仍循着生前的巡逻路线往返。粗重石斧上的刻痕，记录着无人知晓的旧日战事。", "近战压迫", "朽骨 / 铁器", "近距离", "追击、正面斧击；以连续逼近限制行动空间。", "侧移避开斧刃，在收招时切入。"),
		entry("bone_spike", "枯筋腐尸", "不死守卫", 1, "王陵外围 · 腐影回廊", "被埋藏的守墓者重新站起，腐败的筋肉缠住骨架。它们的目光迟缓，却能将凝结的腐质掷向远处。", "远程封路", "腐质 / 朽骨", "远距离", "投掷腐质弹；利用距离封锁前进方向。", "借柱躲避投射物，等齐射结束再接近。"),
		entry("tomb_sword", "长剑墓卫", "不死守卫", 1, "王陵深处", "墓室中的剑卫曾向王座宣誓。厚重盔甲仍守在门前，长剑划过石面时发出尖锐的回响。", "突刺精锐", "重甲", "直线中距离", "蓄势突刺、长剑横扫。", "诱导直线攻击，在停顿时反击。"),
		entry("chain_jailer", "双链执刑官", "不死守卫", 1, "王陵深处 · 刑场", "两条锈链从拱门的阴影中拖出。执刑官早已忘记囚犯的姓名，却没有忘记封锁整座刑场的职责。", "范围压制", "重甲 / 锁链", "环形范围", "双链扫击；以环形攻击压迫外圈。", "观察锁链轨迹，利用内圈空隙。"),
		entry("dread_scorpion", "灾厄巨蝎", "遗迹霸主", 2, "深层遗迹 · 巨兽巢穴", "古老的甲壳如磨损的玄铁，巨钳在石地上留下长沟。尾端的毒刺高悬，仿佛一柄等待落下的刑具。", "重型首领", "厚甲 / 毒刺", "近战与尾击", "巨钳夹击、尾刺重击；以宽大的身体封堵路线。", "观察抬钳和扬尾动作，绕向侧翼寻找攻击窗口。"),
		entry("sand_king", "沙缚王", "遗迹霸主", 1, "王陵王座", "尘沙自空洞的王冠中流下。被誓约束缚的君王仍坐镇陵寝，破碎的咒文随着每一次呼吸重新浮现。", "咒术首领", "沙咒护体", "混合距离", "沙咒投射、近身重踏与连段施法。", "侧移躲开飞行沙咒，近身留意重踏。"),
	]
	# Display samples, deliberately separate from combat configuration and calculations.
	var samples := {"crypt_spider":[120,14],"venom_spider":[100,12],"bone_axe":[80,16],"bone_spike":[90,12],"tomb_sword":[160,24],"chain_jailer":[240,28],"dread_scorpion":[1200,48],"sand_king":[960,36]}
	for record in records:
		record.attributes["生命"] = str(samples[record.id][0])
		record.attributes["攻击"] = str(samples[record.id][1])
	# Empty collection slots, not additional species. Reuse only existing silhouettes.
	var silhouettes := ["crypt_spider", "bone_axe", "dread_scorpion", "sand_king"]
	for i in silhouettes.size():
		records.append({"id":"reserved_slot_%02d" % (i+1), "reserved":true,
			"model_key":silhouettes[i], "category":"预留卡位", "state":0})
	return records

static func entry(id: String, title: String, category: String, state: int, habitat: String, lore: String, role: String, armor: String, reach: String, attacks: String, weakness: String) -> Dictionary:
	return {"id":id, "model_key":id, "name":title, "category":ENEMY_CATEGORIES.get(id,"未分类"), "family":category, "state":state,
		"habitat":habitat, "lore":lore, "attributes":{"定位":role,"防护":armor,"威胁距离":reach}, "attacks":attacks, "weakness":weakness}

static func category_for(record: Dictionary) -> String:
	if record.get("reserved",false): return "预留卡位"
	var known: String = ENEMY_CATEGORIES.get(str(record.get("id","")),ENEMY_CATEGORIES.get(str(record.get("model_key","")),""))
	if not known.is_empty(): return known
	var supplied := str(record.get("category",""))
	return supplied if supplied in FILTERS and supplied != FILTERS[0] else "未分类"

static func matches_filter(record: Dictionary, category: String) -> bool:
	if category == FILTERS[0]: return true
	return not record.get("reserved",false) and category_for(record) == category
