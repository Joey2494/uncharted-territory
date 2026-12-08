extends RefCounted
## 现场读物与口述分开。手记存稳定编号，旧存档也能按同一份正文重建。

const PAGES := {
	"field_note_1": ["沉入地下的旧王城", "旧王城在百年前沉入地下。\n\n烬伯嘱我穿过遗迹，沿北门山路寻找星煤与灯机，尝试重新点亮圣灯。王族的动员令与近卫的换岗记录，也许能说明长夜降临前发生过什么。"],
	"castle_board": ["王族战争动员令", "奉王族之命，筹造「日蚀」。王城军械署即日起征调各矿区矿石，优先供给铸造与冶炼；各工坊将齿轮、轴件、传动机件登记封装，送往王室指定库房。\n\n北门近卫负责核验车队、清点载货。未经许可，矿石与机件不得挪作他用。各处守备依战争动员令留守原岗，等候下一道命令。"],
	"courtyard": ["北门近卫交接簿", "十二名近卫当值名册\n外门岗　一号、二号、三号、四号、五号、六号。\n内门岗　七号、八号、九号、十号、十一号、十二号。\n\n最后一次换岗记录\n暮钟后，十二名近卫到齐，兵器与门钥核对无误。运送矿石与机件的末班车队已入城。北门落闸，内外岗交接完毕。\n\n附令：全员留守，未得命令不得离岗。"],
	"castle_cliff": ["圣灯分龛", "灯芯已移"],
	"castle_exit": ["北门禁令", "没有命令，谁也不许过"],
	"field_note_2": ["深矿 · 地底的太阳", "王族拆走了灯芯。北门后的矿道里，还留着最后一车星煤。\n\n白鸦说，旧矿轨已经修通。这一次能走到矿难那年没人走到的深处。"],
	"mine_entry_log": ["百年前的采矿记录", "熄灯之夜前一天\n北线星煤按「日蚀」征调令封存押运，不得挪作他用。\n带班叮嘱：灯灭即撤，不得独往。\n\n最后一页之后，无人再签。"],
	"cave_sign": ["矿工值班记录", "东线送电。北线通前厅。西线通岩芯勘验室。\n\n换班留言：\n「星煤停产前，最后一班没上来。他们说在最深处，听见了光的声音。」"],
	"relay": ["星煤运输记录", "最后一车星煤，103 号矿车，装满后未运出。矿难后失联。\n\n「这一车，够灯烧七天。」"],
	"cave_sample": ["矿层切片", "星煤的纹路。黑得像夜，热得发烫。断面里有细小的节理，像……骨头。矿工叫它『地底挖出来的太阳』。"],
	"cave_nest": ["妹妹的留言", "矿难后第九天。\n\n哥：我被拾火者救出来了，在下层救援站等过你。他们准备从工坊的检修井往下走，找出矿难的原因。我跟他们一起去，也许能找到让灯再亮的办法。你要是先回家，就给我留一盏灯。——小满"],
	"cave_gauge": ["深矿口刻痕", "别往最深处走。有东西守着星煤，像守着自己的命。"],
	"coal_cart_mark": ["七日用量", "103 号矿车 · 车侧刻痕\n\n「这一车，够灯烧七天。」\n\n最后一车星煤，装满，未运出。"],
	"field_note_3": ["潮汐工坊 · 沉沙的坊主", "下到山脚，才听懂巨蝎为什么守着矿。矿难不是意外。黎说她曾沿着检修井往下走，查矿难的原因。下潜队走到潮汐工坊。王族抽走灯芯后，这里封存了灯机。\n\n灯机在工坊主人手里。坊主是百年前的人，名字已经没人叫了。"],
	"workshop_log": ["工坊运作记录", "圣灯灯机由潮汐工坊制造，也由这里负责维护。\n\n王族抽走灯芯后，命工坊封存灯机，不得交给任何人。"],
	"workshop_shutdown": ["工坊停运记录", "退水不是退潮，是有人在下面抽走了一整条暗河。\n\n抽水之后，工坊停运。灯机封存，坊主留在库内看守。"],
	"workshop_mural": ["坊主石刻", "坊主守着灯机，不肯让它落进王族手里。\n\n他在这里等了一百年，等到被沙埋住。"],
	"lamp_machine": ["", ""],
	"tide_ruler": ["测水尺", "「我赌是涨水。等水退了，这块石头会多露出来一截。」\n——半尺"],
	"shore_shift": ["泄压前后的两道刻痕", "泄压前，岸石贴着白线。泄压后，水位退了三格。白线留在原处，石头朝井口越过了一格。"],
	"half_list": ["半尺没寄出的战利品单", "「海岸离我又近了一尺。」\n\n「我在井边量，确实近了一尺。可要是站在岸上量呢？他们家门前就少了一尺。针在山顶观测站，我走到过穹顶。从那儿回来的路，是我编的。」\n——半尺", {"erased_first_line": true}],
	"salt_tree": ["花园里的盐果枝", "叶背结着盐，枝上还挂着新果。最沉的那根枝条底下托着一圈细绳，活结系得稳稳的。"],
	"field_note_4": ["这次上山为了什么", "水退了三格，岸石横移了一格。我在旧图上划掉了宝箱。要是泊星针靠搬动别人的土地给人抄近路，就算我掉头，也还会有人拿着半尺的抄本进山。先查怎么把岸送回去。回家的事，别指望那枚针。"],
	"mirror_log": ["夹在救难图里的信", "那晚雾很大。三条船都看不见港灯。我用泊星针把港口拉到了船前面。等最后一条船靠稳，我才敢松手。\n\n第二天，一个孩子领我到他家门口，问我最下面三级台阶去哪儿了。我跟他走到水边，才知道连他家的台阶也跟着码头走了。\n\n我把停针的位置刻在升降台上。收针前，记得先看看回去的轨道。\n——绫砂"],
	"wing_sign": ["分度厅的双面路标", "东箭头旁夹着一截底片。\n「曝光室可用单灯读片。先校准，西翼的增援门就会亮。」\n\n西箭头上缠着灯丝。\n「折光栈道清场后，给东翼接上第二盏对照片灯。两翼之间可走横桥。」"],
	"coast_projection": ["穹顶下的投影", "镜片对准后，三段星迹合在一起，指向主穹顶。投影里，岸线的两端又近了一截。"],
	"fourth_portrait": ["第四枚工牌的主人", "合影正面站着三个人。洗出的原片多留了一角铜镜。镜中是绫砂，一手握着快门线，一手攥着沾沙的镜头盖。"],
	"habitat": ["主穹顶的门框", "白色巢丝上缠着海藤，藤梢托着一颗盐果。门框的石缝里，刀尖刻下最后一行字。\n\n「穹顶是真的。从这儿回家的线，我没走过。」\n——半尺"],
	"needle_folded": ["升降台的停针刻度", "轨道扣紧，针尖才折回镜座。窗外，断开的两截海岸慢慢接到了一起。升降台沿着扣好的轨道，越过交界。"],
	"return_bay": ["还岸湾 · 归途实测", "回到边城驿站，抄图人拿出那张只抄了一半的图。我把它翻到背面，指着自己走过的那条实线。\n\n「我从这儿出来的。从升降台到还岸湾，这段可以抄。」"]
}

