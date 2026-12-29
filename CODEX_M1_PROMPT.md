你现在从零承接跨端单机 2D 像素动作肉鸽游戏 **《烬火长歌》 (`Embersong` / `D:\code\embersong`)** 的 **里程碑 1（M1）：48×48 胡桃核心打击感练功房、护摩之杖 + 往生纸伞、调色板换装与单机存档地基** 建设任务。

请**先完整阅读根目录最新版规格说明书 `GAME_DESIGN_SPEC.md` (v2.0)**，严格按其中视觉标准、帧数据、胡桃特色机制、调色板换装、存档结构与工程红线实施。

---

### 核心纪律（先读再动）
1. **引擎与工具路径**：
   - 本机已就绪 **Godot 4.8 Standard (`4.8.stable.official`)**：
     - 控制台/无头验收：`D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe`
     - 图形编辑器：`D:\code\tools\godot\Godot_v4.8-stable_win64.exe`
   - 统一使用 `mobile` 渲染器（PC / Android / iOS 一致支持 2D 法线光照与 HDR Bloom），严格 `60Hz` 物理步长。
2. **必须一眼看出是「胡桃」+ 零廉价感红线**：
   - 全项目强类型 GDScript；手写 `.tscn` / `.tres` **严禁伪造随机 `uid://`**，统一使用清晰 `res://` 路径。
   - **采用 `48×48` 像素主角画布**：在 `src/art/procedural_pixel_factory.gd` 中精心绘制具备极高胡桃辨识度的像素帧——宽檐乾坤泰山帽（帽前红梅 + 飘动黑红符纸）、超长动态双马尾、梅花瞳高光、红黑往生堂燕尾袍、长柄发光护摩之杖，并配备独立平滑跟随且带小表情的**小幽灵跟班**！
   - 所有角色与地形贴图必须自动生成**配对法线贴图（Normal Map）**并挂载 `CanvasTexture` + `PointLight2D` 动态光影 + `WorldEnvironment` HDR Glow。
   - 支持外部资产热替换：若 `res://assets/sprites/<id>.png` 与 `<id>_n.png` 存在则优先加载。
3. **不要替我执行 `git commit` 或 `git push`**，跑通全部无头单测与场景冒烟后汇报，由我试玩审核。

---

### M1 必须交付的核心模块

#### 1. 工程配置与 5 大全局单例（`project.godot` + `src/autoload/`）
- 配置 `project.godot`（应用名 `《烬火长歌》 Embersong`、`1280×720`、`canvas_items` + `expand`、`mobile` 渲染器、Nearest 过滤、像素吸附、60Hz 物理、Layer 1~9、完整键鼠+手柄 `InputMap`、5 个 Autoload）。
- `game_events.gd`：全局战斗、换装、成就、存档信号总线。
- `hitstop_manager.gd`：差异化顿帧（35ms / 65ms / 110ms）、完美弹反慢镜（`0.25x` 持续 `0.14s` 并可靠还原 `1.0`）、方向性震屏事件、移动端震动（`Input.vibrate_handheld`）。
- `input_router.gd`：聚合键鼠 / 手柄 / 手机触控，自动识别活跃设备并实现 `0.15s` 动作预输入缓冲。
- `sfx_synth.gd`：预合成 PCM 分层打击音效（挥枪破风、轻重击打、赤炎暴击、招架清脆金属“叮！”、化蝶风铃、撞墙闷响、安神秘法低频轰鸣、换装叮咚、成就提示音），无头模式安全静音降级。
- `save_manager.gd`：**单机双层存档地基**——支持 3 槽位 `slot_1~3_meta.json`（永久解锁武器/皮肤/成就/魂晶/统计）与 `slot_1~3_run.json`（局内断点续玩），采用临时文件原子写入 + `.bak` 备份与 schema 版本校验，支持在测试中注入自定义保存目录避免污染正式存档。

#### 2. 零渲染依赖的纯核心逻辑层（`src/core/`）
- `collision_layers.gd`、`combat_constants.gd`、`frame_data.gd`：精确落位规格书第 3、4 节所有移动、跳跃、土狼跳、缓冲、护摩之杖三连、空中赤炎落枪、往生纸伞弹反参数。
- `weapon_catalog.gd`：定义武器统一数据模型（攻击段数、帧表、倍率、范围、击退、专属暴击条件、描述），M1 完整注册 **护摩之杖**（主武器）与 **往生纸伞**（副手），预留双槽位切换架构供 M2 扩充其余 4 把武器。
- `outfit_catalog.gd`：定义 **调色板换装数据模型（8 色语义槽 + 粒子/残影色 + 解锁条件）**，M1 先注册 **「往生堂堂主」**（默认）与 **「宿雪桃红」**（练功场可直接按键切换试穿），为 M3 扩展 8 套皮肤打通完整管线。
- `combat_math.gd`、`run_state.gd`：完整实现彼岸蝶舞（耗当前 25% HP 保底 1 HP，+45% 火伤，击杀续时）、血梅香叠加与跳伤、血之灶火（半血 +33% 火伤 / +12% 攻速 / 护摩终结必暴）、安神秘法（按命中人数回血、半血增伤且回血翻倍）、橙血 Rally 反击吸回、撞墙追加 25% 伤害与眩晕判定。

