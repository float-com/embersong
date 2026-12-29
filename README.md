<div align="center">

# 《烬火长歌》 · Embersong

**无妄夜竹，赤蝶燃锋。**

一款以《重生细胞 (Dead Cells)》级打击感与暗夜像素光影为标杆的 **跨端单机 2D 像素动作肉鸽**（胡桃主题）<br />
采用 **Godot 4.8 (`mobile` 渲染器) · 强类型 GDScript · 60Hz 确定性帧逻辑 · 128×96 3D 转像素分层动作 · 真实 2D 法线动态光照**

<p>
  <img src="https://img.shields.io/badge/Godot-4.8_Standard-478cbf?style=flat-square&logo=godotengine&logoColor=white" alt="Godot 4.8" />
  <img src="https://img.shields.io/badge/GDScript-Static_Typed-355570?style=flat-square" alt="GDScript" />
  <img src="https://img.shields.io/badge/Weapons-5_%2B_1_Parasol-e63946?style=flat-square" alt="5+1 Weapons" />
  <img src="https://img.shields.io/badge/Sprites-128x96_Layered_%2B_Normals-ff6b35?style=flat-square" alt="128x96 Layered Sprites" />
  <img src="https://img.shields.io/badge/Tests-1039_Passing-2e7d32?style=flat-square" alt="1039 Passing" />
  <img src="https://img.shields.io/badge/Seed_Stress-100k_Verified-1565c0?style=flat-square" alt="100k Seeds Verified" />
  <img src="https://img.shields.io/badge/Baseline-v0.2.0--m2-c87d32?style=flat-square" alt="v0.2.0-m2" />
</p>

</div>

---

## 🖼️ 实机画面画廊（M2 · 无妄坡夜行）

### 1. 主标题页 · 三槽单机存档入口

<div align="center">
  <img src="docs/showcase/wuwang-title.png" alt="《烬火长歌》无妄坡主标题页" width="100%" />
</div>

### 2. 五把主武器 × 往生纸伞实机对照（独立暴击条件与专属刀光）

<div align="center">
  <img src="docs/showcase/wuwang-armory.png" alt="《烬火长歌》五把主武器与往生纸伞实机对照" width="100%" />
</div>

### 3. 赤面石魁重甲精英 · 完美弹反破韧与舆图 HUD

<div align="center">
  <img src="docs/showcase/wuwang-break.png" alt="《烬火长歌》赤面石魁精英弹反破韧实战" width="100%" />
</div>

<details>
<summary><strong>展开查看：M1.6 胡桃 128×96 十五组动作双装束对照与 3D 法线动态受光验证</strong></summary>

#### 128×96 十五组动作与实时八槽换装（往生堂堂主 × 宿雪桃红）
<div align="center">
  <img src="docs/showcase/courtyard-sheet.png" alt="《烬火长歌》胡桃 15 组动作与双装束对照" width="100%" />
</div>

#### 本体/武器分层渲染 + 左右红灯笼真实 3D 法线受光
<div align="center">
  <img src="docs/showcase/courtyard-layers.png" alt="《烬火长歌》本体与武器分层及左右灯笼法线受光验证" width="100%" />
</div>

#### 无妄坡练功庭院战斗全景（护摩三连 / 赤炎落枪 / 安神秘法 112×84 巨幽灵）
<div align="center">
  <img src="docs/showcase/courtyard-combat.png" alt="《烬火长歌》无妄坡练功庭院实机战斗全景" width="100%" />
</div>

</details>

---

## ✨ 已实装核心特性（M1 – M2 · `v0.2.0-m2`）

