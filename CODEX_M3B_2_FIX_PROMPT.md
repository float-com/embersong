# 《烬火长歌》M3B.2 修复提示词

**交给 Antigravity 执行。工程为 `D:\code\embersong`，基线是当前 M3B.1 工作区。**

请在现有工作区直接完成以下五项修复、自动化回归、图形复验和交付说明。先复现，再改代码，每项给出可重复的修前与修后证据。先处理第 1、3 节共同涉及的终局存档，再处理交易与界面。全部完成后保留现场，交给用户试玩和 Codex 独立复审。**不提交、不推送、不开 M4。**

| 编号 | 优先级 | 玩家应该得到的结果 | 必交证据 |
| --- | --- | --- | --- |
| 1 | P0 | 幽灵弹二次落地和折扇末帧击杀后，即使在演出期间退出，重启也能正确结算一次 | 三槽写入、独立进程补结、再次启动与故障重试 |
| 2 | P1 | 商店收录失败后的“返回”只返回，不扣钱、不换武器 | 两种恢复时序的真实点击和交易前后存读对照 |
| 3 | P0 | 满血战中档带错误战败标记时，保住健康备份，不自动判负清档 | 合法与矛盾状态表、主备回退、四文件保护验证 |
| 4 | P1 | Boss HUD 上的武器、操作、冷却与实际两槽一致，无伞时不再提示弹反 | 双主、默认和换手后的键鼠、手柄与触控证据 |
| 5 | P2 | 练功庭院中按 B 不改变 F9 临时预览，真正改变触控模式时仍即时生效 | 开关双向、重启、跨场景与触控输入检查 |

## 0. 开工前核对和保护现场

1. 先读 `M3B_PLAYTEST.md`、`CODEX_M3B_PROMPT.md` 第 3、4、8、9、10 节及下列复审包的 `M3B1_CODEX_REVIEW.md`、`Recheck.ps1`、`checks/recheck-run.txt`。按各节阅读相应驱动、原始日志和截图。本文行号以复审时代码为准，若有偏移按函数定位。
2. 复审时 HEAD 为 `0f63c08`，M3B.1 是其上的未提交改动，含未跟踪的 `docs/showcase/m3b/m3b-defeat.png`。从当前工作区继续。记录实际 HEAD、改动与未跟踪文件，区分既有改动和本轮差异。不要 reset、clean、stash、覆盖检出、git add、commit 或 push。保留用户及其他开发者的工作。
3. 仅改这五项直接相关的实现、测试、试玩说明和必要的新证据。不调整攻击帧表、伤害、射程、Boss 行为、判定半径、战利品价格或经济公式来绕过反例。不重做美术，不新增玩法、武器、皮肤或地图。保持 Godot 4.8 Standard、mobile 渲染器、60 Hz 物理、强类型 GDScript 和现有输入映射。手写资源使用 `res://`，不伪造 UID。
4. 保留 128×96 分层胡桃、48×48 兜底、八槽调色板与闪白、现有三槽双层存档和旧局兼容。不要改 `assets/sprites/hutao/`、`assets/sprites/player_manifest.json`、`tests/fixtures/`、历史截图录像或外部复审包。严禁访问 `tools/blender_assets/hutao_mmd/` 或任何 `*.blend`。
5. 所有运行、注错、恢复、截图和录制均限工程外的新副本。启动 Godot 前设置独立 APPDATA、TEMP、TMP、设置和截图输出路径，核实实际用户目录。不得读取、复制或写入玩家正式存档与正式设置。不得在正式工程放置 `override.cfg`。只用合成测试数据和既有测试样本。不要在主工程直接运行场景验证。

复审包已解压。若只有 ZIP，请解压到新的工程外目录，找到包含 `Recheck.ps1` 的那一层。

~~~text
C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-m3b1\M3B1-review
C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-m3b1\M3B1-review.zip
~~~

复审基线为项目 **2338/2338**，其中历史 2145 项，M3B 系列 193 项（53 + 66 + 74）。另有工程外 **9 项行为判定，4 过 5 失败**。外部失败中有两项属于第 1 节，另三项依次对应第 2、3、5 节。**第 4 节 HUD 必须另做图形验收。** 保留原始证据，不把外部失败数从项目通过数中扣除。

## 1. P0 · 修复末帧击杀后的胜利断点

