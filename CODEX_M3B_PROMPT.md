# 《烬火长歌》M3B 开发提示词

**交给 Antigravity 执行 · 基线 M3.5.3 · 工程 `D:\code\embersong` · Godot 4.8 Standard**

请直接在当前工作区完成 M3B 的代码、资源、自动化测试、真实输入回放、实机图、通关录像和试玩说明。先复现并修好第 2 节两处遗留问题，再完成本轮功能。完成后保留工作区，交给用户试玩与 Codex 独立复审。**本轮不提交、不推送，不启动 M4、第二关、新武器库或新一轮胡桃模型烘焙。**

玩家应能从空槽开始，进入往生堂前厅，挑选起手武器和装束，选择劫数，穿过无妄坡，在无妄关领取符合条件的宝库奖励，亲手击败双阶段「无妄煞影」，带着魂晶、装束、成就和新难度回到前厅，再开下一局。阵亡也能结算返回。中途保存、关闭游戏、重新启动后可以继续这条流程。

**优先级**为存档安全与旧局可续、战斗与奖励完整、三端操作与视觉质量。各项都要交付。建议分批打通，每批运行对应验证，无需等我逐批批准。下文写明“建议”或“默认”的新增数值是开发起点，允许根据实测调优并写入交付说明。固定规格、旧版兼容与验收目标保持不变。

## 1. 开工前先确认现场

1. 完整阅读 `GAME_DESIGN_SPEC.md`，重点为 2.3–2.4、4、5、6、7 节。再读 `CODEX_M3_PROMPT.md`、`M3A_PLAYTEST.md`、`M3_5_PLAYTEST.md`、`M3_5_1_PLAYTEST.md`、`M3_5_2_PLAYTEST.md` 和 `CODEX_M3_5_2_FIX_PROMPT.md`。旧施工单的“暂不开 M3B”约束到上一轮结束。本轮以本文和在场 M3.5.3 功能为准。
2. 先记录 `git --no-optional-locks status --short --branch` 与 `git --no-optional-locks log -1 --oneline`。M3.5.3 修复快照为 `96fbb9f`，随后 `bd948e2` 同步 README。**在现有工作区继续**，核对这两次提交和之后的新改动。禁止通过 reset、clean、stash、检出旧版或覆盖用户改动来清空现场。不要执行 git add、commit 或 push。
3. 查阅 `src/world/embersong.gd`、`training_courtyard.gd`、`dungeon_builder.gd`、`dungeon_room.gd`，`src/core/` 下的 dungeon_generator、dungeon_run、run_state、combat_snapshot 和各目录表，`src/autoload/`，玩家、敌人、弹体、UI 与现有测试。先梳理标题、新局、继续、过门、结算、死亡、回标题各自的读写时机。
4. 本机 M3.5.3 独立复审包已解压。先读 `M353_CODEX_REVIEW.md`、`logs/geometry_extra.log`、`logs/ui_extra.log` 和 `scripts/extra_*.gd`，打开 `screens/review-ui-420.png`、`review-ui-540.png`。不要改复审包。若仅有 ZIP，解压到另一个临时目录。若路径不可用，按第 2 节复现并补齐项目测试，明确未运行的外部项。

~~~text
C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-353\M353-review
C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-353\M353-review.zip
~~~

5. 用第 10 节的隔离流程做修前基线。M3.5.3 已通过 **2,121/2,121**，测试末行仍写 M3.5.2，分组为 M1–M3A 1,552、M3.5 170、M3.5.1 223、M3.5.2/3 176。压测为 100,000 个种子、2,180,947 个房间与石板状态组合、1,408 个武器挂点及镜像核验。外部观察驱动运行成功也可能打印错误的游戏结果，必须看日志数值和截图。
6. 全程强类型 GDScript，纯计算放 `src/core/`，实体处理碰撞与动画，UI 负责显示与输入。手写场景、资源使用清晰 `res://` 路径，不编造 UID。保持 `mobile`、60 Hz、1280×720、`canvas_items + expand`、Nearest、像素吸附、法线与 HDR Glow。保留 14×28 玩家碰撞体、现有移动和战斗帧表、双槽武器与战术、18 遗物、三色卷轴、联动、重铸、破板、铁链、双金门和 F9。
7. **严禁访问 `tools/blender_assets/hutao_mmd/` 和任何 `*.blend`。** 不重烘、不改写 `assets/sprites/hutao/`、`assets/sprites/player_manifest.json`。保留 128×96 分层外部帧、可变尺寸清单、48×48 兜底和 8 槽换装。不得覆盖旧截图、录像、历史 JSON 样本。测试、渲染、录制与导出验证只使用隔离副本和合成存档，严禁读取、复制或清理玩家正式存档。

## 2. 两项 M3.5.3 遗留修复，随 M3B 一起交付

### 2.1 暗窖低梁和加厚地板的物理阻挡

这两类是**人工构造的地图**。现有正常模板并未发现同类死路。先写能失败的回归，再改生成器。

