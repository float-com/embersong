<div align="center">

# 《烬火长歌》 · Embersong

**无妄夜竹，赤蝶燃锋。**

一款以《重生细胞 (Dead Cells)》级打击感与暗夜像素光影为标杆的 **跨端单机 2D 像素动作肉鸽**（胡桃主题）<br />
采用 **Godot 4.8 (`mobile` 渲染器) · 强类型 GDScript · 60Hz 确定性帧逻辑 · 128×96 3D 转像素分层动作 · 真实 2D 法线动态光照**

<p>
  <img src="https://img.shields.io/badge/Godot-4.8_Standard-478cbf?style=flat-square&logo=godotengine&logoColor=white" alt="Godot 4.8" />
  <img src="https://img.shields.io/badge/GDScript-Static_Typed-355570?style=flat-square" alt="GDScript" />
  <img src="https://img.shields.io/badge/Renderer-Mobile_2D_Lights_%2B_HDR-e63946?style=flat-square" alt="Mobile Renderer" />
  <img src="https://img.shields.io/badge/Sprites-128x96_Layered_%2B_Normals-ff6b35?style=flat-square" alt="128x96 Layered Sprites" />
  <img src="https://img.shields.io/badge/Tests-604_Passing-2e7d32?style=flat-square" alt="604 Passing" />
  <img src="https://img.shields.io/badge/Baseline-v0.1.6--m1.6-c87d32?style=flat-square" alt="v0.1.6-m1.6" />
</p>

</div>

---

## 🖼️ 实机画面与动作画廊（M1.6 基线）

### 1. 无妄坡练功庭院 · 实机战斗全景

- 涵盖 **护摩之杖三连（前冲平刺 / 挑空回扫 / 赤炎贯刺）**、**空中赤炎落枪地裂**、**往生纸伞完美招架弹反（子弹时间 + 径向冲击波）**、**彼岸蝶舞压血强化** 与 **112×84 高精原生像素密度「安神秘法」巨幽灵横扫**。

<div align="center">
  <img src="docs/showcase/courtyard-combat.png" alt="《烬火长歌》无妄坡练功庭院 M1.6 实机战斗全景" width="100%" />
</div>

### 2. 128×96 十五组动作与实时八槽换装对照（往生堂堂主 × 宿雪桃红）

- 全套 **15 组动作、88 帧** 脚底锁定 `y = 88`，一套索引像素底图配合 `palette_swap.gdshader` 实时切换全部装束配色，同时保留面容、梅花瞳与肤色原色。

<div align="center">
  <img src="docs/showcase/courtyard-sheet.png" alt="《烬火长歌》胡桃 15 组动作与双装束对照" width="100%" />
</div>

### 3. 本体/武器分层渲染 + 真实 3D 法线动态光照验证

- 胡桃本体、护摩之杖与往生纸伞同机位分层渲染（带 Holdout 真实前后遮挡）并配对导出真实视图空间法线图（`*_n.png`）；无妄坡红灯笼位于左/右侧时自动产生真实立体受光变化。

<div align="center">
  <img src="docs/showcase/courtyard-layers.png" alt="《烬火长歌》本体与武器分层及左右灯笼法线受光验证" width="100%" />
</div>

---

## ✨ 已实装核心特性（M1 – M1.6 · `v0.1.6-m1.6`）

### 1. 《重生细胞》级核心手感与战斗框架（60Hz 确定性物理）
- **丝滑平台操控**：常态 `188 px/s` / 蝶舞 `220 px/s`、非对称重力（上升 `980` / 下落 `1540`）、二段跳与松键削顶、蹬墙滑/蹬墙跳、纸伞空中滑翔、单向木台 `S + 空格` 下穿。
- **手感宽容三大件**：土狼时间 `100 ms`、跳跃缓冲 `120 ms`、动作预输入缓冲 `150 ms`。
- **强反馈打击感（Juice）**：
  - 化蝶闪避 `0.28 s` 无敌帧且**强制取消攻击后摇**；
  - 轻击 `35 ms` / 重击 `65 ms` / 大招 `100 ms` / 完美招架 `110 ms` 差异化顿帧 + 弹反 `0.25×` 子弹时间（`0.14 s`）+ 径向扭曲冲击波 Shader + 方向性震屏；
  - 强击退**撞墙眩晕**（横向速度 `≥ 190 px/s` 撞墙追加 `25%` 伤害并眩晕 `1.0 s`）；
  - 经典 **橙血反击（Rally）**：受击后 `2.8 s` 内反击命中最高吸回 `70%` 受损血量。