### 1.1 复现与定位

读取 `scripts/impact_keys.gd`、`logs/keys_a.log`、`logs/keys_b.log`。固定种子 `7726`，0 劫，二阶段跪地 Boss 剩 1 HP，玩家 x=300、面朝右，双方 y≈239.99。先保存战中断点，再经 InputRouter 发送指定动作，保留物理步进与真实弹体碰撞。构造起点仅用于专项测试，禁止直接设置击杀成功标记来证明修复。

| 槽 | Boss x | 动作与命中条件 | M3B.1 结果 |
| --- | --- | --- | --- |
| 1 | 505 | `gadget_1` 幽灵弹，第二次落地时爆炸 | `bounces=2`，终局保存返回 `ERR_INVALID_PARAMETER` |
| 2 | 423 | `attack` 折扇首段，在去程最后一帧命中 | `age=0.300` 大于 `duration=0.296875`，同样写失败 |
| 3 | 385 | 同一把折扇较早命中，作为正对照 | `age=0.200`，已能正常写盘并补结 |

前两槽内存已胜利，但演出开始时磁盘仍为 1 HP，重启后 `ended=false paid=false clears=0`。仅在测试副本中去掉快照的 shots 就能通过校验。重点查以下调用顺序。

- `src/entities/projectiles/gadget_projectile.gd:114–117,145–152` 和 `src/entities/projectiles/fan_volley.gd:106–135` 在碰撞回调之后才释放或折返。Boss 的击杀信号在此之前同步发出。
- `src/world/boss_arena.gd` 的 `capture`、`_save_pending_outcome`、`_on_boss_killed`、`_on_player_defeated`、`_settle`、`_on_menu_choice`、`_ready` 和 `_resume_mid_boss_combat`。目前采集了正在结束的弹体，且未处理终局写入返回值。
- `src/core/combat_snapshot.gd:90–98` 的上限对可继续战斗的弹体是必要的。`src/core/dungeon_run.gd` 和 `src/autoload/save_manager.gd:251–337` 负责校验、回执与清理，和第 3 节一起处理。

### 1.2 修复要求

1. 区分可继续战斗的快照和只待结算的记录。胜负确定后冻结相应结果，保存合法、可恢复的稳定数据。建议仅在终局记录中排除已结束的弹体和无需恢复的瞬时动作，保留原本合法的战中保存行为。保留 `extras.boss.hp` 与 `combat.shots` 的可读结构，终局可以使用空弹体数组。恢复待结算记录时不要重新挂载攻击、复活 Boss、再跳伤或再扣资源。兼容修复前合法的 M3B.1 待结算档。
2. 记录须能重建同一局结果，包括 run_id、槽位归属、阶段、胜负、必要的玩家和 Boss 状态、受击与无伤资格、破防、收益、统计和解锁依据。沿用原版结算口径。不要把战中 `bounces` 上限改成 2、放宽 `age` 校验、夹值混过校验或在所有存档里清空弹体。不要仅靠延迟一帧等弹体消失，避免重开退出窗口。
3. 在正常存储条件下，胜负确定当帧先原子保存待结算记录，确认成功再走 1.15 秒击杀演出及后续结算。保留慢镜、暂停、挂起、同帧胜负只认一次、重复回调防重和 F6 预览只读。保留现有键位与时序。
4. 校验或落盘失败时保留旧断点与可重试的内存结果，冻结继续战斗，提示“终局尚未写入，退出可能丢失本次结果”。重试要优先补完失败的写入阶段。不要在未持久化时宣称已安全保存。区分终局记录写失败、meta 写失败、回执已写但清档失败。沿用 `SaveManager.settle` 的 run_id 防重，不能重复计局、奖励、成就、难度提升或删除其他局的存档。不得声称磁盘完全不可写时仍能保证强退零损失。

### 1.3 必测

- 进程 A 用三槽样本自然击杀，在演出内、挂起前、任何第二次保存前直接读盘。三槽均应保存成功，磁盘记录校验通过，`pending_settlement="victory"`、Boss HP=0、run_id 一致。模拟挂起并在演出未结束时退出。
- 进程 B 通过实际读档流程恢复三槽，均应 `ended=true paid=true clears=1`，回执一致、无可继续的旧战斗。另从标题“继续”验证一条真实恢复路径。再开进程 C 核对回执、余额、次数、解锁与断点清理，不重复发奖。读取前后对照，不以仅打印完成标记代替断言。
- 覆盖战败待结算、终局首次写失败后恢复存储并重试、入账后未清 run 即退出。保留正常在途折扇、炸弹、二劫 21 / 52.5 鬼火、玄冰碎盾及其他战中恢复回归。验证真正非法的战中弹体仍被拒。