- 使用种子 `7726` 的 `r3`，每项从原始房间开始。破板 `[0]` 后从 `(432,319)` 落地向右走。仅在隔离地形实验中停用敌人 AI 和敌人碰撞，保留真实玩家、重力、静态体、单向平台和 `nearest()`。正常走到 x≈507 能取 x=508 的卷轴，受阻时止于 x≈457，横距约 51，超过 41 的互动阈值。
- 低梁反例用 `r.steps.append(Rect2i(464,240,24,80-h))`。逐项测剩余净高 h=26、27、28、29、30。修前 26 正确拒绝，27/28 验证通过但实际走不通，29/30 可以到达。修后 26–28 在该场景拒绝，29/30 保持可通行。按碰撞体、脚底、物理安全余量校准，保留原入口净宽、竖井净空和链条通道标准。
- 等效实体反例把右地面改成 `r.floor_segments[1] = Rect2i(488,240,456,16)`，追加 `r.floor_segments.append(Rect2i(464,240,24,80))`。同一实柱用 `steps` 或 `floor_segments` 表达都要拒绝，交换段顺序也要一致。检查有低梁但玩家能从足够高净空下通行的正例。
- 查 `dungeon_generator.gd` 的 `_solid_world_rects`、`_trim_surface_by_steps`、`safe_surfaces`、`_same_zone_clear`、`_edge_valid`、缓存键与诊断。现有地表切割只看 steps，`body_top` 有 1 像素偏移，未被切开的整段地表可能跳过连边检查。和 `dungeon_room.gd` 的 `_build_sunken_floor`、`_build_step` 共用或严格对齐真实 WORLD 几何。区分支撑面、头顶障碍和单向跳台，验证连续可达空间，不能只比较每个切片的独立高度。
- 同进程测正常 → 改图 → 恢复，房间和整图判定一致，失败输出 seed、room、broken、阻挡矩形或净空原因。保留全封口、分离窄缝、有效部分遮挡、断回程、未破板漏口、多暗窖互不放行。不得按种子或坐标硬编码，不改玩家碰撞、跳跃参数、互动距离或随机序列来绕过。正常种子再跑真实战斗下铁链与跳台两条回程。

### 2.2 重铸炉在 420×720 内部视口的顶栏叠字

- 固定 `7726 / r10`，持有 260 魂币，本次 85 魂币，沿用 `tests/m352_checks.gd` 与 `extra_render.gd` 的长词缀组合。在真正的 SubViewport 上复现。420 宽时顶栏约 x=54.5…365.5，“返回”约 x=325…357，基线相同。四个装备行本身已经排好。540 宽第一行实际间距 22 px，1280 宽 72 px。旧 `secondary.gd` 使用旧字号推算的 31/66 px 不能当验收依据。
- 改 `src/ui/field_menu.gd` 的 `_draw()`、`_back_rect()` 和共用布局计算。先预留完整返回点击区，再按实际字体、余额与价格宽度决定顶栏居中、缩短固定文案或分行。同步调整标题、说明、选项、页脚和点击区。金额和币种须可辨，禁止裁切、隐藏返回、透明遮盖或无限缩字。
- 在 420、500、540、760、1280 × 720 内部视口测量，另测实际 760×540 窗口、4∶3、20∶9、F9 和安全边距。逐行检查文字绘制范围、返回点击区、选项图标与文本，顶栏和返回之间留清晰间隔。保留能单行就单行、放不下才分行的策略。回归商店、卷轴、装备对比、暂停、据点新面板及奖励墙。
- 项目测试按真实渲染参数测量，另用 Vulkan 逐张看图。“返回”可单击和触摸，不能误买或重铸。旧 `_tap(at)` 默认是屏幕触摸，鼠标必须用 `_tap(at, false)` 或 InputEventMouseButton。保留二者并分别记录。补充修前修后同条件截图，更新本轮说明。`extra_render.gd` 按修前的居中方式计算顶栏。若修后改了锚点或分行，保留原观察结果，另外用真实新坐标、基线与实图核实，不为迎合旧公式限制布局。

## 3. 先把新局、旧局与结算连通

### 3.1 标题与流转

- 在既有 `src/world/embersong.tscn` 和 `embersong.gd` 中整合。空槽新开进入前厅。继续游戏按断点直达练功、地牢或 Boss 场景。保留原标题的继续、新开、练功、切槽，增加据点、设置与存档管理入口。已有有效局进入据点浏览不能清档，确认踏入新局前明确展示覆盖风险，取消或写失败后原局仍可续。不得因为仅换装、开面板、练功或看成就而开新局。
- 新规则从 `BOSS_GATE` 的 `finish` 点确认入场。保留进场前返回探索与双金门选择。首次到关计时、300 秒速通门、25 无伤连杀门、已领取回执及 S/A/B 评级沿用既有逻辑。`dungeon_builder.gd` 中 `_choice()` 的 `&"finish"` 分支当前直达 `_settle(true)`，新局去掉这条胜利捷径。同步改门文案、地图、HUD、提示和暂停摘要。
- 进入竞技场沿用同一 run_id 和 RunState，保留血量、橙血、血瓶、能量、CD、诅咒、装备、卷轴、遗物、词缀、七折券、计时和收益。按已有过房规则清理前房弹幕，切场不重复送满血、重置构筑或发奖励。胜负结算后可回前厅、回标题，下一局重新初始化局内状态。暂停保存退出和放弃本局要清楚区分。

### 3.2 存档、兼容与幂等