### 1. 五把差异化主武器 + 往生纸伞 + 三种战术副技能
- **双武器/副手槽自由混搭（`J / K` 攻击，`X` 换手）**：复用 M1.6 烘焙的 `128×96` 胡桃分层本体与 1,408 组手骨/枪尖挂点，零重渲胡桃本体：
  - **护摩之杖**（18 / 22 / 30 帧）：平刺 / 挑空回扫 / 赤炎贯刺 + 空中落枪地裂；**半血以下第三段与落枪 100% 必暴**。
  - **匣里灭辰**（11 / 11 / 13 / 17 帧）：极速四连短柄穿刺；**命中带「血梅香」目标 100% 必暴**。
  - **幽冥双蝶刃**（9 / 9 / 10 / 10 / 15 帧）：高速五段滑步双匕青紫蝶翼斩；**背后突袭 100% 背刺必暴**。
  - **赤梅折扇**（20 / 21 / 27 帧）：三段穿透回旋飞梅扇刃；**贴脸三瓣全中或回程命中必暴**。
  - **往生镇魂镰**（33 / 45 帧）：一段拉近 + 二段巨幅紫金弯月重劈破韧强击退；**目标眩晕或生命 ≤ 40% 必暴**。
  - **往生纸伞**（副手）：`11 帧 (183 ms)` 精准招架窗、反弹鬼火 `2.5×` 伤害、眩晕近战 `1.4 s` + 子弹时间 + 冲击波 + 空中滑翔。
- **双战术副技能槽（`1 / 2`）**：**蹦跳幽灵爆弹**（CD 7s）、**往生鬼火灯笼**（9s 自动索敌追踪火，CD 11s）、**血梅引爆符**（全室血梅香连锁爆炸眩晕，CD 8s）。

### 2. 胡桃招牌机制与《重生细胞》级核心手感（60Hz）
- **彼岸蝶舞（E）** 消耗当前 25% HP（保底 1 HP，不产生橙血）换取 8 秒赤炎附魔与化蝶穿怪挂「血梅香」（击杀续时）；**血之灶火** 半血以下火伤 +33%、攻速 +12%；**安神秘法（Q）** 召唤 **112×84 / 10 帧** 原生同像素密度炽焰巨幽灵清屏回血（半血增伤 +40%、回血翻倍）。
- 完整实装土狼时间 `100 ms`、跳跃缓冲 `120 ms`、动作缓冲 `150 ms`、化蝶 `0.28 s` 无敌帧强制取消后摇、轻/重/大招/弹反差异化顿帧、撞墙眩晕（追加 25% 伤害）与 **2.8 s 橙血反击（Rally）**。

### 3. 无妄坡程序化地牢、遗物构筑与真·单机双存档
- **确定性程序化地牢（`dungeon_generator.gd`）**：每局生成 10～12 间连通房间（望月渡、夜竹林、悬灯栈、伏魂阵、三生祠、夜行市、无妄关，外加忌火龛诅咒宝箱、赤面岩重甲精英与敲破暗墙进入的海灯密室），通过 **100,000 个随机种子** BFS 连通与 60Hz 跳高可达性压力验证。
- **丰富互动与三系遗物**：诅咒宝箱（杀 5 怪解咒、期间受击即死）、往生行商、回血梅花灯笼、三篇无妄坡碎片打油诗石碑、三系九件核心遗物（赤炎/幽冥/往生祭坛三选一）与实时展开像素舆图（`Tab / M`）。
- **三槽位单机双层存档（`save_manager.gd`）**：独立保存局外永久档（`slot_N_meta.json`）与局内断点续玩档（`slot_N_run.json`，完整恢复房间、诅咒、遗物、装备、敌人状态与在途投射物），原子写入 + `.bak` 备份 + 防重复结算编号保护。
- **三端输入统一**：支持键鼠、Xbox/PS/Switch 手柄与手机/平板浮动摇杆触控（PC 按 `F9` 实时预览调试）。

---

## 🚀 本地运行与试玩

本机环境要求：**Godot 4.8 Standard**（默认路径 `D:\code\tools\godot\Godot_v4.8-stable_win64.exe`）。

- **直接试玩**：双击 [Play-Game.cmd](Play-Game.cmd) 进入标题页（支持继续闯关、新开无妄坡、练功庭院、切换 1～3 存档槽）
- **打开编辑器**：双击 [Open-Editor.cmd](Open-Editor.cmd)
- **固定种子推荐试玩**（望月渡→伏魂阵暗墙密室→赤面岩精英→夜行市全链路）：
  ```powershell
  & "D:\code\tools\godot\Godot_v4.8-stable_win64.exe" --path "D:\code\embersong" -- --seed=7726 --slot=3
  ```

### 常用键位（完整全平台与手机触控说明见 [M2_PLAYTEST.md](M2_PLAYTEST.md)）