## 2. P1 · 消除商店失败弹窗的误购

**复现。** 看 `scripts/flow_probe.gd` 和 `logs/flow.log` 的 SHOP 行。种子 `7726`，夜行市 `r10`，100 魂币，槽 1 护摩、槽 2 纸伞。从真实库存选择价格 35 的 `dragons_bane`，准备装入槽 2。仅在临时槽位中注入未来版 meta 标记使收录失败。原版第一次未扣款，但唯一按钮“返回”发出 `chosen(0)`，仍进入 `offer`。存储恢复后点击它会把余额变成 65、替换槽 1，并写入 `sold_dragons_bane`。

- 查 `src/world/dungeon_builder.gd` 的 `_shop`、`_offer_item`、`_choice`、`_claim`、`_resume`，尤其 745–767 行，及 `src/ui/field_menu.gd` 的 `_point` 和确认、取消分发，`src/autoload/achievement_service.gd` 的 `unlock_weapon`。修复状态与回调归属，不能只改按钮文案或全局改写选项 0。
- 失败后退出可购买状态，明确“返回”的去向。确认、取消、Esc、手柄返回、触屏和鼠标均不再执行原交易，清理残留选择与输入，避免同次按下穿透到下一层。未恢复写权限也能离开。若提供“重试购买”，必须与“返回”分开，保留原商品、属性、价格及目标槽，重新验证可购买条件。无需增加额外功能。
- 同一路径覆盖商店和免费兵器箱，保持首次失败不扣币、不换装、不标售、不核销、不永久解锁、无成功提示。取消不得变更旧武器等级和词缀，不能破坏未来版本保护。不要为了通过测试绕开 `save_meta`。

**独立跑两次。** 第一次在存储仍不可写时点返回，确认已离开错误框。第二次重新触发失败，在第一次点返回之前恢复可写，再点返回。两个分支都要确保真实点击发生。对比内存、永久档、局内档及重启恢复，余额 100、原双槽不变、没有新增 sold、收录或奖励。另测一次用户主动重新购买并明确选择槽 2，结果应为 65、槽 1 护摩不变、槽 2 为购买的武器、仅一次核销。用真实按钮坐标或输入事件覆盖连点与取消，不要仅调用 `_choice(0)`。原外部脚本在第一次返回已关闭弹窗后会跳过第二次点击，项目内必须补上独立的第二个分支。

## 3. P0 · 拒绝与生命状态矛盾的待结算档

**复现。** `scripts/flow_probe.gd` 的 `check_defeat` 和 `logs/flow.log` 的 SLOT 行。准备玩家 100 HP、Boss 720 HP、可正常继续的竞技场主档与健康备份。只将主档 `extras.pending_settlement` 改为 `"defeat"`。原版 `Run.valid_data`、`SaveManager.playable_run`、`Run.restore` 接受该组合，进场后玩家仍满血却已判负、产生回执，run 与 .bak 均被清掉。这是人工损坏测试，不应描述成正常玩家必然遇到的情况。

核对 `src/core/dungeon_run.gd` 的 `valid_data`、`_valid_extras`、`_valid_boss_snapshot`、`restore`，并沿 `src/autoload/save_manager.gd` 的预览、加载、备份恢复、`playable_run`、`settle`、`clear_run` 到 `src/world/embersong.gd` 和 `boss_arena.gd:91–102` 检查副作用。终局合法性应在选择主备档时已经确定。只在进入 Boss 场景后忽略错误标记会让损坏主档绕过备份。

**新局远征 v3 的最小状态约束**

