# 旧王城行旅指引

第一关已采用场景标记、已有图标描边和停滞后的单行按键提醒。当前设计与触发参数见 [第一关轻量场景引导](level01-light-guidance.md)。

基础操作沿用真实成功事件和 player_profile.cfg 保存机制。展示记录与掌握记录分开，地图和手记分别记录，可选机关及补给不阻塞基础教学完成。操作指南保留关闭和重新开启入口。

验证入口为 tests/scenes/contextual_tutorial_tests.gd、tests/scenes/hud_compact_layout_tests.gd 与 tests/integration_tutorial_audio_test.gd。本次分别通过 57、776、23 项检查，均为零失败。已核对 1280×720 实际引擎离屏画面，尚未进行完整人工通关试玩。
