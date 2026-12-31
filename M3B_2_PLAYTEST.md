# 《烬火长歌》M3B.2 专项修复与复验报告

> **基线与现场**：Git `HEAD = 0f63c08`（本地 M3B 快照，未推送）；本轮在既有未提交的 M3B.1 工作区之上直接完成 5 项定向修复、44 项新增自动化回归、5 张新增双主 HUD 实机图与全套隔离终验。**未执行 `git add / commit / push / reset / clean / stash`，未开启 M4。**

---

## 一、五项修复总览（修前 vs 修后）

| 编号 | 优先级 | 问题简述 | 修前实测结果 | 修后实测结果 |
| :---: | :---: | --- | --- | --- |
| **1** | **P0** | 末帧弹体击杀 Boss 后胜利断点写失败（幽灵弹二次落地 `bounces=2` / 赤梅折扇末帧 `age=0.300 > 0.296875`） | 槽 1/2 `last_save=Invalid parameter`，盘上残留 `1 HP`，重启 `ended=false paid=false clears=0` | 槽 1/2/3 当帧原子落盘 `last_save=OK`，`disk_hp=0.0`，`pending_settlement="victory"`，`shots=[]`；冷启动补结 `ended=true paid=true clears=1` |
| **2** | **P1** | 商店 / 兵器匣收录写入失败后，点击弹窗唯一按钮“返回”触发误购 | 存储恢复后点“返回”发出 `chosen(0)` 重入 `&"offer"`：余额 `100 → 65`，槽 1 护摩被替换为 `dragons_bane`，写入 `sold_dragons_bane` | 失败切入独立 `&"offer_error"` 并清空残留商品态；两种恢复时序真实点“返回”/按 `Esc` 均只退回，余额 `100`、原双槽与 `taken=[]` 完好；主动重购入槽 2 正确扣至 `65` |
| **3** | **P0** | 满血战中档被写入矛盾标记 `pending_settlement="defeat"` 时未拒载，绕过健康 `.bak` 并判负清档 | `valid=true`，进场 `hp=100` 却 `ended=true won=false`，生成战败回执并删空 `run` 与 `.bak` | `valid=false` 拒载坏主档；标题预览零写入；继续读取无缝回退健康 `.bak`（`pending=""`，`ended=false`，Boss 仍 `720 HP`）；主备均坏或任一未来版锁四文件 SHA-256 只读 |
| **4** | **P1** | Boss HUD 写死护摩 + 往生纸伞及“K 弹反”/三连弹反入场提示，与双主武器槽脱节 | 双主 `[plum_fan, staff_of_homa]` 实机底栏仍显示护摩 + 纸伞、`K 弹反` 与弹反入场提示 | 底栏、冷却、高亮、键鼠/手柄/触控文案及入场提示全部以运行期 `weapon_slots / drawn_slot / gadget_slots / gadget_cds / parry_cd` 驱动；无伞零弹反提示；支持 `X` 换手与冷读同步 |
| **5** | **P2** | 练功庭院按 `B` 切换气泡冲掉 `F9` 临时触控预览 | PC 自动模式 `initial=false → F9 true → B false` | 记录配置加载后的 `_last_touch_mode`，仅真正变更 `touch_mode` 时重置覆盖层；`B`/音量/FPS/缩放/透明度均不冲掉 `F9`，且关闭覆盖层即释放按住状态与摇杆 |

---

## 二、逐项根因、修改落点与复验细节

### 第 1 项 · P0：修复末帧击杀后的胜利断点与故障重试