| 场景 | pending_settlement | 玩家 HP | Boss 与恢复规则 |
| --- | --- | --- | --- |
| 普通地牢 | 空 | 大于 0 | 沿用合法地牢快照和原有阵亡结算流程，不从异常标记补结 Boss |
| 无妄关刚切入竞技场、尚未生成 Boss | 空 | 大于 0 | 仅原有合法首入状态允许空 Boss 记录、无战中快照、未击败 |
| 竞技场战中 | 空 | 大于 0 | 合法非空 Boss 快照，Boss HP 大于 0，未击败，按原时序继续 |
| 竞技场待胜利结算 | `victory` | 大于 0 | `boss_defeated=true`、Boss HP=0，恢复后只结算 |
| 竞技场待战败结算 | `defeat` | 等于 0 | `boss_defeated=false`、有效存活 Boss 快照，恢复后只结算 |

- 保留实际关卡、版本、房间、数值范围、弹体、招式、火柱和其他现有校验。拒绝未知枚举、错误类型、跨阶段矛盾与无效组合。兼容合法旧版本、未包含新字段的旧活动档和合法 M3B.1 终局记录。不要强制旧版地牢改走 Boss，也不要把损坏档填默认值洗成健康档。
- 先完整校验再改变运行对象。主坏备好时应从同一健康备份恢复原 run_id、HP、装备与进度，`pending_settlement` 为空，进入竞技场后 `ended=false`，仍可正常继续。无新回执、无奖励、无额外胜负次数，不能把坏主档轮换覆盖健康备份。标题和槽位只读预览不能先行结算或清档。
- 主备均坏或无可用备份时保护槽位，四文件中任一未来版本仍按原规则只读。对 `meta.json`、`meta.json.bak`、`run.json`、`run.json.bak` 记录存在性与内容哈希，证明被保护时没有读档副作用、自动覆盖或清档。保留现有用户明确选择后的恢复机制。
- 正例必须覆盖合法战败实际收到致死伤害、零血待结算写盘、独立进程恢复和单次结算，以及合法胜利、首入空快照和正常战中读档。验证同帧胜负只产生一个与现有优先级一致的结果。负例至少含上述满血战败、普通地牢伪战败、空 Boss 待结算、活 Boss 待胜利、未结算零血 Boss 和已知残缺火柱。

## 4. P1 · 让 Boss HUD 与双武器槽和真实输入同步

对比 `screens/dual-desktop.png`、`screens/dual-touch.png`、`logs/dual_hud.log`、`scripts/hud_probe.gd`。实际配装为 `[plum_fan, staff_of_homa]`，战术为 `[ghost_bomb, blossom_seal]`。右侧触控能显示折扇与护摩，底栏却仍是护摩与纸伞，键鼠提示还写“K 弹反”。无伞时 `begin_parry()` 返回 false 符合设计，修界面时不得赋予无伞弹反能力。

1. 查 `src/ui/hud.gd:349–366`、`src/world/boss_arena.gd:228–235` 及入场提示，参考 `src/ui/dungeon_hud.gd:290–327`、`src/ui/touch_controls.gd:187–225`、`src/entities/player/player_controller.gd` 的 `_use_slot_input` 和 `src/core/run_state.gd` 的 `swap_hands`。以运行中玩家的实际槽位、当前持用武器与设备为数据源。建议提取轻量共用绘制或显示数据，避免另维护一份武器表。勿把地牢地图、暂停区或地牢专用交互整体搬进竞技场。
2. 保留输入契约。第 1 槽为 `attack`（左键 / J），第 2 槽为 `parry`（右键 / K）。动作 ID 与该槽实际用途分开解析。只有 `Weapons.OFF_ID` 所在槽显示纸伞、弹反及纸伞 CD。双主两侧都是实际武器攻击。同步图标、名称、键位、冷却、当前持用提示和可用战术。保留化蝶、E、Q、暂停与断点入口。无伞入场不要引导玩家按 K 弹反三连，可提示闪避与削韧。
3. 验证护摩 + 伞、折扇 + 护摩、换手后的护摩 + 折扇以及伞在第 1 槽。用真实 X 换手和冷读后再次核对。按键鼠、模拟手柄、触控切换设备，测试实际两键的动作、伞冷却及战术冷却。双主应能继续通关，手柄图标与触控热区符合实际映射。通用 HUD 改动不得破坏前厅 F 站点互动、练功键位、地牢菜单、Boss 顶部血条与触屏暂停。
4. 新增项目断言验证显示数据与实际装备、动作对应。补拍 1280×720 键鼠和触控、1600×720 超宽触控，提供换手前后及手柄状态证据。逐张查看文字、遮挡、底栏与右侧触控一致性。原 `hud_probe_entry.gd` 只采图和打印状态，`DUAL HUD DONE` 本身不能判定画面正确。

