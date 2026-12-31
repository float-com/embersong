# 《烬火长歌》M3B.4 存档专项修复与复验报告

> **基线与范围**：Git `HEAD = 0f63c08`（本地 M3B 快照，未推送）；按用户选择（方案 2），本轮仅定向修复 Codex M3B.3 独立复审提出的 **3 项 P0 / P1 存档问题** 并新增 **10 项 M3B.4 自动化回归断言**；其余 5 项 P2 / P3 / 平板缩放布局边界按约定留待 M4 排期处理。**未执行 `git add / commit / push / reset / clean / stash`，未开启 M4。**

---

## 一、三项 P0 / P1 存档修复对照

| 编号 | 级别 | 问题 | 修前表现（`M3B3-review`） | 修后实测（冻结工作区） |
| :---: | :---: | --- | --- | --- |
| **1** | **P0** | Boss 切场首次自动保存与手动保存仍可覆盖同槽新局 B 主档与 `.bak` | 切场后 B/B → A/B → A/A，新局 B 主备丢失 | `Run.has_persisted_checkpoint` 随新开局、标题续玩与关口落盘透传到 `BossArena` / `DungeonBuilder`，首写即执行只读 `verify_run_slot(..., true)`；`GATE auto` 与 `GATE after interact` 均返回 `Already in use`，`changed=[]`，`B_lost=false` |
| **2** | **P1** | 旧局在归属校验前写入新局或已删槽的永久成就/装束文件 | 换槽后击杀改写 B 的 `meta` 与 `.bak`；删槽后击杀重建两个 `meta` 文件 | `BossArena` 与 `DungeonBuilder` 所有即时成就、密室装束与碑文写入前先只读校验 `verify_run_slot()`；`SEAL before_hit` 与 `SEAL deleted` 均 `changed=[]`、`seal=false edge=false winter=false clears=0`，随后进入 `slot_conflict` |
| **3** | **P1** | 超大计数（如 `1e20 / 2e20`）转 `int` 溢出后绕过校验，忽略健康 `.bak` | `valid=true`，恢复为 `-9223372036854775808` 并卡死 `retry_pending` | `dungeon_run.gd` 与 `save_manager.gd` 的 `_counter()` 统一以 64 位 `floor()` 并设上限 `MAX_SAFE_COUNTER = 2147483647.0`；`_valid_visit()` 先校验 `_valid_field()` 再运行 `_valid_claims()`；两组 `1e20 / 2e20` 均 `valid=false bak_valid=true chosen=0 checkpoint=OK` |

---

## 二、修改文件与落点清单

- **修改文件（严格限定 3 项存档范围）**：
  - `src/core/dungeon_run.gd`：新增 `MAX_SAFE_COUNTER = 2147483647.0` 与运行态标记 `has_persisted_checkpoint`；加固 `_counter()`、`_valid_boss_snapshot()`（浮点先比对再转 `int`）与 `_valid_visit()`（先 `_valid_field()` 后 `_valid_claims()`，v1 禁止 v2+ 字段）。
  - `src/autoload/save_manager.gd`：`_counter()` 同步增加 `MAX_SAFE_COUNTER` 上限与 64 位 `floor()` 校验。
  - `src/world/embersong.gd`：`_start()` 落盘成功与 `_select(0)` 标题续玩恢复后设置 `run.has_persisted_checkpoint = true`。
  - `src/world/boss_arena.gd`：`_ready()` 继承 `run.has_persisted_checkpoint`；`checkpoint()`、`_save_pending_outcome()`、`&"abandon_confirm"` 始终核验槽位归属；新增 `_unlock_if_slot_owned()` 守卫全部即时成就写入；手动 `interact` 遇错槽给出明确提示。
  - `src/world/dungeon_builder.gd`：同步继承与写回 `run.has_persisted_checkpoint`；新增 `_can_write_slot_meta()` 与 `_unlock_if_slot_owned()` 守卫全部即时成就、密室装束及 `_poem()` 碑文写入。
  - `tests/run_tests.gd`：接入 `m3b4` 回归套件并保持原有 `2,406` 项分组统计不变。
- **新增文件**：
  - `tests/m3b4_checks.gd`（10 项专项断言：切场插写 B 保护 + 正常切场对照、换槽/删槽低血引爆零写永久档、地牢错槽零写成就/碑文、双组 `1e20 / 2e20` 溢出拒载与健康备份恢复、局内/永久档超限计数边界）
  - `M3B_4_PLAYTEST.md`（本报告）

---

## 三、最终冻结工作区隔离验收记录

- **隔离终验总目录**：`C:\Users\24042\AppData\Local\Temp\embersong-m3b4-final-f5ac5b9b9cd04fdd8a8644a7026f10d5`
- **全量自动化测试（`logs\run_tests.log`）**：**`2,416 / 2,416` 全部通过**（`2,406` M1–M3B.3 + `10` M3B.4），退出码 `0`，零错误/警告/泄漏。
- **`M3B2-review\Recheck.ps1`（`logs\recheck.txt`）**：**`9 / 9 PASS`**，退出码 `0`（隔离日志 `C:\Users\24042\AppData\Local\Temp\embersong-m3b1-recheck-be888306a4cb4922800e1f04cbb40d56\logs`）。
- **`M3B2-review\RecheckM3B2.ps1 -Gpu`（`logs\recheck_m3b2.txt`）**：**`11 / 11 PASS`，`Behavior and engine issues: 0`**，退出码 `0`（隔离日志 `C:\Users\24042\AppData\Local\Temp\embersong-m3b2-extras-95377597263f4419a33cda3736e70abd\logs`）。
- **`M3B3-review\RecheckM3B3.ps1`（`logs\recheck_m3b3.txt`）**：
  - `HARNESS checks`: `67` 项断言、`0` 失败，零引擎错误/警告；
  - **7 / 7 项存档与核心观察全部 `PASS`**：
    - `PASS Retry after replacement preserves all four files`
    - `PASS No overwrite at Boss scene handoff or next save`
    - `PASS No immediate achievements on replacement slot`
    - `PASS No file recreation on deleted slot`
    - `PASS Reject both overflowing counters and checkpoint healthy backup`
    - `PASS No charge or unpaid unlock after run or meta failure`
    - `PASS Fifth parry and seal cold recovery, idempotent receipts`
  - 按方案 2 延后至 M4 的 3 项 P2/P3 观察（`Failed purchases retain active parry while paused`、`15 percent reward boundary`、`Stay at gate closes the conflict prompt`）及 2 项平板 1.30×/浮动摇杆布局项未在本轮改动，状态透明保留。

---

## 四、卫生与未验证边界声明

- 受保护资产（`assets/sprites/hutao/`、`player_manifest.json`、`tests/fixtures/`、`tools/blender_assets/hutao_mmd/`、`*.blend`）、正式玩家存档、外部复审包均零触碰；工程根目录无 `override.cfg` 或临时大文件；未执行任何 Git 提交或推送。
- 尚未在 Android / iOS 真机、实体游戏手柄、物理断电或成品导出包体上实测。