- **根因**：`gadget_projectile.gd:110-145`（幽灵弹二次落地已将 `bounces` 增至 `2` 后调用 `_explode()`）与 `fan_volley.gd:105-134`（折扇末帧 `_age > _travel` 后调用 `fan_contact()`）均在释放/折返前同步触发 `boss_killed`；`boss_arena.gd` 原 `_save_pending_outcome()` 直接复用战中 `capture()` 采集正在结束的弹体，触碰 `CombatSnapshot._valid_shot()` 的战中上限导致 `ERR_INVALID_PARAMETER`，且未处理终局落盘返回值。同时 `_ready()` 原先在判断 `pending_settlement` 前执行了 `_resume_mid_boss_combat()`，存在旧待结算档重新挂载弹体风险。
- **修改文件与函数**：
  - `src/core/combat_snapshot.gd`：新增 `CombatSnapshot.terminal_record()`（保留可读的 `hero` + 空 `shots: []` 结构；**原战中 `_valid_shot()` 的 `bounces ∈ [0,1]`、`age ∈ [0, duration]` 校验分毫未放宽**）。
  - `src/world/boss_arena.gd`：
    - 区分战中 `capture()` 与终局 `_capture_terminal_state()`（仅用于 `_save_pending_outcome()`，锁定终局 `boss.hp`、`pillars=[]` 与 `CombatSnapshot.terminal_record()`）；
    - `_ready()` 与 `_spawn_actors(resuming_pending)`：恢复已落盘的 `pending_settlement` 时跳过 `boss.restore()`、跳过 `_resume_mid_boss_combat()`、跳过战斗信号订阅与 `checkpoint()`，冻结双端物理并直接延迟幂等结算（兼容 M3B.1 带合法弹体的旧待结算档）；
    - `_on_boss_killed()`、`_on_player_defeated()`、`_freeze_terminal_combat()`、`_present_terminal_retry()`、`_settle()`、`_on_menu_choice()`：
      - 同帧胜负互斥（仅产生一个终局）；
      - 阶段一（终局待结算记录写盘失败）：不启动 1.15s 演出、冻结继续战斗、保留磁盘旧断点与内存终局结果、弹出不可 `Esc` 误关的重试框并明确提示 **“终局尚未写入，退出可能丢失本次结果”**，重试优先补写阶段一再进入结算；
      - 阶段二区分 `meta` 写入失败（`&"meta"`）与回执已入账但 `clear_run` 失败（`&"clear"`），保持 `ended = false` 直至落盘成功，复用 `SaveManager.settle()` 的 `run_id` 幂等防重，不重复计局、发晶、解锁或提升劫数；
      - F6 独立预览（`_standalone_preview == true`）保持严格只读。
- **三槽终局写盘与跨进程重启实测（外部 `Recheck.ps1` `keys_a` / `keys_b`）**：
  - 槽 1（幽灵弹 `x=505` 二次落地）：写入 `last_save=OK, disk_hp=0.0, disk_pending=victory, shots=[]` → 独立进程重启 `boss_hp=0.0, ended=true, paid=true, clears=1.0`。
  - 槽 2（折扇 `x=423` 去程末帧）：写入 `last_save=OK, disk_hp=0.0, disk_pending=victory, shots=[]` → 独立进程重启 `boss_hp=0.0, ended=true, paid=true, clears=1.0`。
  - 槽 3（折扇 `x=385` 正对照）：写入 `last_save=OK, disk_hp=0.0, disk_pending=victory, shots=[]` → 独立进程重启 `boss_hp=0.0, ended=true, paid=true, clears=1.0`。
- **项目断言**：`tests/m3b2_checks.gd::_item1_terminal_checkpoints_and_retries()`（三槽物理击杀 + 独立重开 + 第三次启动幂等 + 标题“继续”补结 + 合法 0 HP 战败落盘与重开 + 同帧胜负双向竞态 + 阶段一/二a/二b 故障重试 + 战中非法弹体继续拒载 + M3B.1 旧待结算档兼容）。

---

### 第 2 项 · P1：消除商店 / 兵器匣收录失败弹窗的误购

- **根因**：`dungeon_builder.gd:745-767` 在 `AchievementService.unlock_weapon(save_slot, _offer)` 返回错误时弹出仅含按钮 `0 = "返回"` 的提示框，但未改变 `_mode`（仍为 `&"offer"`）且未清理 `_offer / _cost / _rank / _affix / _synergies`。点击“返回”发出 `chosen(0)` 重入 `&"offer"` 槽 0 分支：存储仍不可写时陷入弹窗死循环，存储恢复可写后直接扣 35 魂币并覆盖槽 1 护摩之杖。
- **修改文件与函数**：
  - `src/world/dungeon_builder.gd`：新增 `_clear_offer()`；`_resume()` 及取消退回 `_shop()` 时统一清空商品状态；`&"offer"` 先校验槽位与 `can_equip`/`can_equip_gadget`，当 `AchievementService.unlock_weapon` 失败时先 `_clear_offer()` 并 `_prepare(&"offer_error")` 再弹出“收录写入失败”；新增 `&"offer_error": _resume()`，确保商店与免费兵器匣共享同一状态机，任何点击、触屏、确认、`Esc`、右键或手柄返回均只离开并清理残留输入。未绕过 `SaveManager.save_meta` 或未来版本锁槽保护。
