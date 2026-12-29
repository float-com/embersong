<div align="center">

# 《烬火长歌》 · Embersong

**无妄夜竹，赤蝶燃锋。**

一款以《重生细胞 (Dead Cells)》级打击感与暗夜像素光影为标杆的 **跨端单机 2D 像素动作肉鸽**（胡桃主题）<br />
采用 **Godot 4.8 (`mobile` 渲染器) · 强类型 GDScript · 60Hz 确定性帧逻辑 · 128×96 3D 转像素分层动作 · 真实 2D 法线动态光照**

<p>
  <img src="https://img.shields.io/badge/Godot-4.8_Standard-478cbf?style=flat-square&logo=godotengine&logoColor=white" alt="Godot 4.8" />
  <img src="https://img.shields.io/badge/GDScript-Static_Typed-355570?style=flat-square" alt="GDScript" />
  <img src="https://img.shields.io/badge/Weapons-5_%2B_1_Refinable-e63946?style=flat-square" alt="5+1 Refinable Weapons" />
  <img src="https://img.shields.io/badge/Bestiary-6_Enemies_%2B_1_Elite-ff6b35?style=flat-square" alt="6 Enemies + 1 Elite" />
  <img src="https://img.shields.io/badge/Relics-18_Build_Items-8e44ad?style=flat-square" alt="18 Relics" />
  <img src="https://img.shields.io/badge/Tests-1550_Passing-2e7d32?style=flat-square" alt="1550 Passing" />
  <img src="https://img.shields.io/badge/Seed_Stress-100k_Verified-1565c0?style=flat-square" alt="100k Seeds Verified" />
  <img src="https://img.shields.io/badge/Baseline-v0.3.0--m3a-c87d32?style=flat-square" alt="v0.3.0-m3a" />
</p>

</div>

---

## 🖼️ 实机画面画廊（M3A · 第一层完全体扩容与打击感 2.0）

### 1. 主标题页 · 三槽单机存档入口

<div align="center">
  <img src="docs/showcase/wuwang-title.png" alt="《烬火长歌》无妄坡主标题页" width="100%" />
</div>

### 2. 无妄关双金色挑战宝库门（≤ 5:00 疾行门 × ≥ 25 连杀无伤门）

<div align="center">
  <img src="docs/showcase/m3a-vaults.png" alt="《烬火长歌》无妄关双金色挑战宝库门" width="100%" />
</div>

### 3. 无妄坡巡夜图鉴 · 六种常驻特色怪 × 赤面石魁精英 × 磁吸魂晶

<div align="center">
  <img src="docs/showcase/m3a-bestiary.png" alt="《烬火长歌》七种敌人实战图鉴" width="100%" />
</div>

### 4. 三生祠 · 满配十八件三系构筑遗物图鉴

<div align="center">
  <img src="docs/showcase/m3a-relics.png" alt="《烬火长歌》十八件三系构筑遗物图鉴" width="100%" />
</div>

<details>
<summary><strong>展开查看：纵深高塔「浮灯楼」、三波伏魂阵、15 间比例舆图、五把武器实机与胡桃 128×96 动作/法线验证</strong></summary>

#### 浮灯楼纵深高塔 × 伏魂阵多波次刷怪 × 比例舆图
<div align="center">
  <img src="docs/showcase/m3a-tower.png" alt="浮灯楼纵深高塔" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m3a-wave.png" alt="伏魂阵多波次刷怪与地板尖刺" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m3a-atlas.png" alt="15 间比例舆图" width="100%" />
</div>

#### 五把主武器 × 往生纸伞实机对照
<div align="center">
  <img src="docs/showcase/wuwang-armory.png" alt="五把主武器与往生纸伞实机对照" width="100%" />
</div>

#### 赤面石魁精英弹反破韧
<div align="center">
  <img src="docs/showcase/wuwang-break.png" alt="赤面石魁精英弹反破韧实战" width="100%" />
</div>

#### 128×96 胡桃十五组动作双装束对照与 3D 法线动态光照
<div align="center">
  <img src="docs/showcase/courtyard-sheet.png" alt="胡桃 15 组动作与双装束对照" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/courtyard-layers.png" alt="本体与武器分层及左右灯笼法线受光验证" width="100%" />
</div>

</details>

---

## ✨ 已实装核心特性（M1 – M3A · `v0.3.0-m3a`）

### 1. 第一层「无妄坡」大地图与 6+1 怪物战术生态
- **多尺寸大地图（`15 ~ 19` 间房、`46 ~ 65` 名敌人）**：包含宽幅多层长廊「千篁廊」、纵深古楼高塔「浮灯楼」、3 波递进锁房「伏魂阵」、环境地板尖刺/鬼火地阵、平滑相机边界跟随与比例舆图，通过 **100,000 个随机种子**连通性与 60Hz 跳跃可达性压测。
- **6 种常驻怪 + 1 种重甲精英**：
  - **巡夜阴兵**（近战金 `!` 突进斩）、**幽冥灯灵**（浮空三发追踪鬼火，弹反一枚消全排）；
  - **荒冢骨弓**（高台猩红激光瞄准线狙击，可开伞反弹反杀）；
  - **赤煞扑翼**（空中成群盘旋俯冲蝠妖，极配挑空/折扇清群）；
  - **缚魂盾卫**（正面青铜鬼面盾弹刀冒火星，需化蝶穿背、空中落枪破盾或弹反盾击）；
  - **冥火咒师**（后排给友军套幽蓝减伤罩 + 脚下红梅地火柱预警，逼玩家切后排）；
  - **赤面石魁（精英）**（霸体红砸 + 可弹反破韧金扫）。

