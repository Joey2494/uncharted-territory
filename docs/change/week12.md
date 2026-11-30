# Week12 修改记录

更新说明：2026-11-30 已补完第 1、2 项人物属性与武器永久升级，见本文末尾“1 和 2 人物属性与武器永久升级”。下面 11 月 25 日记录中的“未新增等级系统”仅描述当时状态，现已由本次实现替代。

日期：2026-11-25（北京时间）。本轮处理需求 3、4、5；修改保留在当前本地源码，未提交、未上传，也未重新导出根目录旧 exe。

## 3. 武器攻击范围内自动锁敌

- 八把角色专属武器通过 `WeaponLoadout.try_attack()` 共用自动瞄准逻辑。每次成功出手前，按当前武器配置的射程，选取最近的可见、存活、可处理战斗的敌人并转向；近战随后保存本次挥砍朝向，远程随后发射直线弹丸。
- 近战射程 2.2 米，远程使用各武器的 10～14 米射程；不隔墙锁定，不选择休眠、死亡或待释放敌人，不跨正式关卡的房间区域。第四关代理碰撞体以实际碰撞体位置检查距离，再解析其战斗实体。
- 无目标仍按原朝向攻击；攻击间隔、蓝量、弹药、换弹及动作限制继续生效。没有等待目标的状态，不会因敌人为空或刚死亡而卡住施法。
- 教学及操作指南同步说明自动瞄准。锁定发生在出手瞬间，弹丸发出后保持直线运动。

## 4. Space 闪避无敌窗口

原工程已经实现闪避无敌与冷却，本轮保留并验证默认参数：闪避移动 3 米，持续 **0.2 秒**，从开始到结束为无敌窗口；**0.8 秒**冷却从闪避开始计时，因此两次闪避间有约 0.6 秒非闪避间隔。

- 按最新要求，取消青色脚下光环，改为角色模型（含当前手持武器）在闪避无敌窗口内降低至原不透明度的 **45%**，无敌窗口结束或闪避中断后恢复原材质。HUD 状态显示“闪避无敌”，操作指南改为半透明提示。
- 半透明状态和 HUD 读取玩家的同一个无敌计时器，不以动画或独立视觉计时器判定伤害。默认无敌与闪避同时结束；若无敌时长短于闪避移动时长，则提前恢复正常显示，避免把非无敌阶段误标为无敌。
- 材质采用实例内副本，不修改共享模型资源；恢复原来的整体/表面材质覆盖。死亡、退出场景和闪避中断均清理透明状态，闪避开始时清除尚未结束的受击闪色，防止遮盖半透明反馈。
- 最新补充：三种视觉反馈同时使用——角色半透明、沿移动路径留下透明残影、角色上方显示面向镜头的“闪避”文字。文字仅在闪避无敌窗口内显示。
- 残影记录角色当前姿势、手持武器和世界位置，停留在采样位置，不跟随角色继续移动。无敌窗口内每隔至少 0.04 秒、移动至少 0.2 米生成一份（触发时先生成一份），最多保留 6 份；初始不透明度约 25%，在 0.22 秒内线性淡出并释放。碰墙原地停留不会连续堆叠残影。
- 无敌结束后停止生成残影、隐藏头顶文字并恢复角色原材质；已生成残影可继续短暂淡出，仅作路径轨迹，不延长无敌时间。死亡和场景退出立即清理残影。残影只复制视觉层级，移除动画播放器，不包含角色碰撞体、脚本、分组或战斗信号。
- 闪避期间普通伤害与直接伤害均被拒绝；窗口结束后重新受伤。重复按键不能重置无敌或绕过冷却，保留落地限制、攻击前摇限制和取消换弹行为。

## 5. 四角色基础生命翻倍

| 角色 | 原基础生命 | 当前基础生命 |
| --- | ---: | ---: |
| Knight | 5 | 10 |
| Lan | 5 | 10 |
| Iron | 6 | 12 |
| Astra | 4 | 8 |

角色配置、描述和 Player 默认值同步修改；人物选择页生命刻度上限调整至 12。正式关卡 HUD、结算及治疗原本读取实际 `hp/max_hp`，继续使用同一来源，验证满血、扣血、治疗上限及最大生命变化后的显示。

敌人伤害继续按绝对生命点扣除，护盾及治疗单次点数保留；例如无盾时受到 2 点伤害，Knight 从 10 降至 8。没有把敌人伤害也翻倍，生命增加会实际提高容错。