- **两种时序实测（项目 `tests/m3b2_checks.gd::_item2_shop_and_chest_failure_modal()` + 外部 `flow_probe.gd`）**：
  - **时序 A（仍不可写时真实触屏点“返回”）**：立即关闭弹窗（`visible=false, paused=false, mode=""`），余额 `100`，双槽 `[staff_of_homa, wangsheng_umbrella]`，`taken=[]`，零解锁/零吐司。
  - **时序 B（先恢复可写，再真实鼠标单击 + 连点“返回”）**：关闭弹窗且零购买；内存、磁盘 `slot_2_run.json` 与 `slot_2_meta.json` 余额均为 `100`，原双槽不变，`taken=[]`，未收录 `dragons_bane`。
  - **主动重购入槽 2**：重新打开商店选 `dragons_bane` 并点槽 2 → 余额 `65`，槽 1 护摩完好，槽 2 为 `dragons_bane`，`taken=["sold_dragons_bane"]`（仅一次核销），`meta.unlocked_weapons` 持久化收录。
  - **免费兵器匣（`_cost == 0`）**：触发失败后恢复可写再按 `Esc` 取消 → 原武器 `+1` 精炼与词缀完好，宝箱未核销，未永久解锁。

---

### 第 3 项 · P0：拒绝与生命状态矛盾的待结算档

- **根因**：`dungeon_run.gd:577` 允许 `pending_settlement == "defeat"` 搭配 `hp > 0`（如 `100 HP`）通过校验；`_valid_boss_snapshot()` 未拒绝 `pending == "defeat"` 搭配空 `boss` 或 `stage == "dungeon"` 携带非空 `boss`；`_restore_extras()` 未校验 `expedition_version >= 3` 即读取 `heat`/`stage`/`pending_settlement`；`title_screen.gd:63-64` 与 `embersong.gd:301` 预览阶段调用了会触发写盘/修复的 `load_meta`/`playable_run`。
- **修改文件与函数**：
  - `src/core/dungeon_run.gd`：`valid_data()`、`_valid_extras()`、`_valid_boss_snapshot()`、`_restore_extras()`，严格落实新局 v3 五态合法矩阵：
    1. 普通地牢：`stage=="dungeon"`, `pending==""`, `hp > 0`, `boss_defeated=false`, `boss={}`, `boss_hit_taken=false`, `boss_parry_breaks=0`；
    2. 刚切入竞技场：`stage=="boss_arena"`, `room.kind==BOSS_GATE`, `pending==""`, `hp > 0`, `boss_defeated=false`, `boss={}`, `combat={}`, `boss_hit_taken=false`, `boss_parry_breaks=0`；
    3. 竞技场战中：`stage=="boss_arena"`, `pending==""`, `hp > 0`, `boss_defeated=false`, 非空合法 Boss 快照且 `boss.hp > 0`、`move != "dissolve"`；
    4. 待胜利结算：`stage=="boss_arena"`, `pending=="victory"`, `hp > 0`, `boss_defeated=true`, 非空合法 Boss 快照且 `boss.hp <= 0.001`；
    5. 待战败结算：`stage=="boss_arena"`, `pending=="defeat"`, **`hp == 0.0`**, `boss_defeated=false`, 非空合法 Boss 快照且 `boss.hp > 0`、`move != "dissolve"`。
    同时拒绝 `max_hp <= 0`、`ev < 3` 注入 v3 字段、未知枚举和残缺火柱，保留 v1/v2/旧 v3 兼容。
  - `src/ui/title_screen.gd`（`reload_slot` 改为只读 `peek_meta`/`peek_run`）与 `src/world/embersong.gd`（仅在玩家点击“继续”时调用 `playable_run`；`_pause_practice` 改用只读 `peek_run`）。
- **主备回退与四文件校验实测**：
  - 主坏（`hp=100 + pending="defeat"`）+ 备好（`hp=100, boss=720, pending=""`）：`Run.valid_data(mutated) == false`；标题预览四文件 SHA-256 零变动；`playable_run` 从 `.bak` 恢复原局，`ended=false`，Boss 满血存活，无战败回执，坏主档未轮换覆盖 `.bak`。
  - 主备均坏 / 任一文件为未来版本（`schema_version: 99`）：`slot_state` 为 `&"corrupted"` / `&"future"`，所有写入/清档/结算/删档均返回 `ERR_FILE_UNRECOGNIZED`，四文件（`meta`、`meta.bak`、`run`、`run.bak`）存在性与 SHA-256 字节零变化。