### 2. 胡桃灵魂机制与独立刀光/大招演出
- **护摩之杖三连 + 空中赤炎落枪**：独立大跨度赤炎像素刀光层（焰矛穿刺、弯月回扫、双螺旋贯刺、流星火柱与双侧地裂）。
- **往生纸伞完美招架**：`183 ms` 招架窗，反弹远程鬼火 `2.5×` 伤害或眩晕近战 `1.4 s`、重置招架 CD、充能 `+20` 大招能量、并令 `1.5 s` 内下一击必暴。
- **彼岸蝶舞（E）**：消耗当前 `25% HP`（最低留 1 HP，不产生橙血），开启 `8 s` 赤炎强化（火伤 `+45%`、攻击范围 `+20%`、刀光与点光增强、击杀续时），化蝶穿怪施加 **「血梅香」**（最高 3 层、每 `1.5 s` 跳伤）。
- **血之灶火（被动）**：`HP ≤ 50%` 时火伤 `+33%`、攻速 `+12%`、贯刺与落枪必暴（`1.6×` 金字），屏幕四周浮现赤焰呼吸暗角。
- **安神秘法（Q）**：满 `100` 能量召唤 **112×84、10 帧 1:1 原生像素密度** 炽焰巨幽灵横扫清屏并按目标数回血（半血以下增伤 `+40%` 且单目标回血翻倍 `8% → 16%`）。

### 3. 架构、换装、三端输入与单机存档
- **清单驱动弹性精灵架构（`player_manifest.json`）**：支持任意画布尺寸、脚底锚点、世界缩放、单动作热替换、8 槽语义调色板换装与 `weapon_layers` / `weapon_anchors` / `grip_anchors` / `wrist_anchors` 多武器挂点，移除外部资产时无缝回退内置 48×48 程序帧。
- **三端统一输入**：原生支持 **键鼠 / Xbox·PS·Switch 手柄 / 手机平板多点触控**（动态浮动左摇杆 + 右侧弧形按键 + Safe Area 适配），PC 端按 `F9` 可随时呼出触控预览调试。
- **三槽位单机双层存档（`save_manager.gd`）**：分离局外永久存档（`slot_N_meta.json`）与局内断点续玩档（`slot_N_run.json`），采用临时文件原子写入 + `.bak` 自动备份与 schema 版本校验。
- **零外部依赖合成音效（`sfx_synth.gd`）**：预合成 12 类分层 PCM 打击与环境音效，并支持外部 `assets/audio/` 自动覆盖。

---

## 🚀 本地运行与试玩

本机环境要求：**Godot 4.8 Standard**（默认路径 `D:\code\tools\godot\Godot_v4.8-stable_win64.exe`）。

- **直接试玩**：双击根目录 [Play-Game.cmd](Play-Game.cmd) 进入无妄坡练功庭院
- **打开编辑器**：双击根目录 [Open-Editor.cmd](Open-Editor.cmd)

### 常用键位（完整全平台键位见 [M1_PLAYTEST.md](M1_PLAYTEST.md)）

| 操作 | 键鼠 | 手柄（Xbox） | 说明 |
| --- | --- | --- | --- |
| 移动 / 下穿木台 | `WASD` / 方向键、`S + 空格` | 左摇杆、`下 + A` | 支持土狼跳、二段跳、蹬墙跳 |
| 跳跃 / 纸伞滑翔 | `空格`（下落按住滑翔） | `A` | 短按自动削顶 |
| 护摩三连 / 空中落枪 | `J` 或左键 / 空中 `S + J` | `X` / 空中 `下 + X` | 强击退可触发撞墙眩晕 |
| 往生纸伞完美招架 | `K` 或右键 | `RB` | 敌人闪金 `!` 瞬间触发弹反 |
| 化蝶闪避 | `Shift` 或 `L` | `B` | 穿怪无敌帧 + 强制取消后摇 |
| 彼岸蝶舞 / 安神秘法 | `E` / `Q` | `LB` / `Y` | 压血强化与巨幽灵清屏回血 |
| 练功房快捷调试 | `C` 换装 · `H` 压血 45% · `G` 满大招 · `R` 重置 · `F` 存断点 · `F9` 触控预览 | — | 推荐连招：`R → H → G → E → Shift → Q` |

---

## 🧪 自动化验证与测试（604 / 604 通过）