**升级成长边界：** 检索当前 `scenes/`、`scripts/`、`data/`，未发现角色等级、经验或生命升级成长实现，因此本次没有可同步的既有成长公式，也未新增等级系统。新增测试验证 HUD 能接收提高后的最大生命；这不代表已实现升级成长玩法。后续若接入独立成长模块，需以新的角色基础生命计算，并通过 `hp_changed(current, maximum)` 更新 HUD。

## 验证与证据

Godot 4.7.2。测试用户目录位于 `.review/week12-user*`；旧测试自身的档案覆盖路径位于 `.godot/`，不使用真实玩家存档。

| 检查 | 结果 | 日志 |
| --- | --- | --- |
| Week12 专项（三重反馈版复验） | 191 项通过，0 失败 | [character-week12.log](week12-evidence/character-week12.log) |
| 现有 Week11 武器规则 | 119 项通过，0 失败 | [weapons.log](week12-evidence/weapons.log) |
| 四个正式关卡武器整合 | 92 项通过，0 失败 | [campaign.log](week12-evidence/campaign.log) |
| 编辑器导入、脚本解析 | 退出码 0，无脚本解析错误 | [import.log](week12-evidence/import.log) |
| 实际 OpenGL 渲染（三重反馈版复验） | 退出码 0，确认半透明、路径残影、头顶“闪避”文字及结束清理 | [render.log](week12-evidence/render.log) |

专项覆盖四角色生命、HUD 当前/最大值、治疗、敌人绝对伤害、闪避即时/中段/结束无敌、恢复受伤、冷却拒绝连闪及冷却后可再次闪避；验证四角色半透明材质、共享资源不被修改、正常结束/重复闪避/提前中断后的完整恢复、短无敌窗口提前恢复、受击闪色不遮盖透明反馈及无光环节点。八把武器分别验证射程排除、自动转向、实际命中和空场出手，并验证死亡换目标、最近敌人、休眠排除与墙体遮挡。

三重反馈版新增检查覆盖四角色头顶文字即时出现/按时隐藏、首份残影、残影不跟随角色移动、沿实际移动路径增加、透明度随时间降低、寿命结束释放、无碰撞/动画播放器，以及死亡信号触发时三种效果的清理。现有 Week11 武器规则也在该版本重新执行。

渲染截图已替换为三重反馈方案，独立测试场景通过实际玩家物理移动与视觉采样，分别记录：[闪避前](week12-evidence/dodge-before.png)、[无敌窗口内的三重反馈](week12-evidence/dodge-window.png)、[闪避后及残影清理](week12-evidence/dodge-after.png)。截图在指定物理时间点暂停，供视觉核验，不作为手动闯关证明。

另执行了两份历史测试，**并非全套测试通过**：`character_combat_test.gd` 为 111 项检查、13 项失败，失败断言仍要求 K 直接施法及对应耗蓝/释放锁；`tests/scenes/week9_tests.gd` 为 120 项通过、23 项失败，失败涉及旧商城枪械、武器切换、宝箱与钱包规则。它们与当前 Week11 专属武器、K 补给及永久背包规则不一致，本轮未改写这些历史断言，也未对本轮修改前的版本重跑作基线对比。日志：[旧角色检查](week12-evidence/legacy-character.log)、[旧 Week9 检查](week12-evidence/legacy-week9.log)。旧 Week9 的闪避保护、伤害、首领冲击波及连击伤害相关检查通过。部分现有集成测试退出时保留 `ObjectDB` 实例未释放提示。

复验命令（项目根目录，Godot 路径按本机调整）：

```powershell
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/character_week12_test.gd
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/weapon_week11_test.gd
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/weapon_campaign_test.gd
```

## 1 和 2 人物属性与武器永久升级

日期：2026-11-30（北京时间）。依据 `docs/character-upgrade-week12.md`，实现上周开发文档“六 下周开发计划”中俞吉依的第 1、2 项。保留本地已有的第 3、4、5 项修改；本轮未改其他成员的图鉴、复活卡、地图、剧情或敌人平衡数值。未提交、未推送、未重导出旧 EXE。

### 玩法及费用