- 当前为 `schema_version=1`、`expedition_version=2`、`layout_version=3`。建议将新局规则和竞技场状态用新的远征版本或有明确兼容策略的规则版本标记，竞技场独立于原地图拓扑。不要仅为加 Boss 改 `Generator.CURRENT`。若提升版本，更新 `valid_data`、`restore`、`_valid_extras`、`_valid_visit`、`_future_schema`、备份恢复和旧版本分支。新数据要能被旧客户端识别为更高版本或安全拒写，说明升级和降级边界。
- 原练功档、M2、M3A、M3.5、M3.5.1–3 局内档可继续原地图与原过关规则。保留 `tests/fixtures/` 五份样本和历史 v2 地图兼容。旧局抵达旧终点正常结算，不能凭旧通关数伪造 Boss 击杀、无伤记录或高劫权限。旧永久档保留真实通关、统计、碑文、已有装备和装束。能由明确历史数据证明的累积解锁可补发一次。记录迁移映射及旧局二次存读结果。
- 布局 3 的 `extras.scrolls`、`reforge_count`、`weapon_synergies`、`gadget_synergies` 仍必填，种子仍用完整十进制字符串。严格校验各类装备适用的合法词缀、在途弹体及 `syn_wisp`。当前 `dungeon_run.gd` 写死两套装束、敌人计数 7 项、商店 sold 键与地图库存等约束要逐一处理。合法旧数据继续工作，新档损坏不可静默填默认值洗白。先完整校验，再改变运行中对象。
- 三槽 meta 和 run 沿用临时文件、原子替换、.bak、注入目录。任一层或备份为未来版本时整槽只读，损坏且无可用备份时也保护，不能从新入口绕过。测试四文件存在性和字节不变。损坏 meta 与有效 run 共存沿用“仅清坏层 → 保留或替换有效断点”。已结算残档按 `_is_settled_data` 与 `playable_run` 统一识别，标题预览不清档，进练功按 F 仍可另存。
- 把即时获得的成就、装束、武器、碑文与结算汇总分清。统一读取最新 meta 合并受影响字段，避免据点缓存、练功或旧局副本把新记录覆盖。击杀、弹反等累积进度只入账一次。用 run_id、稳定的事件或奖励标识、已入账计数等保证读档、重试、重复信号不重复发奖。永久解锁成功落盘后才提示，写入失败给出可重试路径。
- 结算统一经过 `SaveManager.settle` 或等价单一入口，先持久化可重试的结果，再将奖励明细、统计、最高劫数和 `settled_run` 回执原子写入同一份 meta，成功后清 run 及其备份。覆盖写入前失败、入账后未删档即退出、重复点击、跨进程恢复、返回标题再进练功。不能吞掉断点、重复加魂晶、重复计局或在失败时播放成功提示。

## 4. 核心体验 · 双阶段 Boss「无妄煞影」

建议 `src/entities/enemies/boss_wuwang.gd`、独立竞技场场景、纯数据招式表和阶段控制器。血量、伤害、架势、前摇、有效帧、恢复、冷却、位移、锁定时机集中配置。让玩家看清危险、做出选择、获得反击窗口。实战中要能用招架，也要能双武器无纸伞通关。

### 场地与视觉

- 沿用无妄坡最终美术，独立竞技场宽 **880 世界像素**，两侧有能实际站立和下穿的辅助高台。远景巨型血月、中景山门与破幡、近景青石裂纹和散落赤梅。暖灯笼与幽蓝刀焰照亮人物，法线方向、遮挡、接地阴影、朝向和相机边界一致。
- 原创残破鬼面重铠、太刀、暗红披风。待机、拔刀、滞空、落地、跪地、狂暴和消散均有独立轮廓与动作。按场景原生像素密度绘制，分开处理武器弧光、披风惯性、灰烬、法线和点光。禁止放大小怪、简单改色、拉伸单帧或用纯色矩形代替成品。画面中心始终能辨认胡桃的帽饰、双马尾、护摩枪尖和小幽灵。
- 底部暗金 Boss 血条、架势条、阶段标记和可处决提示避开玩家 HUD、触控区、字幕和伤害字。危险区必须在当前镜头内可读，远处冲锋允许边缘方向提示。金色叹号配短促金属声表示可弹，红色破印配低频起势声表示不可弹，不能只靠颜色区分。减少震屏后仍看得清招式。

### 招式与判定

| 阶段 | 行为 | 验收重点 |
|---|---|---|
| 一阶段，HP > 50% | 三连居合突刺 | 每段独立金色 `!`、锁向、命中 ID 和收刀。玩家在同一套中连续完美弹反 3 段，直接清空架势，Boss 跪地 **2.2 秒**，有效攻击全暴击。漏掉一段不能继承到下一套，反弹弹体不冒充近战段 |
| 一阶段 | 跃空扇形鬼火 | 起跳后发 5 枚间距可读的幽蓝弹。纸伞反射改变阵营、所有者和追踪目标，按现有 2.5 倍规则命中 Boss。一次碰撞只触发一次伤害和合法联动，保留横移和化蝶躲避空间 |
| 一阶段 | 蓄力破墙冲锋斩 | 红色不可弹预警，锁定后不瞬间追转。二段跳、上平台、化蝶穿越均有实际安全窗口，撞边停下并有硬直。不能越界、把玩家夹进墙或停在场外 |
| 首次 HP ≤ 50% | 血月转阶段 | 只触发一次。中止旧招、明确清理旧危险区，短暂无敌，环境平滑转猩红、冲击波、方向震屏与一句台词，恢复可控。测试恰好半血、大伤跨阈值、持续伤害、读档和同帧致死。死亡优先，不能复活或重复演出 |
| 二阶段 | 瞬移背刺斩 | 身后亮阵，固定目标点，**0.35 秒** 后金色 `!` 落斩，可回身弹反。若身后贴墙或是非法落点，选择可用替代位，不与玩家重叠出生。保留反应余量 |
| 二阶段 | 红梅地火柱阵 | 逐列预告地面范围、顺序与喷发方向，实际 hitbox 与预警一致，高台与地面有可达避难区。组合招不同时封死全部路径，禁止同个火柱每帧重复扣血 |
| 击杀 | 终结及奖励墙 | 触发一次 **0.5 秒慢动作**、径向冲击波、赤蝶散花与分层终结音效。取消余留伤害和输入穿透，显示评级、称号、用时、统计、魂晶构成、新装束、成就与下次劫数，按确认后回前厅 |