```powershell
# 1. 全量无头自动化测试（核心数学、存档、清单、实体、分层武器与法线共 604 项断言）
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --script "res://tests/run_tests.gd"

# 2. 主场景 180 帧无头启动冒烟检查
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --quit-after 180

# 3. Vulkan Mobile 图形验收（88 对双装束帧、闪白共存与 12 组法线方向验证）
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --path "D:\code\embersong" --resolution 1280x720 --script "res://tests/render_art.gd"
```

---

## 🗺️ 分阶段开发路线图

| 里程碑 | 目标与核心内容 | 状态 | 文档 / 施工单 |
| --- | --- | :---: | --- |
| **M1** | 60Hz 核心打击感练功房、护摩/纸伞、8 槽换装 Shader、三端输入与三槽双存档地基（303 测试） | ✅ 已完成 | [CODEX_M1_PROMPT.md](CODEX_M1_PROMPT.md) |
| **M1.5** | 清单驱动弹性精灵接口、大跨度赤炎刀光弧影层、112×84 同密度高精大招巨幽灵（+181 测试） | ✅ 已完成 | [CODEX_M1_5_PROMPT.md](CODEX_M1_5_PROMPT.md) |
| **M1.6** | Blender 4.2 LTS 128×96 胡桃分层动作（372 PNG）、定制 3D 护摩/纸伞与真实法线接入（+120 测试） | ✅ 已完成 | [CODEX_BLENDER_HUTAO_PROMPT.md](CODEX_BLENDER_HUTAO_PROMPT.md) |
| **M2** | 5+1 把差异化武器库、3 个战术副技能、无妄坡程序化地牢（100 种子 BFS 校验）、3 类敌人/精英与局内断点续玩 | 🔜 下一阶段 | [CODEX_M2_PROMPT.md](CODEX_M2_PROMPT.md) |
| **M3** | 往生堂安全据点、8 套胡桃装束、18 项显/隐藏成就、18 个三系词条、双阶段 Boss「无妄煞影」与跨端导出预设 | 📋 规划中 | [CODEX_M3_PROMPT.md](CODEX_M3_PROMPT.md) |

---

## 📁 项目结构与文档导航

```text
embersong/
├─ project.godot                     # Godot 4.8 工程配置（mobile 渲染器、60Hz、1280×720）
├─ GAME_DESIGN_SPEC.md               # v2.0 完整分阶段游戏策划与架构规格书
├─ M1_PLAYTEST.md                    # 试玩指南、完整键位与打击感帧数据核对表
├─ assets/
│  ├─ shaders/                       # palette_swap / hit_flash / afterimage / shockwave / low_hp_vignette
│  ├─ sprites/                       # player_manifest.json、128×96 分层精灵与法线图、HUD 立绘
│  └─ scenery/                       # 无妄坡月夜远景
├─ src/
│  ├─ autoload/                      # game_events / hitstop_manager / input_router / sfx_synth / save_manager
│  ├─ core/                          # 零渲染依赖纯逻辑（物理常量、帧表、伤害/词条公式、武器与装束库）
│  ├─ art/                           # 清单加载器、刀光特效、大招巨幽灵、庭院与程序兜底绘制
│  ├─ entities/                      # 胡桃控制器、小幽灵跟班、敌人与鬼火弹幕
│  ├─ world/                         # 无妄坡练功庭院与暗夜氛围光影
│  └─ ui/                            # 高清 HUD、移动端触控层与字体工具
├─ tests/                            # 604 项零依赖无头与图形自动化验收套件
├─ tools/
│  ├─ blender_pipeline/              # 可复现 Blender 4.2 分层渲染与法线烘焙管线（详见其 README）
│  └─ blender_assets/                # 验证脚本（原始模型目录受 .gitignore 严格隔离）
└─ docs/showcase/                    # README 实机展示画廊
```

---

## ⚖️ 素材与合规说明

- 本项目为个人非商业性质的同人技术与独立游戏开发实践。
- 官方 MMD 模型原文件（`tools/blender_assets/hutao_mmd/`）、中间工程文件（`*.blend`、`*.pmx`、`*.pmd`）与本地验证输出（`tools/blender_assets/spike_out/`）均已在 [.gitignore](.gitignore) 中严格隔离，**绝不纳入本仓库提交或二次配布**。
- 关于 Blender 本地重烘与锚点/法线复核流程，请参阅 [tools/blender_pipeline/README.md](tools/blender_pipeline/README.md)。