- **项目断言**：`tests/m3b2_checks.gd::_item3_pending_settlement_matrix_and_protection()`（5 正例 + 15 负例 + 零写入标题预览 + `.bak` 恢复 + 四文件 SHA-256 双坏与未来版保护）。

---

### 第 4 项 · P1：Boss HUD 与实际双武器槽及输入设备同步

- **根因**：`src/ui/hud.gd:349-366` 在 `_draw_abilities()` 写死护摩之杖 + 往生纸伞及 `parry_cd`；`src/world/boss_arena.gd:106,233` 写死“连弹三连居合”入场提示与 `"K 弹反 / 跳/滑翔"` 底栏提示；`hud.gd` 缺少 `swap_weapons / interact / use_flask / pause` 完整手柄映射且在 `hide_training_hints` 手柄模式下右上角仍显示 `Back` 与 `Esc/F9/B`。
- **修改文件与函数**：
  - `src/ui/hud.gd`：新增 `AbilitySlot` 视图模型、`ability_slots()`、`slot_role_label()`、`controls_hint_text()`、`controls_hint_provider`、共享 `_draw_ability_dock(at, show_school_pips)` 与 `_draw_school_pips()`；补全键鼠 / Xbox / PlayStation / Nintendo 全部按键标签；在 Boss/前厅手柄态同步右上角 `MENU/OPTIONS/＋ 暂停`。
  - `src/ui/dungeon_hud.gd`：移除重复常量与绘制，直接复用 `hud.gd` 的 `_draw_ability_dock(at, true)`，保持地牢舆图、暂停区、流派点与 M3A 页脚不变。
  - `src/world/boss_arena.gd`：新增动态 `entry_notice_text()` 与 `controls_hint()`；保持输入契约（槽 1 = `attack`，槽 2 = `parry`）并将用途与动作解耦——仅 `Weapons.OFF_ID` 所在槽显示纸伞/弹反与 `parry_cd`；无伞时入场改为引导化蝶闪避与重击削韧，底栏显示 `空格 跳跃   J 攻击   K 攻击`，支持 `X` 换手与冷读实时刷新。
  - `src/ui/touch_controls.gd`：槽 1/槽 2 按钮图标、文案与 `parry_cd` 统一读 `player.state.weapon_slots[0/1]`，清理 `_remaining()` 中不可达分支。
- **项目断言与图形核验**：
  - `tests/m3b2_checks.gd::_item4_boss_hud_dual_weapons_and_devices()`（默认 `[护摩, 纸伞]`、实按 `X` 换手至 `[纸伞, 护摩]` 校验 `J` 弹反 CD 落槽 0 与 `K` 挥护摩、双主 `[赤梅折扇, 护摩]` 双键实攻 + 真实 `KEY_1` 奇术冷却 + 触屏暂停热区 + 真实手柄事件 Xbox 6 槽标签 + `X` 换手冷读 + 前厅/练功/地牢零回归）。
  - 外部 `hud_probe_entry.gd` 修后实图 + 5 张新增 `docs/showcase/m3b/m3b2-dual-*.png`（1280×720 键鼠/触控/换手/手柄 + 1600×720 超宽触控）全部逐张人工核图，零裁切、零遮挡、底栏与右侧触控 1:1 一致。

---

### 第 5 项 · P2：练功庭院保留 F9 临时触控预览

- **根因**：`src/world/training_courtyard.gd:72-86` 未记录 `_last_touch_mode`，`_on_settings_changed()` 收到任意 `settings_changed`（含按 `B` 切换气泡）即无条件覆盖 `touch.set_overlay(SettingsManager.default_touch_visible())`。
- **修改文件与函数**：
  - `src/world/training_courtyard.gd`：创建 HUD/Touch 前先执行 `SettingsManager.ensure_loaded()`，记录 `_last_touch_mode = SettingsManager.touch_mode`，`_on_settings_changed()` 仅在 `SettingsManager.touch_mode != _last_touch_mode` 时重新应用模式；`F9` 不落盘、`B` 持久化气泡。
  - `src/world/boss_arena.gd`、`src/world/dungeon_builder.gd`、`src/world/wangsheng_hub.gd`、`src/ui/hud.gd`、`src/ui/touch_controls.gd`：统一在读 `touch_mode` 与挂载 UI 前调用 `SettingsManager.ensure_loaded()`；`TouchControls._cancel_all()` 先释放摇杆再释放全部手指按钮，并补充 `APPLICATION_PAUSED / APPLICATION_FOCUS_OUT / EXIT_TREE` 释放保护。