- 以 60 Hz 验算 0.35 秒与 2.2 秒的有效游戏时长，连弹节奏要容纳纸伞动作恢复、顿帧与慢镜。完美弹反仍给 20% 充能、重置 CD 并让下次攻击必暴。普通敌人 1.4 秒通用弹反眩晕不能打断 Boss 的三连。Boss 平时可削韧，明确架势回复、破防结束和防无限硬控规则。仅让控制抗性作用于相应控制，不应令镰刀、背刺或联动构筑失效。
- `player_controller.gd`、`tactics.gd`、投射物和战斗快照多处使用 `training_enemy.gd` 的 Enemy 类型与索引。用真实可受击接口接入，测试五主武器、纸伞、三战术、E 穿身挂梅、Q、DoT、反弹、寒霜、冥油、重铸和削韧。不要把 Boss 塞进普通敌人七项计数导致越界，也不要复用石魁击杀逻辑额外掉宝匣。
- 统一通过 `HitstopManager`、`PlayClock`、`GameEvents` 和 `SfxSynth` 管理慢镜、震屏、冲击波、音效。测试终结与弹反慢镜重叠、暂停、切场、重试、读档，最终时间倍率可靠恢复 1.0。无头音频降级继续有效。
- **Boss 中途可续玩。** 进入前和场景建立后保存安全断点，支持战中主动保存及应用挂起。记录阶段、当前与最大血量、架势与破防剩余、招式段与计时、锁定点、朝向、技能冷却、随机状态、弹幕与阵列、伤害去重、转阶段标识、受击与无伤资格。保留同一玩家状态与已消耗资源。冷启动后招式不能重抽、回满血、丢预警、重复命中或重置无伤。过场若使用安全恢复点，明确边界并验证不获利。胜负同帧只能产生一个终局结果。
- 交付招式帧表和 0 劫两条通关记录，至少展示一次完整三连弹反破防，一次无纸伞躲过两阶段杀招。记录武器、构筑、Boss HP、耗时、所受伤害和破防次数，用实战调整数值。证明普通构筑有反击窗口，高成长构筑也值得追求。

## 5. 往生堂前厅、魂炉和 0～2 劫

`src/world/wangsheng_hub.tscn` 为可走动的安全场景。灯火由门外冷蓝渐入厅内暖红，木梁、梅枝、牌匾、陈列兵器与远处山门分层。六处站点有不同造型、近身高亮、操作提示和返回路径。可跑跳试招，离开清理临时状态，不能刷战斗收益、扣正式局血瓶或改变已有断点。玩家打开菜单后屏蔽底层攻击、互动和移动，关闭时清理残留按键。

| 站点 | 要求 |
|---|---|
| 兵器陈列架 | 展示 5 主手 + 1 纸伞的收藏、帧表摘要、射程和暴击条件。护摩和往生纸伞默认拥有。其余兵器建议在地牢实际确认装备后永久收藏，预览、取消、买不起都不解锁。允许合法双主武器、主武器搭伞，禁止双伞、空主手与非法重复。明确默认组合及选定起手，实际带入新局 |
| 妆奁衣柜 | `src/ui/wardrobe_panel.gd`，8 套装束可浏览，已拥有才能穿出前厅。明确预览、装备和取消，联动星火、跟班、头像、残影和粒子。未解锁给条件或线索 |
| 往生魂炉 | `src/ui/furnace_panel.gd`，显示当前级、下一级效果、消耗与余额。确认前不扣款，成功后以同一份 meta 原子写入余额与等级。失败可重试，满级、余额不足、连续确认与取消均安全 |
| 成就与碑文壁 | `src/ui/archive_panel.gd`，显性进度、隐藏剪影、奖励和三块碑文按槽独立。支持滚动、焦点、翻页、返回和空状态 |
| 无妄坡石门 | 选择已解锁劫数，显示敌人、奖励差异和起手配置，确认后生成地牢。只有本次出发消耗新局初始化，读档和过房不重复发放 |
| 练功庭院侧门 | 直达现有练功房并能原路返回。保留标题快捷入口、R/H/G/C/F/F9、旧版练功断点及地牢保护。受保护槽和活跃地牢槽提示实际可做的操作，不承诺能覆盖保存 |

### 魂炉永久成长

补齐 `meta_upgrades`。以下是效果边界，花费按实际每局魂晶收入设计，形成可查的等级、价格、总价表。说明首局可负担的升级与满级累计花费。读档冻结本局起手与经济规则，新买的出发升级从下一局生效。

- 梅花血瓶从 1 到 4 瓶，每瓶恢复 40% 最大生命。新局满瓶，跨房和续玩保持剩余数量。满血不消耗。
- 往生盘缠从 0 到 90 魂币，建议 0/30/60/90。遗财留存从 0% 到 40%，建议 0/10/20/30/40%。仅阵亡用当时余额折算魂晶，放弃与覆盖旧局不发放。说明取整和换算比，防止用起手币立即自杀无限赚取。
- 夜行市刷新券每局 0 到 2 次。库存按种子、商店与刷新序号独立确定，已售、余次、重铸次数、词缀和价格可恢复。`dungeon_run.gd` 的 `sold_<id>` 当前按原始 `shop_stock` 校验，需同步更新合法库存检查。刷新不重置重铸费用，不扰动地图、Boss 或战斗随机流。
- 护摩淬火让开局主武器有概率获得 +1，满级固定 +1。保证 `WeaponCatalog.valid_roll` 校验通过，只有合法主武器获得合法基础词缀，不强化纸伞，不因续玩重投。保留 `random_starting_weapon` 的旧字段兼容与已解锁随机起手能力，和淬火分开存。

### 难度循环与奖励

| 劫数 | 敌人最大生命与攻击相对 0 劫 | 额外规则 | 魂晶收益 |
|---|---|---|---|
| 0 劫 · 初入幽境 | 1.00 倍 | 保持 M3.5.3 地牢基准 | 1.00 倍 |
| 1 劫 · 赤蝶燃夜 | 1.25 倍 | 精英附可辨认、可应对且会实际触发的词缀 | 1.40 倍 |
| 2 劫 · 无妄业火 | 1.50 倍 | 双精英挑战，保持词缀与可通行站位 | 1.85 倍 |