## 5. P2 · 练功庭院保留 F9 临时触控预览

`logs/flow.log` 的 COURT 行显示 PC 自动模式下 `false → F9 true → B false`。`src/world/training_courtyard.gd:72–86,103–107` 收到任意 `settings_changed` 就重新应用默认可见性。参考 `boss_arena.gd`、`dungeon_builder.gd`、`wangsheng_hub.gd` 已有的模式变化检查。

- 在配置加载后正确初始化并记录实际 `touch_mode`。真正改变自动、常开、关闭模式时即时应用设置。B、音量、FPS 等无关设置不能冲掉 F9 临时状态。触控大小、布局、透明度的正常刷新仍须生效。保持 overlay、HUD 和输入热区一致，关闭时释放按住状态。
- F9 不落盘，不改变持久触控偏好。B 仍要实际切换气泡并按既有约定持久化。不得禁用 B、切断设置通知或强制常显来通过复测。
- 通过真实输入验证 PC 自动模式 `关 → F9 开 → B 仍开 → F9 关 → B 仍关`，同时断言气泡值确实改变。补测常开下临时隐藏、关闭下临时显示、切换真正模式、缩放与透明度更新、重新启动恢复持久设置。复查前厅、地牢和 Boss 环境，含触屏暂停与左右键调整设置。

## 6. 隔离命令与交付门槛

### 6.1 修前复现一次，修后从最终工作区再跑一次

在独立 PowerShell 会话执行。每次调用原包会建立新的隔离目录。保留控制台日志和输出的 `Isolated logs` 路径。修前预期最后抛出 `Business checks failed: 5`，核对失败名称与本版基线，不能把编译错误、路径异常或超时当作复现。若现场已变化，按实际结果记录，不要人为恢复缺陷。

~~~powershell
$ErrorActionPreference = 'Stop'
$source = 'D:\code\embersong'
$godot = 'D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe'
$review = 'C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-m3b1\M3B1-review'
$log = Join-Path ([IO.Path]::GetTempPath()) ('embersong-m3b2-' + [guid]::NewGuid().ToString('N') + '.txt')
Write-Output "本次专项输出 $log"
& (Join-Path $review 'Recheck.ps1') -Source $source -Godot $godot | Tee-Object -FilePath $log
~~~

修后原包应出现 **9 PASS、0 FAIL**。分别核验 F6 四文件只读、碎盾、普通击杀补结、三槽弹体击杀补结、商店返回不交易、拒绝矛盾战败并恢复、练功 B 保留触控。检查每一行真实数值与每个进程完成标志。`attack_probe` 专门注入不可创建目录，只有该驱动预期的 `inaccessible/no_directory` 错误可单列说明，其余异常不能全局过滤。不要修改原包、硬编码结果或根据测试进程切换行为。

### 6.2 另跑图形验证

下列命令单独建立图形副本，适合修前、修后分别运行。使用独立 PowerShell 会话执行，结束后关闭该会话。若改用 ZIP 解压位置，只调整 `$review`。截图留在副本外的 preview 目录。