- **状态序列实测**：
  - PC 自动模式：`initial=false → KEY_F9 true（磁盘仍 auto）→ KEY_B true（bubbles=false）→ 音量/FPS/缩放 1.22/透明度 0.55/平板预设即时刷新且保持 true → 按住触屏攻击+摇杆后 KEY_F9 false（按住与摇杆立即清零）→ KEY_B false（bubbles=true）→ 真实切换 touch_mode=on/off 即时生效`。
  - 常开（`on`）下 F9 临时隐藏与关闭（`off`）下 F9 临时显示均抗 `B`，重启后恢复持久化偏好；前厅、地牢、Boss 竞技场冷初始化 + 触屏暂停 + 设置面板左右键调音量/触控模式全通过。
- **项目断言**：`tests/m3b2_checks.gd::_item5_courtyard_f9_preview_and_cross_scene()`。

---

## 三、改动范围与现场区分

- **Git 基线**：`HEAD = 0f63c08`（本地 M3B 快照，未推送）。
- **本轮 M3B.2 新增文件**：
  - `tests/m3b2_checks.gd`（44 项专项断言）
  - `M3B_2_PLAYTEST.md`（本报告）
  - `docs/showcase/m3b/m3b2-dual-desktop.png`、`m3b2-dual-touch.png`、`m3b2-dual-swapped.png`、`m3b2-dual-gamepad.png`、`m3b2-dual-wide-touch.png`（5 张新增图，未覆盖任何既有历史图）
- **本轮 M3B.2 修改文件**：
  - **仅 M3B.2 修改（相对 `0f63c08` 原先干净）**：`src/ui/dungeon_hud.gd`、`src/ui/touch_controls.gd`、`src/world/embersong.gd`、`src/world/training_courtyard.gd`、`tests/run_tests.gd`
  - **在 M3B.1 既有改动上继续修改**：`src/core/combat_snapshot.gd`、`src/core/dungeon_run.gd`、`src/ui/hud.gd`、`src/ui/title_screen.gd`、`src/world/boss_arena.gd`、`src/world/dungeon_builder.gd`、`src/world/wangsheng_hub.gd`、`tests/m3b_preview.gd`、`M3B_PLAYTEST.md`
- **开工前既有 M3B.1 未提交改动（本轮未触碰）**：其余 27 个已跟踪修改文件 + 未跟踪的 `CODEX_M3B_2_FIX_PROMPT.md` 与 `docs/showcase/m3b/m3b-defeat.png`。
- **受保护目录零触碰**：`assets/sprites/hutao/`、`assets/sprites/player_manifest.json`、`tests/fixtures/`、`tools/blender_assets/hutao_mmd/`、`*.blend`、正式玩家存档与 `user://settings.cfg`、外部复审包均完全未改动；正式工程根目录无 `override.cfg`、无临时目录、无大型录像或运行日志。

---

## 四、隔离验收证据清单（全部基于最终冻结工作区）

### 1. 外部复审包 `M3B1-review\Recheck.ps1`（Section 6.1）
- **修前基线**：`Business checks failed: 5`（**4 PASS / 5 FAIL**：槽 1/2 末帧击杀、商店返回误购、矛盾战败档、练功庭院 F9+B）
  - 控制台日志：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-recheck-pre-577bb2f91f5c4c7787e0382763c0380e.log`
  - 隔离日志目录：`C:\Users\24042\AppData\Local\Temp\embersong-m3b1-recheck-aab140755d97406d88bd6c4a6cdfeb49\logs`
- **修后终验（最终工作区）**：**9 PASS / 0 FAIL**，退出码 `0`
  - 控制台日志：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-final-recheck-e1a50a18971d4285bc24a0bf15f99c7f.txt`
  - 隔离日志目录：`C:\Users\24042\AppData\Local\Temp\embersong-m3b1-recheck-e2cfdd0948004335a4bf20333b7c7ca7\logs`
  - 注：`attack_probe` 故意注入不可创建目录 `inaccessible/no_directory` 产生预期 `Could not create directory` 错误日志并验证门禁拦截回滚（`stage=dungeon transition event=false`），其余 8 个子驱动零错误零警告。