### 2. 打击感 2.0、胡桃招牌机制与 5+1 可精炼武器库
- **打击感 2.0**：敌人受击物理挤压回弹（Squash & Stretch）、盾牌格挡高频蓝白火花与“锵！”弹刀铁音、击杀脆顿帧与红梅爆散、**魂币/幽冥魂晶物理抛物线弹跳落地与靠近递升音阶磁吸拾取**、右上角实时 **无伤连杀计数 HUD**（开 E 压血绝不打断连杀），以及 20∶9 模态弹窗自动淡出底层触控按键。
- **双武器/副手槽 + 两级武器精炼（`+1 / +2`）与 5 种随机词缀**：护摩之杖、匣里灭辰、幽冥双蝶刃、赤梅折扇、往生镇魂镰 + 往生纸伞（373 项 128×96 胡桃官模分层资产零改动）；配 3 种战术副技能（蹦跳幽灵爆弹 / 往生鬼火灯笼 / 血梅引爆符）。
- **满配 18 件三系遗物与双金色挑战奖励门**：赤炎 6 / 幽冥 6 / 往生 6（含「往生堂七折券」锁 1 血反杀、「赤蝶火径」「红梅瘟疫」「三途鬼火」「替身纸人」等）；关底无妄关设立 **`≤ 5:00` 疾行宝库门** 与 **`≥ 25 连杀` 无伤赤蝶门** 及 S/A/B 评级结算。
- **三槽位单机双层存档**：支持局外永久档与局内断点续玩（含 1,550 次冷启动断点比对验证），原子写入 + `.bak` 备份 + 兼容旧 M2 存档。

---

## 🚀 本地运行与试玩

本机环境要求：**Godot 4.8 Standard**（默认路径 `D:\code\tools\godot\Godot_v4.8-stable_win64.exe`）。

- **直接试玩**：双击 [Play-Game.cmd](Play-Game.cmd)（推荐新开空槽试玩 **种子 `7729`** 体验完整 19 房大地图与三波伏魂阵）
- **打开编辑器**：双击 [Open-Editor.cmd](Open-Editor.cmd)
- **指定种子启动**：
  ```powershell
  & "D:\code\tools\godot\Godot_v4.8-stable_win64.exe" --path "D:\code\embersong" -- --seed=7729 --slot=3
  ```
- 详细键位与流程见 [M3A_PLAYTEST.md](M3A_PLAYTEST.md) 与 [M2_PLAYTEST.md](M2_PLAYTEST.md)。

---

## 🧪 自动化验证与压测（1,550 / 1,550 通过）

```powershell
$godot = "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe"
$root = "D:\code\embersong"

# 1. 全量 1,550 项无头自动化测试（M1-M2 1,039 + M3A 511）
& $godot --headless --path $root --script "res://tests/run_tests.gd"

# 2. 主场景 180 帧无头冒烟检查
& $godot --headless --path $root --quit-after 180

# 3. Vulkan Mobile 图形验收
& $godot --path $root --resolution 1280x720 --script "res://tests/render_art.gd"

# 4. 独立 10 万随机种子大地图连通与跳跃长测
& $godot --headless --path $root --script "res://tests/m2_stress.gd"
```

---

## 🗺️ 分阶段开发路线图

| 里程碑 | 目标与核心内容 | 状态 | 文档 / 施工单 |
| --- | --- | :---: | --- |
| **M1 – M1.6** | 60Hz 打击感练功房、弹性清单接口、大弧度刀光、112×84 巨幽灵、Blender 128×96 胡桃分层动作与真实法线（604 测试） | ✅ 已完成 | [CODEX_BLENDER_HUTAO_PROMPT.md](CODEX_BLENDER_HUTAO_PROMPT.md) |
| **M2** | 5+1 把武器库、3 副技能、无妄坡程序化地牢、诅咒宝箱、精英与断点续玩（+435 测试） | ✅ 已完成 | [CODEX_M2_PROMPT.md](CODEX_M2_PROMPT.md) |
| **M3A** | 第一层大地图（15～19 房 / 宽廊高塔）、6+1 怪物生态、打击感 2.0、+1/+2 武器词缀、18 遗物与双金色奖励门（+511 测试） | ✅ 已完成 | [CODEX_M3A_PROMPT.md](CODEX_M3A_PROMPT.md) |
| **M3.5** | **去玩具化 · 审美与构筑复杂度深度重构**：室内外差异化暗黑古风建筑地貌、前景视差竹影/体积月光/贴地夜雾、可砸穿脆裂地板与铁链攀爬、三色卷轴指数成长与跨装备异常状态联动协同（油/火/血梅/易伤/霜冻） | 🔜 下一阶段 | [CODEX_M3_5_CRAFT_PROMPT.md](CODEX_M3_5_CRAFT_PROMPT.md) |
| **M3B** | 关底双阶段 Boss「无妄煞影」、往生堂前厅据点、8 套胡桃装束衣柜、18 项显/隐藏成就、0～2 劫难度与跨端导出预设 | 📋 规划中 | [CODEX_M3B_PROMPT.md](CODEX_M3B_PROMPT.md) |

---

## ⚖️ 素材与合规说明

- 本项目为个人非商业性质的同人技术与独立游戏开发实践。
- 官方 MMD 模型原文件（`tools/blender_assets/hutao_mmd/`）、中间工程文件（`*.blend`、`*.pmx`、`*.pmd`）与本地验证输出（`tools/blender_assets/spike_out/`）均已在 [.gitignore](.gitignore) 中严格隔离，**绝不纳入本仓库提交或二次配布**。