- 仅通关当前已解锁最高劫数才推进一级，上限 2。重复刷 0 劫不能解锁 2 劫。UI 和实际启动入口都拒绝越级。明确 Boss 与各类攻击的缩放覆盖，避免弹幕反射、DoT、恢复时二次乘算。双精英要能独立记录血量、掉落、死亡和宝匣归属，明确一局奖励规则。旧 `Visit.drop_x` 仅有一个位置，不能让第二只覆盖第一只。验证杀一只中途退出再续，及两只同帧死亡。
- 沿用 `DungeonRun.rating()` 的双门全达成 S、单达成 A、均未达成 B。单独显示 Boss 无伤、破防等表现，给出专属称号及优先级。魂晶账单列基础、精英、挑战门、Boss、劫数加成、遗财留存、最终入库和前后余额。现有 `state.crystals` 已含精英和宝库收益，不能再次相加。给出一套可复算的取整公式与胜负示例，劫数加成每局只应用一次，遗财和一次性奖励分列。

## 6. 胡桃八套装束

延续玩家现有胡桃原画与分层像素资源。`src/core/outfit_catalog.gd` 建立可枚举的 8 套目录、严格 ID 查询和兼容回退。八个语义槽与八套装束分别校验。每套包含独立调色板、残影、粒子、小幽灵领结、头像表现、解锁条件和试穿规则。使用现有 palette shader、阴影层次与受击闪白，保持眼睛、脸部和固定色区可辨。衣柜用真实角色帧展示待机、跑动或挥枪，装备后据点、地牢、Boss、练功、头像和续玩画面一致。

| 固定 ID | 装束与视觉重点 | 永久获得 |
|---|---|---|
| `wangsheng_director` | 往生堂堂主 · 黑红金边、朱砂赤蝶 | 默认拥有 |
| `snow_plum` | 宿雪桃红 · 素雪白金、绯红寒梅 | 首通无妄坡。练功房仍可提前试穿 |
| `nether_wisp` | 幽冥青焰 · 黛青、幽蓝鬼火 | 弹反宗师 |
| `lantern_gilded` | 海灯鎏金 · 玄墨、暖金灯辉 | 首次实际进入海灯密室，发现暗门不算 |
| `crimson_eclipse` | 血月赤蝶 · 血黑、猩红熔焰 | 击败无妄煞影 |
| `plum_shrine` | 绯樱巫女 · 赤白、粉金落梅 | 集齐三块碑文 |
| `cozy_pajamas` | 堂主摸鱼装 · 暖茶、睡帽小幽灵 | 前厅摸鱼彩蛋 |
| `reindeer_bell` | 冬夜铃鹿 · 暖红金铃、雪花赤焰 | 刀尖上的堂主 |

- 旧版练功 C 会持久化 `equipped_outfit=snow_plum`，已有测试依赖该偏好。保留健康槽的练功偏好、受保护槽的临时试穿、旧 run 的原外观。分开处理练功偏好、正式出战选择、`unlocked_outfits` 所有权。未永久解锁的试穿不可带进新局，试穿不能挤掉合法正式选择。`get_outfit` 的默认回退不能用于放过损坏的新局 ID。
- 首次新规则通关可同时解锁宿雪桃红、血月赤蝶及其他满足条件的奖励，使用队列完整呈现。重读、换槽、结算重试不重发。验证 8 套 × 双朝向 × 分层/兜底，核对 8 色中间色、帽饰、固定色、闪白、残影、粒子与跟班领结。保留外部原色绕过、清单热换和武器挂点。

## 7. 18 项成就与收集

实现 `src/core/achievement_catalog.gd`、事件判定与持久化服务、`src/ui/achievement_toast.gd`。**严格 10 项显性 + 8 项隐藏**。每项有稳定 ID、名称、说明、当前值、目标、时间戳、解锁条件和奖励，保留已有 `first_parry` 键。隐藏项解锁前只显示剪影和俏皮线索。成就横幅和提示音排队，不能挡金色预警或抢输入。

| 显性成就 | 可复验条件 |
|---|---|
| 初握护摩 | 正式获得并实际装备护摩，不能仅因标题预览就弹出 |
| 首次完美弹反 | 首次成功判定，继承练功已有 first_parry 及时间戳 |
| 首次引爆血梅香 | 引爆符确实消耗至少一层，空放或自然跳伤不算 |
| 突破精英赤面石魁 | 真正击败石魁，开箱或重建已死敌人不算 |
| 征服诅咒宝箱 | 接下诅咒并成功消除，开箱时不提前颁发 |
| 无妄坡破局者 | 首通无妄坡，保留可证明的历史通关 |
| 全武器收藏家 | 收齐 5 主手和纸伞，按唯一 ID 集合判断 |
| 百鬼夜行斩 | 当前槽累计 100 次有效击杀 |
| 弹反宗师 | 当前槽累计 30 次完美弹反，解锁幽冥青焰 |
| 初尝业火 | 1 劫真正通关，选择难度时不触发 |

