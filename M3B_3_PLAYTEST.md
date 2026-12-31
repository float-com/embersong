# 《烬火长歌》M3B.3 专项修复与复验报告

> **基线与现场**：Git `HEAD = 0f63c08`（本地 M3B 快照，未推送）；本轮在既有未提交的 M3B.1 + M3B.2 工作区之上直接完成 Codex M3B.2 独立复审提出的全部 **6 项问题修复** 与两路独立只读审计发现的边界加固，并新增 **24 项 M3B.3 自动化回归断言**、1 张混输实机图 `docs/showcase/m3b/m3b3-pad-f9-touch.png` 与全套隔离终验。**未执行 `git add / commit / push / reset / clean / stash`，未开启 M4。**

---

## 一、六项修复总览（修前 vs 修后）

| 编号 | 优先级 | 问题简述 | 修前实测结果（`RecheckM3B2.ps1` 基线） | 修后实测结果（最终冻结工作区） |
| :---: | :---: | --- | --- | --- |
| **1** | **P0** | 旧局 A 终局重试覆盖同槽新局 B 主档与 `.bak` 并错误发奖 | `POST-RETRY disk=NONE main=false bak=false paid=<A> clears=1`（新局 B 主档与备份全丢） | `verify_run_slot()` 严格只读核验槽位归属；遇新局/练功档/已清空槽直接拒写并切入 `&"slot_conflict"`：`POST-RETRY disk=<B> main=true bak=true paid=NONE clears=0`，四文件 SHA-256 零变动；同局重试仍正常单次结算 |
| **2** | **P1** | Boss 二阶段火柱致死（1 HP）触发数组越界脚本错误 | `boss_wuwang.gd:686` 报 `SCRIPT ERROR: Invalid assignment of index '0'`（进程退出码仍为 0） | `_tick_pillars()` 命中前先写回 `hit_done = true`，回调后检测 `pillars.is_empty() or not is_alive() or not is_physics_processing()` 立即早退；其余三招与 `_physics_process` 同步补齐终局帧停机守卫；`pillar` 日志 **0 错误 0 警告** |
| **3** | **P1** | 引爆符击杀 Boss 漏发 `FIRST_SEAL`，且写入失败重试漏发 `EDGE_OF_DEATH` 与冬夜铃鹿装束 | 正常引爆击杀 `seal=false`；写入失败重试 `seal=false edge=false winter=false` | `tactics.gd` 扣印后先发射 `seal_detonated` 再结算伤害；`player_controller.gd` 弹反信号先于伞点燃触发；`Run.earned_achievements` 持久记录局内瞬时成就并由 `SaveManager.settle()` 原子合并落盘；正常与重试均 `seal=true edge=true winter=true paid=true clears=1` |
| **4** | **P1** | Boss 坏档校验残留两处漏洞：`extras.boss.parry_breaks=-1` 与 `pending="victory"` 下正数 Boss 血量 `0.001 / 0.0005` | `NEG valid=true` 恢复 `-1` 后后续写盘卡死 `retry_pending`；`hp=0.001 / 0.0005` 判 `valid=true` 并误发 1 次通关 | 严格校验 `parry_breaks` 非负且与外层 `boss_parry_breaks` 一致（省略仅当外层为 0）；`victory / boss_defeated` 要求精确 `hp == 0.0`；同时校验 `marks <= 5`（兼容 `Relics.BLOOM` 5 层）、`kneel_left` 与 `phase 1` 一致性；坏主档全部拒载并无缝回退健康 `.bak` |
| **5** | **P2** | 商店仅 `run` 写失败（`run.json.bak` 不可写）仍提前永久解锁武器 | 重启后 `coins=100 taken=[]`，但 `permanent` 已免费包含 `dragons_bane` | `&"offer"` 改为先写 `save_run`（失败则全量内存回滚且绝不调用 `unlock_weapon`）；若 `save_run` 成功而 `unlock_weapon` 失败则通过 `SaveManager.rollback_run()` 原子恢复主档且不污染 `.bak`；重启后 `coins=100 taken=[] permanent=["staff_of_homa", "wangsheng_umbrella"]` |
| **6** | **P2** | 手柄激活且开启 `F9` 触控覆盖层时底栏展开 6 格，右下“互动”按钮压住“彼岸蝶舞” | `MIXED active=gamepad touch=true count=6`，实图“互动”按钮直接覆盖底栏第 6 格 | 将底栏紧凑几何（`compact_dock = _touch_shown`，始终 4 格并按屏幕与触控缩放自动约束左右边界）与键位标签（`touch_labels = _touch_shown and active_device != &"gamepad"`）解耦；混输下显示 4 格紧凑底栏 + `X / RB / LT / RT` 手柄提示，16:9 / 20:9 / 4:3 与手机/平板/1.3× 缩放全场景零重叠 |