| 操作 | 键鼠 | 手柄（Xbox） |
| --- | --- | --- |
| 移动 / 下穿木台 | `WASD` 或方向键、`S + 空格` | 左摇杆、`下 + A` |
| 跳跃 / 二段跳 / 纸伞滑翔 | `空格`（下落按住滑翔） | `A` |
| 武器槽 1 / 武器槽 2 / 换手 | `J`（左键）/ `K`（右键）/ `X` | `X` / `RB` / `R3` |
| 空中赤炎落枪 | 空中 `S + 护摩所在槽` | 空中 `下 + 护摩槽` |
| 化蝶闪避 / 彼岸蝶舞 / 安神秘法 | `Shift`（或 `L`）/ `E` / `Q` | `B` / `LB` / `Y` |
| 战术槽 1 / 2 / 互动 / 喝血瓶 | `1` / `2` / `F` / `R` | `LT` / `RT` / `L3` / `十字键上` |
| 舆图 / 暂停 / 触控预览 | `Tab`（或 `M`）/ `Esc` / `F9` | `View` / `Menu` / — |

---

## 🧪 自动化验证与压测（1,039 / 1,039 通过）

```powershell
$godot = "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe"
$root = "D:\code\embersong"

# 1. 全量 1,039 项无头自动化测试（M1-M1.6 604 + M2 地牢/武器/流程 435）
& $godot --headless --path $root --script "res://tests/run_tests.gd"

# 2. 主场景 180 帧无头冒烟检查
& $godot --headless --path $root --quit-after 180

# 3. Vulkan Mobile 图形验收（88 对双装束、12 组法线方向与 M2 武器/界面截帧）
& $godot --path $root --resolution 1280x720 --script "res://tests/render_art.gd"

# 4. 独立 10 万随机种子地牢拓扑与 1,408 组武器挂点长测
& $godot --headless --path $root --script "res://tests/m2_stress.gd"
```

---

## 🗺️ 分阶段开发路线图

| 里程碑 | 目标与核心内容 | 状态 | 文档 / 施工单 |
| --- | --- | :---: | --- |
| **M1** | 60Hz 核心打击感练功房、护摩/纸伞、8 槽换装 Shader、三端输入与双存档地基（303 测试） | ✅ 已完成 | [CODEX_M1_PROMPT.md](CODEX_M1_PROMPT.md) |
| **M1.5** | 清单驱动弹性精灵接口、大跨度赤炎刀光弧影层、112×84 高精大招巨幽灵（+181 测试） | ✅ 已完成 | [CODEX_M1_5_PROMPT.md](CODEX_M1_5_PROMPT.md) |
| **M1.6** | Blender 4.2 LTS 128×96 胡桃分层动作（372 PNG）、定制 3D 护摩/纸伞与真实法线接入（+120 测试） | ✅ 已完成 | [CODEX_BLENDER_HUTAO_PROMPT.md](CODEX_BLENDER_HUTAO_PROMPT.md) |
| **M2** | 5+1 把武器库、3 个副技能、无妄坡程序化地牢（10 万种子压测）、诅咒宝箱、精英与断点续玩（+435 测试） | ✅ 已完成 | [CODEX_M2_PROMPT.md](CODEX_M2_PROMPT.md) |
| **M3** | **第一层大地图与 6+2 怪物深度扩容、打击感 2.0 精雕、速通/无伤双奖励门、往生堂据点、8 套皮肤、18 显/隐藏成就、18 词条、双阶段 Boss「无妄煞影」与跨端导出** | 🔜 下一阶段 | [CODEX_M3_PROMPT.md](CODEX_M3_PROMPT.md) |

---

## ⚖️ 素材与合规说明

- 本项目为个人非商业性质的同人技术与独立游戏开发实践。
- 官方 MMD 模型原文件（`tools/blender_assets/hutao_mmd/`）、中间工程文件（`*.blend`、`*.pmx`、`*.pmd`）与本地验证输出（`tools/blender_assets/spike_out/`）均已在 [.gitignore](.gitignore) 中严格隔离，**绝不纳入本仓库提交或二次配布**。
- 详细试玩手册见 [M2_PLAYTEST.md](M2_PLAYTEST.md) 与 [M1_PLAYTEST.md](M1_PLAYTEST.md)；Blender 本地重烘说明见 [tools/blender_pipeline/README.md](tools/blender_pipeline/README.md)。