| 隐藏成就 | 可复验条件与奖励 |
|---|---|
| 刀尖上的堂主 | 击败精英或 Boss 时自身 HP ≤ 15%，以击杀回血前快照判断。解锁冬夜铃鹿 |
| 往生堂金牌挡箭牌 | 单场连续 5 次完美弹反，空招架失误、受击或战斗结束重置，重复碰撞只算一次 |
| 第二碑半价！ | 七折券从未用变为已用、锁 1 HP 后 10 秒有效游戏时间内反杀。覆盖暂停、存读与超过 10 秒负例 |
| 墙角有鬼 | 单局实际触发 10 次有效撞墙眩晕，单纯贴墙或击退不算 |
| 绝境安神 | HP ≤ 50% 时施放一次 Q，实际命中至少 4 个不同敌人。使用施放前血量，同一目标多段不重复 |
| 大丘丘病了… | 同槽集齐 `moon_ferry`、`bamboo_guest`、`sea_lights`，跨局去重。解锁绯樱巫女 |
| 别看我，在摸鱼 | 前厅可控且静止 25 秒，触发胡桃和小幽灵的短互动，解锁堂主摸鱼装。菜单、暂停、切后台不累计，移动或出招重置 |
| 零伤赤蝶 | 从 Boss 入场至击杀未受到敌方或场地有效伤害。E 自扣不算，七折券救命算受击，回血不能抹掉记录。授予永久金色称号。与无伤连杀金门分开 |

- 检查 `GameEvents` 现有信号携带的信息量。补足来源、run_id、房间、目标、攻击实例、受击类型、时点血量或等价上下文。参考 `tactics.detonate`、`begin_ultimate`、`confirm_enemy_defeat`、`RunState.on_kill`、`_try_wall_slam`、`_poem` 的真实调用顺序。同一击杀的场景信号和全局信号不能算两次。
- 区分单场、单局、跨局、据点与练功。保留练功已支持的弹反、击杀统计和首弹成就，明确哪些新条件只在正式战斗生效。说明纸人全额抵挡、暂停与同帧事件口径。必须保存进行中的连弹、撞墙计数、七折券倒计时和 Boss 无伤资格。每项至少有正例、接近条件的负例和重复事件验证。旧档已有成就不重播，切槽时清空旧提示队列。

## 8. 设置、存档管理与可导出工程

1. 增加 `src/ui/settings_panel.gd`，从标题和暂停可进入，设置持久化到 `user://settings.cfg`，与三个玩家槽独立。主音量、音效音量、震屏 0%–100%、战中气泡、触控自动/常开/关闭、按钮缩放 80%–130%、透明度、手机紧凑/平板宽屏和 FPS 显示均须即时生效、重启保留、可恢复默认。损坏配置回退，异常值限幅，设置写失败给出提示。F9 预览与 B 气泡快捷键分别明确临时或持久语义，不能出现设置和实际相反。
2. `src/ui/save_slot_menu.gd` 展示 1/2/3 槽，列出通关次数、最高劫数、装束 X/8、成就 X/18、魂晶、断点地点或状态。预览只读。实现带槽号、进度损失提示和两步确认的整槽删除，默认取消，返回键可退出。仅清指定槽的已知文件与备份，不递归删目录，不删设置或其他槽。未来版锁定，损坏层走单独恢复流程。测试只用新临时目录。
3. 操作统一经过现有输入层，键鼠、手柄焦点与图标、触控拖动和点击都能独立完成从标题到再出发。返回、确认、翻页、滑块和长列表可达，切设备、切页、暂停、丢焦点要释放摇杆、按住状态和战斗缓冲。Safe Area 避让，视觉按钮与触摸热区同步缩放，战斗中同时跑跳和施法可用。
4. 新建 `export_presets.cfg`，包含 `Windows Desktop`、`Android` 两个 Godot 4.8 可识别预设。Android 使用传感器横屏（`sensor_landscape`，按当前编辑器实际设置项配置）、沉浸式全屏和 `arm64-v8a`。保留 iOS 与其他桌面平台的可移植输入和渲染，说明真机和签名边界。保证运行期按路径加载的 JSON、分层贴图、法线、字体、shader 和音效能随包读取，排除模型、脚本测试、截图、录像、文档、验收用 override.cfg、私钥和凭据。不得把测试的自定义存档目录打入成品。
5. 仅在独立干净的导出副本验证预设，输出到工作区外。现有工具链和模板齐全则做调试导出、启动和外部帧加载核验。若模板、SDK、签名或真机缺失，列出实际完成层级、缺项与最短复测步骤，继续其余验证。预设已生成、成功打包、包体已启动和真机已玩通必须分别报告。无需联网安装、发布商店或提交安装包。

## 9. 回归测试与真实游玩证据

- 将 M3B 分组接入 `tests/run_tests.gd`，更新版本标签、旧分组下限和新分组缺失守卫。保留旧 2,121 项的覆盖和强度，新增至少 **120 项有效断言**，总数至少 **2,241**。按实际运行输出统计，不能写死成功数。第 2 节的几何和 UI 边界也要进入项目内回归。原测试确实依赖旧流程的，保留历史场景验证，另测新流程，提交逐项映射。
- 重点排查 `tests/expedition_checks.gd`、`m3a_field_checks.gd`、`dungeon_preview.gd`、`m3a_preview.gd`、`record_night.gd` 和旧标题回放对“点新开直接进入 r0、穿门就胜利”的假设。旧规则用真实历史版本或样本驱动。当前默认新局必须走据点与 Boss，不能检测测试进程并跳过功能。`tests/scene_checks.gd` 的练功 C 偏好、原存档保护及旧样本内容保留。
- 新增纯逻辑、场景交互、存档故障、图形和输入回放测试。建议执行清单如下。不可用一条遍历目录成功代替各项行为。