const POWERED := "东线送电。北线通前厅。西线通岩芯勘验室。\n\n换班留言：\n「星煤停产前，最后一班没上来。他们说在最深处，听见了光的声音。」"
const RELEASED := "「我赌是涨水。等水退了，这块石头会多露出来一截。」\n\n「水退了三格。缺角的岸石越过白线，往井口挪了一格。」\n——半尺"

const REACTIONS := {
	"courtyard": "名册写到最后一笔就停了。后来的人，连补一行的机会都没有。",
	"relay": "灯亮了。可这电，是谁接回来的？",
	"cave_nest": "至少知道她没留在矿里。剩下的路，得我自己走完。",
	"cave_gauge": "连名字都没留下，只有一个警告。前面不会再有人接应了。",
	"half_list": "难怪回程没地名。亏我还想照着那条虚线走。",
	"mirror_log": "雾里那三条船等不起。可那孩子的台阶，也得有人还。",
	"coast_projection": "刚刚又短了一截。过了这么久，这枚针还开着。",
	"habitat": "好，半尺。你没走过的那一段，我自己画。"
}
const LAN_NOTE := "你没在家等我。往下的路，我替你先走一段。"
const AT_BOARD := {
	"knight": "连一张图样都没附上。王族到底想拿它做什么？",
	"iron": "我带兵时最怕这种写法：事情写全了，人却一个都没安排退路。",
	"lan": "单子上有去处，没有回程。",
	"astra": "把整座城的家底都算进去了，却没写谁会来点收。"
}

static func visual(id: String) -> Dictionary:
	if not PAGES.has(id) or PAGES[id].size() < 3: return {}
	var data: Variant = PAGES[id][2]
	return data if data is Dictionary else {}

static func body(id: String, variant: String = "", traveler: String = "") -> String:
	if id == "cave_sign" and variant == "powered": return POWERED
	if id == "tide_ruler" and variant == "released": return RELEASED
	var text: String = PAGES[id][1]
	if id == "return_bay" and not traveler.is_empty(): text += "\n\n绘图人：" + traveler + "。"
	return text

static func refresh_saved(page: Dictionary) -> Dictionary:
	var id: String = page.id
	if not PAGES.has(id): return page
	var previous: String = page.body
	var variant: String = page.get("variant", "")
	if id == "cave_sign" and "两盏灯都亮" in previous: variant = "powered"
	if id == "tide_ruler" and "三格" in previous: variant = "released"
	var traveler: String = page.get("traveler", "")
	if id == "return_bay" and traveler.is_empty() and "绘图人：" in previous:
		traveler = previous.get_slice("绘图人：", 1).get_slice("。", 0)
	page.title = PAGES[id][0]
	page.variant = variant
	if id == "cave_sign": page.kind = "metal"
	if id in ["castle_board", "courtyard"]: page.kind = "paper"
	if id in ["castle_board", "courtyard", "castle_cliff", "castle_exit"]: page.mark = "实测"
	if not traveler.is_empty(): page.traveler = traveler
	page.body = body(id, variant, traveler)
	return page