~~~powershell
$ErrorActionPreference = 'Stop'
$source = 'D:\code\embersong'
$godot = 'D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe'
$review = 'C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-m3b1\M3B1-review'
$base = Join-Path ([IO.Path]::GetTempPath()) ('embersong-m3b2-gpu-' + [guid]::NewGuid().ToString('N'))
$copy = Join-Path $base 'project'
$env:APPDATA = Join-Path $base 'appdata'
$env:TEMP = Join-Path $base 'temp'
$env:TMP = $env:TEMP
$env:EMBERSONG_SETTINGS_PATH = Join-Path $base 'settings.cfg'
$env:EMBERSONG_PREVIEW_OUT = Join-Path $base 'preview'
New-Item -ItemType Directory -Path $base,$copy,$env:APPDATA,$env:TEMP,$env:EMBERSONG_PREVIEW_OUT | Out-Null
Write-Output "独立图形目录 $base"
foreach ($p in 'project.godot','src','tests','assets') {
    Copy-Item -LiteralPath (Join-Path $source $p) -Destination $copy -Recurse
}
foreach ($p in 'check_dir.gd','hud_probe.gd','hud_probe_entry.gd') {
    Copy-Item -LiteralPath (Join-Path "$review\scripts" $p) -Destination $copy
}
Copy-Item -LiteralPath "$review\isolation\override.cfg" -Destination $copy
& $godot --headless --path $copy --log-file "$base\verify.log" --script res://check_dir.gd
if ($LASTEXITCODE -ne 0) { throw '隔离检查失败' }
$paths = (Get-Content "$base\verify.log" -Raw).Replace('\','/')
foreach ($dir in $env:APPDATA,$env:TEMP) {
    if (-not $paths.Contains($dir.Replace('\','/'))) { throw '用户或临时目录未隔离' }
}
& $godot --path $copy --log-file "$base\dual_hud.log" --resolution 1280x720 --fixed-fps 60 --script res://hud_probe_entry.gd --quit-after 300
if ($LASTEXITCODE -ne 0) { throw '双主 HUD 驱动失败' }
$body = Get-Content "$base\dual_hud.log" -Raw
if ($body -notmatch 'DUAL HUD DONE' -or $body -match 'SCRIPT ERROR|ERROR:|WARNING:|leaked|leaks|FATAL:') { throw '检查图形日志' }
foreach ($file in 'dual-desktop.png','dual-touch.png') {
    $img = Get-Item -LiteralPath (Join-Path $env:EMBERSONG_PREVIEW_OUT $file)
    if ($img.Length -le 0) { throw "空截图 $file" }
    Write-Output $img.FullName
}
~~~

### 6.3 项目回归

- 把新增行为测试接入 `tests/run_tests.gd` 及相应测试组。保持原 2338 项的验证语义，分开统计新增用例。进程退出 0、截图存在和日志中出现“完成”都不能代替业务断言。普通战中恢复、三槽隔离、旧版本兼容、F6 四文件只读、同帧死亡、收录失败、触控切换和实际两槽操作都要有正反例。
- 按根目录 `CODEX_M3B_PROMPT.md` 第 10 节从修后工作区重建副本，将 `$finalPass` 设为 `$true`，执行全部 20 项。先确保 `EMBERSONG_SETTINGS_PATH` 没有指向正式文件。旧 M353 驱动若缺失，优先使用本次复审包 `scripts` 中同名原件。保留无头 180 帧、10 万种子、1408 挂点、完整 Vulkan、14 张既有 M3B 图和八套角色本体、领结与闪白读回、标准通关、无伞双主、Boss 录像。新 HUD 图另存，不覆盖修前证据。
- 在第 10 节同一个隔离会话追加阵亡重开，使用其已定义的函数及变量执行 `Invoke-EmbersongM3BCheck 'death_restart' ($sim + @($newScene,'--','--movie-timing','--death-restart'))`。核对 `M3B_FULL_RUN_COMPLETE`、`M3B_NO_UMBRELLA_COMPLETE`、`M3B_DEATH_RESTART_COMPLETE`、`M3B_BOSS_DEMO_COMPLETE`。标准路线仍须从空槽实际通关，0→48 魂晶，解锁并出发 1 劫。不得将设血量、设置阶段的专项样本当正式通关录像。
- 外部原件不可访问或原驱动因接口变化无法运行时，保留具体失败信息，按本文补等价测试并继续可做部分。清楚标明外部原件哪些未通过或未运行。不要改项目适配测试用的固定字符串，也不要用替代结果冒充原包验证。

## 7. 交付给用户和 Codex

1. 根目录写 `M3B_2_PLAYTEST.md`，按这五项列出根因、修改文件与函数、修前修后数值、对应断言和可直接执行的复测方法。需要时同步现有试玩文档中受影响的操作说明。
2. 提供新隔离目录、专项日志、项目分组结果、20 项退出码及完成标志、死亡重开结果、录像和截图路径。给出三槽终局写盘与重启账单、故障恢复、商店两种时序、坏档主备与四文件校验、双主 HUD 对比和 F9/B 状态序列。保留复审所需的新测试入口与证据，不把临时用户目录、长录像或日志放进工程。
3. 区分真实输入回放、构造状态、故障注入和人工看图。未经实测不得声称完成真机、实体手柄、物理断电或成品打包。说明任何阻塞、残留风险、测试适配和自主取舍。完成后停在当前工作区，等待用户试玩和 Codex 独立复审。**不要提交或推送。**