| 组别 | 至少要证明的结果 |
|---|---|
| 存档与经济 | 三槽隔离、旧局跨进程读两次、损坏且无可用备份及未来版四文件保护、结算断电、购买写失败、重复确认、换槽后状态隔离、实按 F 后在任何第二次保存调用前读取文件 |
| 据点与成长 | 六站都能到达、退出和重入。空槽、已有断点、超支、满级、刷新后存读、死亡留存与自杀防刷、新局实际起手、解锁后跨进程重启 |
| Boss 与难度 | 每招可见预警、伤害与反制，2 连和 3 连分界，破防结束，无纸伞路线，半血与死亡竞态，反弹、E/Q、DOT、慢镜退出、死亡重试、三档奖励、双精英独立状态、越级拦截 |
| 续玩 | 相互独立的进程写入和读取无妄关、三连第二段、反射弹在途、转阶段、火柱预警、终结结算中断等断点。对比下一段输入回放的 HP、阶段、被命中次数、奖励与无伤资格，检查重读后不能刷奖励 |
| 收藏与交互 | 8 套装束、18 项成就含正反例。测血量 15% 和略高、目标数 3/4、连续弹反 4/5、七折券 10 秒内外、摸鱼 25 秒前后。覆盖键盘、鼠标、模拟手柄、触控、设置、删除确认与取消 |
| 视觉与地图 | 第 2 节全部负例和恢复正例、10 万种子、两条暗窖回程、历史两条回放、5 种内部宽度、超宽和平板、F9、8 套实机换装、Boss 两阶段和结算画面 |

### 新增交付驱动

1. 按现有 `tests/record_m351.gd` 的方式提供 `tests/record_m3b.tscn` 和强类型驱动。默认用固定种子 7726 从隔离空槽真实操作，进入前厅、选装备、出发、过地牢、进关、打赢 Boss、领奖、回前厅再开 1 劫，输出关键帧时间线、结算前后数据和明确完成标记。另支持 `--no-umbrella` 无伞路线和 `--boss-demo` 录制模式。录制可从默认路线真实导出的入场前断点开始，说明来源，避免输出超长 AVI。
2. 演示要通过正常按键、手柄或触控事件操作。不得瞬移、改血、跳过 AI、注入胜利、强制触发成就或用调试按钮作通关证据。单测和专项截图可构造状态，单独标注。脚本失败、超时、未到终点时退出非零。提供至少一种新局失败后重开的实际输入验证。
3. 把 M3B 预览接入 `tests/render_art.gd`，保留既有验收。至少展示前厅、兵器架、魂炉、8 套同姿势对照与衣柜、成就/碑文、三槽与设置、Boss 一阶段和二阶段、三连破防、胜负结算、超宽 F9 触控。画面出现正确的主角、招式和 UI 后再截取。逐张查看字形、遮挡、动态光和脚底。保留旧图，选取新证据放 `docs/showcase/m3b/` 或独立交付目录。
4. 提供可以直接播放的真实 Boss 战录像，至少包含进场、两个阶段、终结、奖励和回到前厅。检查文件有非零时长和连续画面，核对关键时间点。优先提供 MP4，保留可用原始格式作为兜底。回放日志与截图无法代替视频。大型中间文件不放进工程。

## 10. 隔离验收命令

在独立 PowerShell 进程执行。以下脚本修前跑一次，`$finalPass` 设为 `$false`。修后改 `$true`，从最终工作区重新建全新副本。若原始复审包不可用，先按第 1 节重建等效项目测试，换用可用的隔离目录检查脚本，独立记录哪些外部项未跑。不要在正式目录直接打开游戏验证。新增运行依赖放在标准项目目录下，确需新增其他目录则先明确纳入副本。

~~~powershell
$ErrorActionPreference = 'Stop'
$finalPass = $false
$source = 'D:\code\embersong'
$godot = 'D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe'
$review = 'C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-353\M353-review'
$base = Join-Path ([IO.Path]::GetTempPath()) ('embersong-m3b-' + [guid]::NewGuid().ToString('N'))
$copy = Join-Path $base 'project'
$logs = Join-Path $base 'logs'
$env:APPDATA = Join-Path $base 'appdata'
$env:TEMP = Join-Path $base 'temp'
$env:TMP = $env:TEMP
$env:EMBERSONG_PREVIEW_OUT = Join-Path $base 'preview'
New-Item -ItemType Directory -Path $base,$copy,$logs,$env:APPDATA,$env:TEMP,$env:EMBERSONG_PREVIEW_OUT | Out-Null
Write-Output "独立验收目录 $base"
foreach ($name in 'project.godot','src','tests','assets') {
    Copy-Item -LiteralPath (Join-Path $source $name) -Destination $copy -Recurse
}
Get-ChildItem -LiteralPath (Join-Path $review 'scripts') -File | Copy-Item -Destination $copy
Set-Content -LiteralPath "$copy\override.cfg" -Encoding Ascii -Value @('[application]','config/use_custom_user_dir=true','config/custom_user_dir_name="EmbersongCodex351Review-01a2c02a"')

function Invoke-EmbersongM3BCheck {
    param([string]$Label, [string[]]$GodotArgs)
    $log = Join-Path $logs "$Label.log"
    & $godot --path $copy --log-file $log @GodotArgs
    $code = $LASTEXITCODE
    Add-Content -LiteralPath "$logs\exit-codes.txt" -Value "$Label $code"
    if ($code -ne 0) { throw "$Label 退出码 $code，请检查 $log" }
    if (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|ERROR:|WARNING:|^FAIL |leaked|leaks|FATAL:' -Quiet) {
        throw "$Label 日志含错误、警告或泄漏，请检查 $log"
    }
}