#### 3. 暗夜像素美术、调色板换装与 5 个核心 Shader（`src/art/` + `assets/shaders/`）
- `procedural_pixel_factory.gd`：生成 `48×48` 语义色胡桃完整动画序列帧（Idle、Run、Jump、Fall、WallSlide、Dash、Attack1、Attack2、Attack3、DiveSlam、Parry、SkillE、UltQ、Hurt）+ 独立小幽灵帧 + 护摩赤炎刀光弧线 + 练功木桩 + 巡夜阴兵 + 幽冥灯灵 + `16×16` 无妄坡青石砖/单向木台/红灯笼 + 自动高度场法线贴图。
- 5 个 `.gdshader`：
  1. `palette_swap.gdshader`（8 槽位语义调色板实时换装，与 `hit_flash` 兼容共存！）
  2. `hit_flash.gdshader`（受击闪白 / 暴击金闪）
  3. `afterimage.gdshader`（随当前装束变色的化蝶残影）
  4. `shockwave.gdshader`（招架/落枪/大招屏幕径向扭曲波纹）
  5. `low_hp_vignette.gdshader`（半血「血之灶火」边缘赤焰呼吸暗角）

#### 4. 胡桃玩家控制器、小幽灵与核心战斗手感（`src/entities/player/`）
- 跑、二段跳、变高跳、蹬墙滑/蹬墙跳、土狼时间、跳跃缓冲、`下+跳` 下穿单向平台、空中纸伞滑翔。
- **化蝶闪避**：穿怪无敌帧（`0.28s`）、强行取消攻击后摇、生成随皮肤变色的残影与像素蝴蝶粒子；彼岸蝶舞期间穿怪挂「血梅香」并爆火伤。
- **护摩之杖三连 + 空中赤炎落枪** + **往生纸伞完美招架弹反**（反弹弹幕 `2.5x` 伤害 / 眩晕近战 `1.4s` + 子弹时间 + 冲击波 + `+20%` 大招充能 + 重置 CD + 下一次攻击必暴）。
- **E 彼岸蝶舞**（点亮角色强赤炎动态点光、极简飘字气泡“蝶火燎原！”）与 **Q 安神秘法**（巨型像素小幽灵横扫清屏回血、极简气泡“一路走好～”）。

#### 5. 无妄坡·练功庭院场景 + 试手敌人（`src/world/training_courtyard.tscn`）
- 作为 M1 默认主场景：多层青石地面、单向木台、左右实心石墙（实测撞墙眩晕与蹬墙跳）、多层暗黛青竹林视差背景、摇曳红灯笼 `PointLight2D`、飘落红梅与漂浮鬼火、`CanvasModulate` + `WorldEnvironment` HDR Glow。
- 3 个试手目标：**练功木桩**（显示连击/单次伤害/DPS/血梅香层数）、**巡夜阴兵**（带金 `!` 预警突进斩）、**幽冥灯灵**（发可弹反追踪鬼火）。
- 练功房便捷调试键：`R` 重置血量与敌人、`H` 压血至 45% 测「血之灶火」、`G` 补满大招、`C` 一键切换装束（实时验证「往生堂堂主」↔「宿雪桃红」调色板换装并持久化到存档）、`F9` 开关手机触控覆盖层。

#### 6. 高清 HUD 与三端触控（`src/ui/`）
- 血条（红血 + 橙色 Rally 条 + 50% 血之灶火刻度线）、安神秘法大招环、双武器槽（护摩 + 纸伞）、E/闪避冷却槽、飘字伤害（普通/暴击金字/血梅香红字/招架/撞墙）、右上角当前装束标签与操作提示。
- `touch_controls.gd`：动态浮动左摇杆 + 右侧弧形技能按键 + Safe Area 避让 + 手机/平板双布局适配，`F9` 可在 PC 端直接点击拖动测试。

#### 7. 零依赖无头自动化测试（`tests/run_tests.gd`）
- 覆盖至少 30 项断言：`combat_math`、`frame_data`、`weapon_catalog`、`outfit_catalog`、`run_state`、彼岸蝶舞保底 1 HP、血梅香、血之灶火、安神秘法低血翻倍回血、橙血吸回、撞墙判定、**`save_manager` 局外与局内双存档读写/备份恢复/槽位隔离**、以及练功房核心实体实例化与弹反/伤害闭环。

---

### 完成后必须执行并汇报
```powershell
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --script "res://tests/run_tests.gd"
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --quit-after 180
```
汇报文件清单、核心手感参数与 48×48 胡桃调色板换装核对结果、双存档测试结果以及完整操作键位说明。