- 四个角色分别保存生命、能量、护盾等级。生命 5 级、每级 +1，费用 30/45/70/105/150；能量 5 级、每级 +5，费用 25/40/60/90/130；护盾 3 级、每级 +1，费用 60/110/180。角色之间互不影响，三条全满合计 1095 金。
- 八把武器分别保存 0～3 级；四把零费武器费用 40/80/140，四把战术武器费用 60/120/200。按 MD 逐级叠加攻击间隔、伤害、射程、弹速、弹匣、换弹、能耗、减速或余烬效果；伤害上限分别为 2 和 3。
- 三阶短剑击退从 0.12 米提高到 0.24 米（MD 未给出具体增强量，本次取双倍），仍使用扫掠碰撞，不穿墙。三阶近战射程同时更新实际攻击体积和挥砍显示，不能只改变锁敌范围。
- **与 Week11 的有意数值差异：** 按本次 MD，符文短杖基础耗能从 5 改为 10，Lv1 后 9；线圈卡宾枪从不耗蓝改为基础每发 10、Lv3 后 9，同时仍消耗一枚线圈弹。寒晶、引火基础耗能仍为 5。星烬引火被动由旧版降低 20% 改为当前耗能再减 2，即 Lv0 实际 3、Lv3 实际 2。人物被动说明、武器详情与旧武器测试同步调整。
- 岚整备射击叠加在升级后的直接伤害上，满级战术武器 3 + 整备 1 = 4；这项技能加成不属于武器基础伤害硬上限。
- 寒晶通过独立的武器减速计时及系数接口，在四关普通敌人上实现 30%/40%、2/2.5 秒；不相乘叠加、不冻结，Boss 免疫。原技能减速接口保留，两种减速同时存在时取较慢速度，各自到期。
- 引火弹丸携带出手时的余烬伤害，延迟 1 秒造成 1/2 点伤害，同一目标只保留一份待结算余烬。弹丸还保存直接伤害、射程等出手快照。

### 永久钱包与存档

沿用现有 `profile.coins` 作为唯一永久钱包，未另建 `wallet.gold` 副本，避免同一资产出现两个余额。`profile.upgrades` 内分别保存 `character` 和 `weapon` 字典，并增加 `upgrade_version=1`。旧角色所有权、确认选择、背包和结算流水继续保留。

升级接口为 `Profile.purchase_upgrade(kind, id, stat, expected_level)`。只在主菜单升级页开放期间接受请求，事务锁覆盖两条升级线；确认请求携带显示时的等级，重复确认被拒绝。扣款和新等级由现有 `.tmp → 原子替换` 一次保存，失败回滚余额和对应等级表。余额不足、满级、无效项目及失效确认不扣费；保存错误通过界面状态显示。

缺字段、未知 ID 和错误类型安全加载，等级限制在合法区间；旧版本首次读取补全等级并写回版本号，替换前保留有效 `.bak`。本次所有验证均使用项目内隔离目录或测试专用档案，没有读取或覆盖真实玩家档案。

### 界面与生效时机

主菜单下方新增“人物与武器升级”。页面分“角色属性”“武器”两个标签，可切换四名角色或八把武器，展示当前等级、当前属性、下一级效果、费用及永久余额。余额不足和满级按钮禁用；点击升级先弹出确认，待确认期间禁用升级按钮；取消或返回不消费金币。

成功后立即刷新余额和预览，菜单玩家生命填满到新上限并发送 `hp_changed(current, maximum)`；能量、护盾只更新上限并保留当前值。开局统一重新计算全部基础属性、装填对应升级后的初始弹匣并保存武器快照；进入战斗后升级入口及交易关闭，暂停也不能升级。武器切换不补弹，菜单刷新也不补弹。跨正式关卡、角色和独立试玩复用同一档案等级。

修复了主菜单延迟抢焦点在场景销毁后调用的问题：延迟函数再次检查节点是否仍在树内且可见。升级页采用可滚动内容，实际检查 1280×720 与 480×800 布局。

### 文件清单