Invoke-EmbersongM3BCheck 'verify_dir' @('--headless','--script','res://check_dir.gd')
$paths = (Get-Content -LiteralPath "$logs\verify_dir.log" -Raw).Replace('\','/')
if (-not $paths.Contains($env:APPDATA.Replace('\','/')) -or -not $paths.Contains($env:TEMP.Replace('\','/'))) {
    throw '用户数据与临时目录尚未隔离'
}
$sim = @('--headless','--fixed-fps','60')
$gpu = @('--resolution','1280x720')
$r3 = "--from=$copy\tests\fixtures\m351_r3_entry.json"
$shop = "--from=$copy\tests\fixtures\m351_shop_entry.json"
Invoke-EmbersongM3BCheck 'settlement' ($sim + @('--script','res://settlement_entry.gd','--quit-after','600'))
Invoke-EmbersongM3BCheck 'additional' ($sim + @('--script','res://probe_entry.gd','--quit-after','1300'))
Invoke-EmbersongM3BCheck 'tight_ui' ($gpu + @('--script','res://probe_entry.gd','--quit-after','150','--','--ui-only'))
Invoke-EmbersongM3BCheck 'geometry_extra' ($sim + @('--script','res://extra_geometry_entry.gd','--quit-after','1800'))
Invoke-EmbersongM3BCheck 'ui_extra' ($gpu + @('--script','res://extra_render_entry.gd','--quit-after','180'))
Invoke-EmbersongM3BCheck 'edge_cases' @('--headless','--script','res://independent.gd')
Invoke-EmbersongM3BCheck 'cold_export' ($sim + @('res://cold_export.tscn','--','--movie-timing',$r3))
$cold = Join-Path $env:TEMP 'review-cold-crypt.json'
if (-not (Test-Path -LiteralPath $cold -PathType Leaf)) { throw '未导出独立进程续玩样本' }
Invoke-EmbersongM3BCheck 'cold_read' ($sim + @('res://cold_read.tscn','--','--movie-timing',"--from=$cold"))
Invoke-EmbersongM3BCheck 'stairs' ($sim + @('res://stairs.tscn','--','--movie-timing',"--from=$cold"))
Invoke-EmbersongM3BCheck 'cold_variants' @('--headless','--script','res://followup_entry.gd')
Invoke-EmbersongM3BCheck 'run_tests' @('--headless','--script','res://tests/run_tests.gd')
Invoke-EmbersongM3BCheck 'smoke' @('--headless','--quit-after','180')
if ($finalPass) {
    Invoke-EmbersongM3BCheck 'stress' @('--headless','--script','res://tests/m2_stress.gd')
    Invoke-EmbersongM3BCheck 'vulkan' ($gpu + @('--script','res://tests/render_art.gd'))
    Invoke-EmbersongM3BCheck 'route' ($sim + @('res://tests/record_m351.tscn','--','--movie-timing',$r3))
    Invoke-EmbersongM3BCheck 'reforge' ($sim + @('res://tests/record_m351.tscn','--','--movie-timing','--reforge-demo',$shop))
    $newScene = 'res://tests/record_m3b.tscn'
    Invoke-EmbersongM3BCheck 'full_m3b' ($sim + @($newScene,'--','--movie-timing'))
    Invoke-EmbersongM3BCheck 'dual_m3b' ($sim + @($newScene,'--','--movie-timing','--no-umbrella'))
    $movie = Join-Path $base 'm3b-boss.avi'
    Invoke-EmbersongM3BCheck 'boss_movie' ($gpu + @('--write-movie',$movie,'--fixed-fps','60','--disable-vsync',$newScene,'--','--boss-demo'))
    if (-not (Test-Path -LiteralPath $movie -PathType Leaf) -or (Get-Item -LiteralPath $movie).Length -le 0) {
        throw 'Boss 战录像未生成'
    }
}
Get-Content -LiteralPath "$logs\exit-codes.txt"
~~~

- 上述 `override.cfg` 的名字由已有 `check_dir.gd` 识别。实际用户目录必须落在本次唯一的 APPDATA 中。新设置服务也应可在测试启动时注入独立路径，不能先读正式 settings.cfg 再切换。不要将该 override.cfg 写回原工程。
- 修前保留第 2 节的失败数值与实图。修后核验 `clear27/clear28/floor_ext` 拒绝、`clear29/clear30/base` 通过、420 顶栏安全、两组 `violations=0`、结算中断 F 写入和冷启动跳台返回。查看 `SAVE CHECKS FINISHED`、`EXTRA CHECKS FINISHED`、`PHYSICS 353 COMPLETE`、`UI 353 COMPLETE`、`showcase_complete`、`reforge_demo_complete` 以及新的回放完成标记，避免 `--quit-after` 提前退出被误报为成功。
- 保持复审包源文件原样。若接口变化导致某个独立驱动不能执行，记录具体原因，优先保留合理兼容接口。必要时另写独立适配驱动并对照等价断言，原驱动失败不得报成通过。补充运行 Boss 跨进程、故障注入、死亡再开、导出与各分辨率检查，给出新增命令。不要通过禁用错误、删除旧断言、跳过实际渲染、修改历史样本或改写成功日志交差。

## 11. 最终交付给用户与 Codex

1. 提供 `M3B_PLAYTEST.md` 和更新后的 `README.md`。写清从零起步、选择起手、如何进 Boss 房、两阶段应对、三端完整键位、解锁、魂炉价格和公式、存档兼容、设置、隔离复现、导出步骤。隐藏答案放折叠区，避免普通试玩被剧透。
2. 给出新增与修改文件清单，标明哪些是开工前已有未提交改动。按功能列出落点、可复现步骤、实际结果、对应测试和证据。完整提供日志、失败修正记录、修前修后截图、通关视频及时间点、两条输入回放、跨进程存读样例、成绩和奖励入账对照表。所有交付路径应可直接打开。
3. 单列旧测试保留与迁移映射、项目新旧分组实测数、10 万种子与挂点结果、各设备及导出现状、未验证项、已知风险和本轮自定参数。生成与验证结论分开写。确认没有访问受保护原始模型、没有接触正式存档、没有改写历史样本、没有提交或推送。
4. 做完这版就停，等用户试玩和 Codex 独立复审。不得自动创建发布版本或开始新里程碑。