---

## 二、逐项根因、代码落点与独立审计加固

### 第 1 项 · P0：终局重试与跨局槽位归属保护
- **修改文件与函数**：
  - `src/autoload/save_manager.gd`：新增严格只读 `verify_run_slot(slot, run_id, require_existing)`（仅调用 `_peek()`，绝不修复、轮换或改写任何文件）；重写 `settle()` 入口，在任何 `_load()` 之前先只读核验 `run_id` 与 `settled_run`，避免错槽或已结重试触发 `_load()` 写盘副作用。
  - `src/world/boss_arena.gd`：新增 `_slot_had_checkpoint` 与 `_present_slot_conflict()`（`&"slot_conflict"` 模式，禁止 `Esc` 误关，仅提供不改动磁盘的安全退出选项）；在 `checkpoint()`、`_save_pending_outcome()`、`_settle()`、`&"retry_pending"` 与 `&"abandon_confirm"` 全链路执行 `verify_run_slot()`。
  - `src/world/dungeon_builder.gd`：同步补齐 `_slot_had_checkpoint`、`checkpoint()`、`&"finish"`（Boss 门禁）、`&"offer"`、`&"abandon_confirm"` 与 `_settle()` 的 `ERR_ALREADY_IN_USE` 冲突保护。
- **验证证据**：`RecheckM3B2.ps1` `swap` 两组（同局重试 `clears=1`、换局重试 `disk=<B> main=true bak=true paid=NONE clears=0`）全通过；`tests/m3b3_checks.gd::_item1_stale_retry_slot_ownership()` 补充验证四文件 SHA-256 零变动、练功房覆盖拒写、已清空槽拒写与陈旧放弃拒删。

### 第 2 项 · P1：Boss 火柱致死越界与终局帧停机守卫
- **修改文件与函数**：
  - `src/entities/enemies/boss_wuwang.gd`：
    - `_tick_pillars()`：命中玩家前先将 `p.hit_done = true` 写回 `pillars[i]`，调用 `receive_enemy_attack` 后立即检测 `pillars.is_empty() or not is_alive() or not is_physics_processing()` 早退，杜绝对已被 `_freeze_terminal_combat()` 清空的 `pillars` 越界赋值；
    - `_physics_process()` 在 `_tick_pillars` 后及 `match move:` 后增加 `if not is_alive() or not is_physics_processing(): return`，并在 `_tick_iai_triple`、`_tick_wall_charge`、`_tick_teleport_backstab` 回调后同步增加停机守卫；
    - `_record_damage()` 击杀 Boss 时同步清零 `kneel_left = 0.0`。
- **验证证据**：`RecheckM3B2.ps1` `pillar`（100 HP → 82 HP、1 HP → 0 HP `end=true pending=defeat paid=true runs=1`）零 `SCRIPT ERROR`；`tests/m3b3_checks.gd::_item2_flame_pillar_lethal_stability()` 覆盖非致死全部 5 柱自然消散及索引 0 与倒序中段索引 2 致死。