| 文件 | 本次改动 |
| --- | --- |
| `scripts/integration/upgrade_rules.gd` | 新增纯配置：费用、等级上限、逐级武器效果及预览文案 |
| `scripts/integration/player_profile.gd` | 独立等级表、旧档迁移、串行交易、预期等级校验、失败回滚及版本写入 |
| `scenes/player/character_catalog.gd` | 在原始角色属性上加升级增量；同步能耗及被动说明 |
| `scenes/player/Player.gd` | 菜单/开局属性刷新及 HP、能量、护盾信号 |
| `scenes/weapons/weapon_catalog.gd` | 有效武器属性、升级后描述、弹匣状态、星烬减耗 |
| `scenes/weapons/weapon_loadout.gd` | 局内属性快照、开局弹匣、近战碰撞范围、击退及弹丸配置 |
| `scenes/skills/energy_bolt.gd`、`scenes/weapons/weapon_ember.gd` | 消费弹丸快照，执行升级减速和余烬 |
| `scenes/enemies/MeleeEnemy.gd`、`ruin_sentinel.gd` | 第一关普通敌人武器减速与速度恢复 |
| `scenes/dungeon/level02/hub_guard.gd` | 第二关绕行移动读取实际减速系数 |
| `addons/ziyuan_level03/enemy.gd` | 第三关普通敌人武器减速接口 |
| `scenes/dungeon/level04/observatory_enemy_compat.gd`、`observatory_guard.gd` | 第四关普通敌人及特殊推进状态减速计时 |
| `addons/ziyuan_level04/room_enemy.gd`、`spore_guard.gd` | 房间普通敌人及孢子守卫武器减速接口 |
| `scenes/ui/upgrade_screen.gd` | 新增双标签升级页、确认、状态提示、钱包刷新及关闭清理 |
| `scenes/ui/start_screen.gd` | 升级入口及安全延迟焦点 |
| `scripts/integration/menu_navigation.gd` | 主菜单开关、升级成功时刷新玩家、局内入口拦截 |
| `Main.gd` | 开局关闭升级权限、刷新属性及填充初始弹匣 |
| `tests/upgrade_week12_test.gd` | 新增升级、真实写档失败、HUD 信号及实际命中测试 |
| `tests/upgrade_readback_test.gd` | 新增独立进程重读钱包、等级、所有权和背包检查 |
| `tests/upgrade_campaign_test.gd` | 新增主菜单确认操作、四角色四关接线及截图检查 |
| `tests/weapon_week11_test.gd` | 将耗能断言更新为本次 MD 的基础值，其余原武器规则保留 |
| `docs/change/week12-evidence/upgrade-*`、`upgrades.log` | 本次日志与渲染截图；对应新脚本 `.uid` 为 Godot 自动生成标识 |

### 验证结果

Godot 4.7.2；全部使用隔离存档。测试共 **769 项检查通过**，另有独立进程重读 PASS。以下结果针对本轮源码；未宣称所有历史测试或人工通关、数值平衡已经验收。

| 检查 | 结果 | 证据 |
| --- | --- | --- |
| 升级专项 | 230 项，0 失败 | [upgrades.log](week12-evidence/upgrades.log) |
| 独立进程重读 | PASS；余额 93150，角色/武器满级、所有权与背包保持 | [upgrade-readback.log](week12-evidence/upgrade-readback.log) |
| 主菜单与四关升级整合、真实渲染 | 29 项，0 失败；四个正式场景各使用不同满级角色 | [upgrade-render.log](week12-evidence/upgrade-render.log) |
| 既有武器规则（新耗能口径） | 121 项，0 失败 | [upgrade-weapons.log](week12-evidence/upgrade-weapons.log) |
| 既有四关武器接线 | 92 项，0 失败 | [upgrade-campaign.log](week12-evidence/upgrade-campaign.log) |
| 既有 Week12 锁敌、闪避、生命 | 191 项，0 失败 | [upgrade-character.log](week12-evidence/upgrade-character.log) |
| 永久钱包与背包 | 106 项，0 失败 | [upgrade-backpack.log](week12-evidence/upgrade-backpack.log) |
| 编辑器导入与脚本解析 | 完成，退出码 0 | [upgrade-import.log](week12-evidence/upgrade-import.log) |

专项额外覆盖了事务信号回调中重入另一升级线的拒绝、两条线各自写档失败回滚、升级后实际弹丸伤害、寒晶减速参数、余烬两发不叠加、普通敌人减速恢复、Boss 免疫，以及岚满级线圈枪伤害 4 和能量/弹药同时扣除。旧四关武器测试退出时仍有 2 个 ObjectDB 实例提示；本次升级专项与最终渲染日志无脚本错误。

截图：[主菜单入口](week12-evidence/upgrade-menu.png)、[角色属性页](week12-evidence/upgrade-characters.png)、[确认弹窗](week12-evidence/upgrade-confirm.png)、[武器页](week12-evidence/upgrade-weapons.png)、[竖屏](week12-evidence/upgrade-portrait.png)。展示存档为测试夹具，金币不代表新玩家初始赠送。

复验时在项目根目录设置隔离 APPDATA 后运行；重读测试依赖先运行升级专项生成夹具：

```powershell
$env:APPDATA = 'D:/uncharted-territory/.review/upgrade-user'
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/upgrade_week12_test.gd
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/upgrade_readback_test.gd
& 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --path . --rendering-method gl_compatibility --script res://tests/upgrade_campaign_test.gd -- --capture
```

交付边界：敌人强度仍需与字远联调，约 100 金/局及约 15 局满主角色加主武器为设计目标，本轮未据此改奖励或敌人数值。旧根目录 EXE 不含本次升级；正式导出前仍需重建导入缓存，并在新 EXE 中复测升级、旧档、跨关和失败结算。