### 2. 外部双主武器 GPU HUD 驱动 `hud_probe_entry.gd`（Section 6.2）
- **修前基线目录**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-gpu-pre-b6689b6bd33245eb94e01bddca28ebdd`（`preview\dual-desktop.png`、`preview\dual-touch.png`）
- **修后终验目录（最终工作区）**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-final-gpu-86ad59016fb940f4a99cf92c5e6254f2`
  - `verify.log` 确认用户与临时目录严格隔离；`dual_hud.log` 打印 `DUAL HUD DONE`，零错误零警告，`AUDIO` 相对线性增益 `1.0 / 0.50 / 0.20 / 1.0`，`DUAL umbrella parry possible=false`。
  - 截图：`preview\dual-desktop.png`、`preview\dual-touch.png`（已逐张人工核图）。

### 3. 项目完整 21 项隔离终验（Section 6.3 = 第 10 节 20 项 `$finalPass = $true` + 追加 `death_restart`）
- **隔离总目录**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-final21-b21a88b8197e43dfb3bc42521ea46ed5`
- **全部 21 项退出码均为 `0`（零 `SCRIPT ERROR / ERROR: / WARNING: / FAIL / leaked / FATAL:`）**：
  - `verify_dir 0`、`settlement 0`（`SAVE CHECKS FINISHED`）、`additional 0`（`EXTRA CHECKS FINISHED`）、`tight_ui 0`、`geometry_extra 0`（`PHYSICS 353 COMPLETE`）、`ui_extra 0`（`UI 353 COMPLETE`）、`edge_cases 0`（`violations=0`）、`cold_export 0`、`cold_read 0`、`stairs 0`、`cold_variants 0`（`violations=0`）、`run_tests 0`、`smoke 0`、`stress 0`、`vulkan 0`、`route 0`（`showcase_complete`）、`reforge 0`（`reforge_demo_complete`）、`full_m3b 0`（`M3B_FULL_RUN_COMPLETE`）、`dual_m3b 0`（`M3B_NO_UMBRELLA_COMPLETE`）、`boss_movie 0`（`M3B_BOSS_DEMO_COMPLETE`）、`death_restart 0`（`M3B_DEATH_RESTART_COMPLETE`）。
- **自动化测试分组结果（`logs\run_tests.log`）**：
  - `M1–M1.6`：**606 / 606**（111 core/save + 194 M1 + 181 M1.5 + 120 M1.6）
  - `M2`：**435 / 435**（178 dungeon + 126 armory + 131 expedition）
  - `M3A`：**511 / 511**（210 core + 117 combat + 184 field）
  - `M3.5`：**170 / 170**（101 core + 35 combat + 34 field）
  - `M3.5.1`：**223 / 223**（82 save + 84 crypt_input + 57 synergy）
  - `M3.5.2/3`：**200 / 200**
  - `M3B / M3B.1`：**193 / 193**（53 core + 66 boss + 74 hub_ach）→ 原基线 **2,338 / 2,338** 完整保留
  - **`M3B.2 fixes`**：**44 / 44** → **总计 2,382 / 2,382 全部通过**
- **长测与图形验收**：
  - `stress`：`100,000` 随机种子（`[-50000, 49999]`）、`2,180,947` 房间-石板状态、`1,408` 武器挂点（704 分层 + 704 程序化）全部通过。
  - `vulkan`：48×48 88 对帧 + 128×96 分层 88 对帧 + 12 组 3D 法线 + 8 套装束精灵本体/领结/闪白 GPU 读回 + 19 张 M3B/M3B.2 实机图全部通过。
- **三条真实输入回放与 Boss 战录像**：
  - 标准全流程（`full_m3b`）：空槽 1 种子 `7726`，`24.57s` 击败 Boss（三连弹反破防 `1` 次、进二阶段），魂晶 `0 → 48`，解锁 `highest_heat 0 → 1` 并成功以 `1 劫` 出发进入 `r0`。
  - 无纸伞双主路线（`dual_m3b`）：`[plum_fan, staff_of_homa]`，`18.23s` 击败 Boss（进二阶段，余血 `64`），`M3B_NO_UMBRELLA_COMPLETE`。
  - 阵亡重开路线（`death_restart`）：`r1` 正常战败结算 → 回前厅 → 新开局 `r0` 满血 `100`，`M3B_DEATH_RESTART_COMPLETE`。
  - Boss 战实录视频：
    - MP4：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-final21-b21a88b8197e43dfb3bc42521ea46ed5\m3b-boss.mp4`（`1934` 帧 / `32.23s` / `60fps` / `22.3 MB`）
    - 原始 AVI：`C:\Users\24042\AppData\Local\Temp\embersong-m3b2-final21-b21a88b8197e43dfb3bc42521ea46ed5\m3b-boss.avi`
    - 4 张抽帧复查关键帧：`keyframes\kf1_entry_f155.png`（2.58s 入门）、`kf2_p1_f677.png`（11.28s 一阶段跪地破防 + 新 6 格动态底栏）、`kf3_p2_f1257.png`（20.95s 二阶段血月 + 实时奇术倒计时）、`kf4_reward_f1779.png`（29.65s 奖励墙 `0 → 48`）。