### 第 3 项 · P1：引爆符击杀 Boss 成就与重试/冷启原子补发
- **修改文件与函数**：
  - `src/entities/player/tactics.gd`：`detonate()` 在扣除全部血梅香印记后、伤害结算循环前发射 `GameEvents.seal_detonated`。
  - `src/entities/player/player_controller.gd`：`_resolve_perfect_parry()` 先发射 `perfect_parry` 与 `parry_resolved`，再触发反弹与伞联动（避免 `INFLICT_BURN` 弹反点燃反杀油态 Boss 丢失 `FIRST_PARRY` / `GOLDEN_SHIELD_5` 与 `run.parries`）。
  - `src/core/dungeon_run.gd`：新增 `IN_RUN_ACHIEVEMENTS` 白名单、`earned_achievements` 与 `record_achievement(id)`（仅 v3 且非空时写入 `extras.earned_achievements`，严格校验唯一性与白名单成员，禁止伪造结算/局外/前厅专属成就）。
  - `src/autoload/achievement_service.gd` & `src/autoload/save_manager.gd`：`apply_settlement_unlocks()` 新增可选 `earned_in_run` 参数并做白名单二次过滤，在 `SaveManager.settle()` 单次原子 `save_meta()` 中幂等补发成就及其奖励装束/称号（如 `EDGE_OF_DEATH` → 冬夜铃鹿）。
  - `src/world/boss_arena.gd` & `src/world/dungeon_builder.gd`：所有局内瞬时成就触发点统一先 `run.record_achievement()` 再即时尝试 `AchievementService.unlock()`，F6 独立预览（`_standalone_preview`）严格隔离不记录、不落盘。
- **验证证据**：`RecheckM3B2.ps1` `seal` 三组（非致死、正常低血引爆击杀、写失败重试低血引爆击杀）全通过；`tests/m3b3_checks.gd::_item3_seal_kill_and_retry_achievements()` 额外验证冷启待结算补发、篡改拒载、F6 预览零写入与伞弹反点燃击杀。

### 第 4 项 · P1：严苛 Boss 快照校验与 `Relics.BLOOM` 5 层兼容
- **修改文件与函数**：
  - `src/core/dungeon_run.gd`：`_valid_boss_snapshot()` 精确化：
    - `pending == "victory" or boss_defeated_flag` 要求精确 `float(b.hp) == 0.0`（彻底拒载 `1.0 / 0.002 / 0.001 / 0.0005 / 0.00001`）；
    - `b.parry_breaks` 存在时必须为非负整数且 `== int(extra.boss_parry_breaks)`，省略时外层须为 `0`；
    - 校验 `marks <= 5`（与 `Relics.BLOOM` 5 层上限及 `_valid_visit` 一致）、`kneel_left <= 3.0`（非 `kneel / dissolve` 态禁止 `kneel_left > 0`）、`phase == 1` 禁止 `phase2_triggered == true` / 二阶段招式 / 非空火柱，以及 `slash_hit_done / last_move / teleport_x / oil / frost` 等可选字段类型与边界。
- **验证证据**：`RecheckM3B2.ps1` `bad`（`NEG valid=false bak=true chosen=0`、`NEG checkpoint=OK`、`4/4` 正血量胜利全拒且 `VICTORY paid=false`）；`tests/m3b3_checks.gd::_item4_strict_boss_snapshot_validation()` 覆盖上述正反例及 `Relics.BLOOM` 5 层合法用例。

### 第 5 项 · P2：商店双层写入事务一致性（防无付永久解锁与 `.bak` 污染）
- **修改文件与函数**：
  - `src/autoload/save_manager.gd`：新增 `rollback_run(slot, data)`，直接原子覆盖主 `run` 文件而不把中止交易轮换进 `.bak`。
  - `src/world/dungeon_builder.gd`：新增 `_rollback_offer()`；`&"offer"` 顺序为「先预检 `is_slot_protected` / `verify_run_slot` → 快照交易前状态与 `prev_serialized` → 应用内存改动并先写 `SaveManager.save_run()`（失败则全量内存回滚，绝不触碰 `meta`）→ 再调 `AchievementService.unlock_weapon()`（若仅 `meta` 失败则调 `SaveManager.rollback_run()` 原子还原主档并恢复内存，保持 `.bak` 干净）」。
- **验证证据**：`RecheckM3B2.ps1` `shop_a / shop_b` 四模式（`closed / restored / rebuy / run_blocked`）全通过；`tests/m3b3_checks.gd::_item5_shop_write_failure_atomicity()` 覆盖 `run_blocked`、`meta_blocked`（核验 `.bak` 未被污染）与恢复后主动重购。

### 第 6 项 · P2：混合输入（手柄 + F9 触控）HUD 零遮挡布局
- **修改文件与函数**：
  - `src/ui/hud.gd` & `src/ui/dungeon_hud.gd`：
    - 拆分 `compact_dock = _touch_shown`（控制 4 格紧凑底栏与隐藏易遮挡触控按钮的底栏/右上角提示行）与 `touch_labels = _touch_shown and InputRouter.active_device != &"gamepad"`（混输时仍显示 `X / RB / LT / RT` 手柄标签，纯触控显示“就绪”）；
    - 新增 `_dock_layout()` 与 `ability_dock_rect()`，在 16:9 / 20:9 默认保持居中 520px，在 4:3 / 1.3× 触控缩放 / 平板预设下自动按左侧摇杆与右侧“互动”按钮包络夹紧宽度与水平位置，杜绝任何像素重叠；
    - 修复 `_input_label()` 在 `_touch_shown == false` 且 `active_device == &"touch"` 时误显“触控”的不一致问题。
- **验证证据**：`RecheckM3B2.ps1 -Gpu` 生成 `pad-f9-touch.png`（已另存为 `docs/showcase/m3b/m3b3-pad-f9-touch.png` 并逐像素人工核图零重叠）；`tests/m3b3_checks.gd::_item6_mixed_gamepad_touch_layout()` 校验 `1280×720`、`1600×720`（20:9）、`1280×960`（4:3）下 `phone / tablet` 与 `1.0 / 1.30` 缩放，覆盖 BossArena、Dungeon、Courtyard 与 5 字武器 WangshengHub。

---

## 三、隔离终验完整证据清单（全部基于最终冻结工作区）

### 1. Gate 1：外部复审包 `M3B2-review\Recheck.ps1`（原 9 项专项）
- **结果**：**9 PASS / 0 FAIL**，退出码 `0`
- **控制台日志**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b3-gate1-recheck-b2f8e0a7ef8c40d488e6a3d985e28cac.txt`
- **隔离日志目录**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b1-recheck-cac60b5c52d541b984197d4a9160fc91\logs`

### 2. Gate 2：外部新增复审包 `M3B2-review\RecheckM3B2.ps1 -Gpu`
- **修前基线**：`Behavior and engine issues: 7` + `pad-f9-touch.png` 视觉遮挡
- **修后终验**：**`Behavior and engine issues: 0`**，退出码 `0`，**0 引擎日志错误/警告**
- **控制台日志**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b3-gate2-recheckm3b2-a05ad9d8cca74be7a52f8ac1482ac294.txt`
- **隔离日志目录**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-extras-e79a04ba4acb4eca9286e259a7cd5645\logs`
- **修后混输实图**：
  - 隔离副本原图：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-extras-e79a04ba4acb4eca9286e259a7cd5645\preview\pad-f9-touch.png`
  - 工程留档新图：`docs/showcase/m3b/m3b3-pad-f9-touch.png`（4 格紧凑底栏 `赤梅折扇 X | 护摩之杖 RB | 幽灵弹 LT | 引爆符 RT`，与左右触控零遮挡）

### 3. Gate 3：项目完整 21 项隔离终验（`$finalPass = $true` + `death_restart` + Boss MP4）
- **隔离总目录**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b3-final21-1cc14785d160465482e9b60e2190e6f0`
- **全部 21 项退出码均为 `0`（零 `SCRIPT ERROR / ERROR: / WARNING: / FAIL / leaked / FATAL:`）**：
  `verify_dir 0`、`settlement 0`、`additional 0`、`tight_ui 0`、`geometry_extra 0`、`ui_extra 0`、`edge_cases 0`、`cold_export 0`、`cold_read 0`、`stairs 0`、`cold_variants 0`、`run_tests 0`、`smoke 0`、`stress 0`、`vulkan 0`、`route 0`、`reforge 0`、`full_m3b 0`、`dual_m3b 0`、`boss_movie 0`、`death_restart 0`。