---

## 五、可直接执行的隔离复测命令

1. **复测外部专项 9 项（`Recheck.ps1`）**：执行 `CODEX_M3B_2_FIX_PROMPT.md` 第 6.1 节命令（独立 PowerShell 会话，不附加 `2>&1`），预期 `9 PASS / 0 FAIL`、退出码 `0`。
2. **复测外部双主 GPU HUD（`hud_probe_entry.gd`）**：执行 `CODEX_M3B_2_FIX_PROMPT.md` 第 6.2 节命令，预期 `DUAL HUD DONE` 且 `dual-desktop.png` / `dual-touch.png` 与 `[赤梅折扇, 护摩之杖]` 完全一致。
3. **复测项目全量 2,382 项断言**：
   ```powershell
   $godot = 'D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe'
   $base  = Join-Path $env:TEMP ('embersong-m3b2-retest-' + [guid]::NewGuid().ToString('N'))
   $copy  = Join-Path $base 'project'
   $env:APPDATA = Join-Path $base 'appdata'; $env:TEMP = Join-Path $base 'temp'; $env:TMP = $env:TEMP
   $env:EMBERSONG_SETTINGS_PATH = Join-Path $base 'settings.cfg'
   New-Item -ItemType Directory -Path $base,$copy,$env:APPDATA,$env:TEMP | Out-Null
   foreach ($p in 'project.godot','src','tests','assets') { Copy-Item "D:\code\embersong\$p" $copy -Recurse }
   Set-Content "$copy\override.cfg" -Encoding Ascii -Value @('[application]','config/use_custom_user_dir=true','config/custom_user_dir_name="EmbersongM3B2Retest"')
   & $godot --headless --path $copy --script res://tests/run_tests.gd
   ```

---

## 六、测试口径与未覆盖边界说明

- **证据分类**：
  - **真实输入回放**：`full_m3b`、`dual_m3b`、`death_restart`、`boss_movie`、`route`、`reforge`，以及 `m3b2_checks.gd` 中所有 `KEY_F9 / KEY_B / KEY_X / KEY_J / KEY_K / KEY_1 / KEY_ESCAPE / KEY_LEFT / KEY_RIGHT`、真实鼠标/触屏坐标点击与手柄事件。
  - **构造状态 + 物理碰撞**：第 1 项三槽 1 HP 跪地起手（构造起手后走真实 `InputRouter` 动作、60 Hz 物理步进与弹体碰撞）；第 3 项 15 组矛盾/损坏矩阵样本；第 4 项双主与换手实机截图。
  - **故障注入**：第 1 项阶段一/二存储不可写与残留 run 重试；第 2 项 `schema_version: 999` 锁槽写入失败。
  - **人工看图**：逐张审阅了修前/修后 `dual-desktop.png`、`dual-touch.png`、5 张新增 `m3b2-dual-*.png`、`m3b-hub.png`、`m3b-boss-p1.png` 与 4 张 Boss 录像关键帧。
- **未覆盖与诚实边界**：
  - 尚未在 **Android / iOS 真机**、**实体游戏手柄硬件**、**物理断电** 或 **成品导出包体**（本机仍缺 Godot 4.8 官方导出模板与 Android SDK/JDK）上实测。
  - 当磁盘持续完全不可写时，游戏可冻结战斗并提示风险供恢复后重试，但无法保证强退进程零损失（符合第 1.2 节约束）。