- **全量自动化测试分组结果（`logs\run_tests.log`）**：
  - `M1–M1.6`：**606 / 606**
  - `M2`：**435 / 435**
  - `M3A`：**511 / 511**
  - `M3.5`：**170 / 170**
  - `M3.5.1`：**223 / 223**
  - `M3.5.2/3`：**200 / 200**
  - `M3B / M3B.1`：**193 / 193** → `2,338 / 2,338`
  - `M3B.2 fixes`：**44 / 44** → `2,382 / 2,382`
  - **`M3B.3 fixes`**：**24 / 24** → **总计 2,406 / 2,406 全部通过**
- **压测、挂点、Vulkan 与实机回放**：
  - `stress`：**100,000** 随机种子（`[-50000, 49999]`）、**2,180,947** 房间-石板状态、**1,408** 武器挂点（704 分层 + 704 程序化）全通过。
  - `vulkan`：48×48 88 对帧 + 128×96 分层 88 对帧 + 12 组 3D 法线 + 8 套装束 GPU 读回 + 128 张预览图全通过。
  - `full_m3b`：`24.57s` 击败 Boss（`parry_breaks=1, saw_p2=true`），魂晶 `0 → 48`，解锁并出发 `1 劫`，`M3B_FULL_RUN_COMPLETE`。
  - `dual_m3b`：`18.23s` 无伞双主 `[plum_fan, staff_of_homa]` 击败 Boss（`saw_p2=true, hp=64`），`M3B_NO_UMBRELLA_COMPLETE`。
  - `death_restart`：`r1` 正常战败结算 → 回前厅 → 新局 `r0` 满血 `100`，`M3B_DEATH_RESTART_COMPLETE`。
  - Boss 战实录视频：
    - MP4：`C:\Users\24042\AppData\Local\Temp\embersong-m3b3-final21-1cc14785d160465482e9b60e2190e6f0\m3b-boss.mp4`（`22.3 MB` / `60fps`）
    - 原始 AVI：`C:\Users\24042\AppData\Local\Temp\embersong-m3b3-final21-1cc14785d160465482e9b60e2190e6f0\m3b-boss.avi`
    - 关键帧抽检：`keyframes\kf1_entry_f155.png`、`kf2_p1_f677.png`、`kf3_p2_f1257.png`、`kf4_reward_f1779.png`（已人工复核画面、HUD 与奖励墙无异常）。

---

## 四、本轮 M3B.3 改动文件与现场核查

- **本轮新增文件**：`tests/m3b3_checks.gd`、`docs/showcase/m3b/m3b3-pad-f9-touch.png`、`M3B_3_PLAYTEST.md`。
- **本轮修改文件**：
  - `src/autoload/save_manager.gd`
  - `src/autoload/achievement_service.gd`
  - `src/core/dungeon_run.gd`
  - `src/entities/enemies/boss_wuwang.gd`
  - `src/entities/player/player_controller.gd`
  - `src/entities/player/tactics.gd`
  - `src/ui/hud.gd`
  - `src/ui/dungeon_hud.gd`
  - `src/world/boss_arena.gd`
  - `src/world/dungeon_builder.gd`
  - `tests/run_tests.gd`
- **受保护资产与卫生确认**：`assets/sprites/hutao/`、`assets/sprites/player_manifest.json`、`tests/fixtures/`、`tools/blender_assets/hutao_mmd/`、`*.blend`、正式存档与 `user://settings.cfg`、外部复审包均未触碰；工程根目录无 `override.cfg`、无新增录像/日志；未执行 `git add / commit / push / reset / clean / stash`。

---

## 五、未验证边界（诚实声明）

- 尚未在 **Android / iOS 真机**、**实体游戏手柄硬件**、**物理断电** 或 **成品导出包体**（本机缺 Godot 4.8 官方导出模板与 Android SDK/JDK）上实测。
- 完成后保持当前未提交工作区原样，等待试玩与 Codex 独立终审，未开启 M4。
