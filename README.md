<div align="center">

# 《烬火长歌》 · Embersong

**无妄夜竹，赤蝶燃锋。**

一款以《重生细胞 (Dead Cells)》级打击感、连贯多幕横版大长廊、近战/远程/防御三系双槽构筑、暗黑古风立体地貌与血月双阶段 Boss 战为核心的 **跨端单机 2D 像素动作肉鸽**（胡桃主题）<br />
采用 **Godot 4.8 (`mobile` 渲染器) · 强类型 GDScript · 60Hz 确定性帧逻辑 · 128×96 3D 转像素分层动作 · 真实 2D 法线动态光照**

<p>
  <a href="https://github.com/float-com/embersong/releases/tag/v0.3.2-m4e"><img src="https://img.shields.io/badge/Release-v0.3.2--m4e-c2410c?style=flat-square&logo=github" alt="Latest Release v0.3.2-m4e" /></a>
  <img src="https://img.shields.io/badge/Main-M4G_v325_Verified-2e7d32?style=flat-square" alt="Main M4G v325 Verified" />
  <img src="https://img.shields.io/badge/Godot-4.8_Standard-478cbf?style=flat-square&logo=godotengine&logoColor=white" alt="Godot 4.8" />
  <img src="https://img.shields.io/badge/Weapons-11_(5_Melee_%2B_3_Ranged_%2B_3_Guard)-7c3aed?style=flat-square" alt="11 Weapons (Melee + Ranged + Guard)" />
  <img src="https://img.shields.io/badge/Wings-Multi--Screen_Layout_4-b45309?style=flat-square" alt="Multi-Screen Continuous Wings" />
  <img src="https://img.shields.io/badge/Enemies-11_Variants_%2B_Blood_Moon_Boss-b91c1c?style=flat-square" alt="11 Enemy Variants + Blood Moon Boss" />
  <img src="https://img.shields.io/badge/Outfits-8_Unique_Skins-8e44ad?style=flat-square" alt="8 Unique Skins" />
  <img src="https://img.shields.io/badge/BGM-4_Original_Tracks-c0392b?style=flat-square" alt="4 Original BGM Tracks" />
  <img src="https://img.shields.io/badge/Tests-4539_Passing-2e7d32?style=flat-square" alt="4539 Passing" />
  <img src="https://img.shields.io/badge/Seed_Stress-100k_L3_%2B_4096_L4-1565c0?style=flat-square" alt="100k L3 + 4096 L4 Seeds Verified" />
</p>

</div>

---

## 📦 下载试玩（已发布 GitHub Release · `v0.3.2-m4e`）

> 无需安装 Godot 或任何开发环境，按平台直接下载即可开玩！<br />
> **版本说明**：当前公开 Release 为 `v0.3.2-m4e`；`main` 分支源码已推进至 **M4G（`v325` · 4,539 / 4,539 全绿）**，待真机覆盖升级与盲按签收后将同步发布 `v0.3.2-m4g` 正式 Release。

| 平台 / 交付物 | 下载链接 | 规格与说明 |
| --- | --- | --- |
| **Android 手机 / 平板安装包** | [⬇ 下载 Embersong-arm64.apk](https://github.com/float-com/embersong/releases/download/v0.3.2-m4e/Embersong-arm64.apk) | `50.73 MiB` · `0.3.2-m4e (v323)` · `arm64-v8a` · Android 7.0+ (API 24+) · 16 KB 页对齐 |
| **Windows 电脑免安装绿色版** | [⬇ 下载 Embersong-M4E-Windows-x64.zip](https://github.com/float-com/embersong/releases/download/v0.3.2-m4e/Embersong-M4E-Windows-x64.zip) | `60.43 MiB` · Windows x64 · 解压后双击 `Embersong.exe` 直接游玩（键鼠 / Xbox 手柄 / F9 触控模拟） |
| **M4E 完整通关录像（60 FPS 原声）** | [▶ 下载 / 观看 Embersong-M4E-60fps.mp4](https://github.com/float-com/embersong/releases/download/v0.3.2-m4e/Embersong-M4E-60fps.mp4) | `1600×720` · 60 FPS · 时长 `02:43` · 含 13 章节标记与原声 BGM |
| **发布页与校验清单** | [🔗 查看 v0.3.2-m4e Release 页面](https://github.com/float-com/embersong/releases/tag/v0.3.2-m4e) | 附 `SHA256SUMS-release.txt` 完整校验和与版本更新日志 |

---

## 🎬 最新实机录像（M4G 60 秒精华 · M4E 2 分 43 秒全程）

- **🔥 最新 M4G 60 秒 60 FPS 原声实机精华**（手机近景与新四键、三把新远程/防御武器、血月冷白锐星预警、新版胜/负双结算页）：[▶ 打开 docs/showcase/m4g/m4g-highlights.mp4](docs/showcase/m4g/m4g-highlights.mp4)
- **🎬 M4E 2 分 43 秒完整通关实录**：[▶ 60 FPS 原声高清版（Release）](https://github.com/float-com/embersong/releases/download/v0.3.2-m4e/Embersong-M4E-60fps.mp4) · [仓库轻量预览版](docs/showcase/m4e/embersong-m4e-clear.mp4)

<div align="center">
  <a href="docs/showcase/m4g/m4g-highlights.mp4" title="点击查看《烬火长歌》M4G 60 秒 60 FPS 原声实机精华录像">
    <img src="docs/showcase/m4g/15-result.png" alt="《烬火长歌》M4G 新版暗黑国风凯旋结算页与 60 秒实机精华入口" width="100%" />
  </a>
  <p><sub>▲ 点击上方预览 M4G 60 秒 60 FPS 精华实录（连弩直拾、神弓破冰、符镖追踪、梅心镜三矢反击、血月二阶段冷白锐星预警与真实胜/负双流程结算）</sub></p>
</div>

---

## 🖼️ 实机画面画廊（M4F – M4G 第一关终极打磨 · M4E 连贯长廊与新怪）

### 1. 手机《重生细胞》级近景比例、厚实暗砖地基与极简清爽 HUD（M4F）

<div align="center">
  <img src="docs/showcase/m4g/lens-1600.png" alt="20:9 手机 M4E vs M4F 近景构图对比：竖向 240px、脚底 80% 落点、暗砖地基与极简左上 HUD" width="100%" />
</div>

### 2. 近战 × 远程 × 防御三系双槽 · 5 把全新国风武器实拍（M4F – M4G）

<div align="center">
  <img src="docs/showcase/m4g/arsenal.png" alt="逐影连弩、落梅神弓、赤蝶符镖、玄铁镇狱盾、炽羽梅心镜五把新武器实战图鉴" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4g/12-guard.png" alt="玄铁镇狱盾早按格挡减伤 65%（100→93）与 13 帧宽窗完美弹反反震实拍对照" width="100%" />
</div>

### 3. 化蝶 80/80 必穿怪防回弹 × 武器收背与手脚交替灵动攀索（M4F）

<div align="center">
  <img src="docs/showcase/m4g/dash-boss.png" alt="化蝶穿背无妄煞影防回弹 6 帧连拍：零回弹直达背面" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4g/chain.png" alt="攀索重做 6 帧连拍：主副武器自动收背、手脚交替蹬链、停链随晃、下拉火花与链顶翻台" width="100%" />
</div>

### 4. 魂晶贴身直拾（0.10 s / 28 px）与 180/180 防隔墙阻断（M4G）

<div align="center">
  <img src="docs/showcase/m4g/01-crystal.png" alt="v324 vs v325 第 1512 帧贴身 4.26px 魂晶直拾对照：连弩与盾牌普通魂晶收率拉平至 91%" width="100%" />
</div>

### 5. 4:3 平板 Boss 缩放修复（`1.10× → 2.12×`）× 血月冷白锐星预警（M4G）

<div align="center">
  <img src="docs/showcase/m4g/05-tablet.png" alt="4:3 平板 Boss 极端站位对比：缩放从 1.10x 提升至 2.12x 并新增屏边居合与火柱倒计时提示" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4g/08-iai.png" alt="血月二阶段贴墙叠人对比：三连居合与瞬移背刺改用冷白核心+青金锐星闪光，与红梅火柱彻底区分" width="100%" />
</div>

### 6. 全新暗黑国风胜 / 负双主题结算页与真实败北遗财折算（M4F – M4G）

<div align="center">
  <img src="docs/showcase/m4g/17-defeat.png" alt="全新冷青灯火败北结算页：零击杀探路与含遗财折算（19→24）完整跨进程实拍" width="100%" />
</div>

### 7. 第一层「无妄坡」连贯多幕大长廊、四新怪生态与主封面（M4C – M4E）

<div align="center">
  <img src="docs/showcase/m4e/panoramas.png" alt="三条多幕连贯大长廊全景：望月渡 2688px、千篁廊 2720px、伏魂阵 1952px" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4e/bestiary.png" alt="狂焰山魈、掷岩山魈、赤焰灵泥、玄冰灵泥四新怪图鉴" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4d/phone-title.png" alt="电影级暗黑国风主封面与朱红鎏金开始游戏主按钮" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4c/outfits-8.png" alt="八套胡桃真差异化皮肤、分层饰品、独立画稿肖像与 Q 巨幽灵全景" width="100%" />
</div>

<details>
<summary><strong>展开查看：历史 M4E / M4D / M4C / M3B / M3.5 / M3A / M1.6 完整对比与界面画廊</strong></summary>

#### M4E 元素联动、补偿三跳、血月火柱与场景纵深对比
<div align="center">
  <img src="docs/showcase/m4e/elements.png" alt="赤焰灵泥自爆引燃冥油连锁 & 玄冰灵泥破壳碎冰实拍" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4e/jump.png" alt="望月渡 152px 长台补偿三跳六帧对照" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4e/pillars-compare.png" alt="M4D vs M4E 血月二阶段红梅地火柱重绘对比" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4e/gallery-compare.png" alt="M4D vs M4E 千篁廊平台暖金亮边与前景淡出对比" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4e/tower-compare.png" alt="M4D vs M4E 浮灯楼垂直索具纵深对比" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4e/hall-compare.png" alt="M4D vs M4E 往生堂前厅木梁明暗与接触影对比" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4e/skins-silhouettes.png" alt="八套皮肤手机视口远距轮廓核查" width="100%" />
</div>

#### M4C – M4D 皮肤联动封面、衣柜、前厅与设置
<div align="center">
  <img src="docs/showcase/m4c/cover-nether.png" alt="幽冥青焰皮肤联动主封面" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4c/wardrobe.png" alt="新版堂主衣柜动态试装" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4c/hall-wide.png" alt="重绘往生堂前厅全景" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m4d/phone-settings.png" alt="系统设置：固定/随手摇杆与视野模式切换" width="100%" />
</div>

#### M3B – M1.6 魂炉、兵器架、碑廊、地貌暗窖与胡桃 128×96 法线动作
<div align="center">
  <img src="docs/showcase/m3b/m3b-furnace.png" alt="往生魂炉五项永久成长" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m3b/m3b-archive.png" alt="无妄碑廊 18 项成就总览" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m351/m351-inside-crypt.png" alt="真实下沉暗窖与三色威力卷轴" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/m3a-vaults.png" alt="无妄关双金色挑战宝库门" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/courtyard-sheet.png" alt="胡桃 15 组动作与双装束对照" width="100%" />
</div>
<div align="center">
  <img src="docs/showcase/courtyard-layers.png" alt="本体与武器分层及左右灯笼法线受光验证" width="100%" />
</div>

</details>

---

## ✨ 已实装核心特性（M1 – M4G · 第一大关终极打磨完成）

### 1. 近战 × 远程 × 防御三系双槽架构（共 11 把差异化武器）
- **弹反归属与动态副手键**：**仅当手中装备防御类武器时启用精准弹反**；副手装备远程武器时直接变为「射击」键（带《重生细胞》式弹药格、脱手自动回弹与击杀即时返弹），双近战则为「副攻」，彻底消除多余按钮；键鼠支持 `J/K` 或左/右键直出双槽，手柄支持 `X/RB`。
- **5 把主近战 / 中距武器**：护摩之杖、匣里灭辰、幽冥双蝶刃、赤梅折扇（三段折返）、往生镇魂镰。
- **3 把全新国风远程武器（`src/entities/projectiles/ranged_volley.gd`）**：
  - **逐影连弩（`8 发`）**：快射走射/空射，命中带血梅香、灼烧或冥油的目标必暴；
  - **落梅神弓（`5 发`）**：短蓄势金红聚光与拉弦音，射出高速贯穿火箭（距 ≥96 px 或贯穿第 2 目标起必暴），可直接击碎玄冰灵泥冰壳；
  - **赤蝶符镖（`双镖 ×6 组`）**：极速微追踪双发飞镖，同目标连中第 3 镖必暴并有概率附着血梅香。
- **3 把国风防御武器（`src/entities/player/guard_arts.gd`）**：
  - **往生纸伞**：11 帧精准招架、2.5× 弹幕反射、子弹时间、1.5 s 下次主手必暴 + **独占空中撑伞滑翔**；
  - **玄铁镇狱盾**：**13 帧宽窗** + 早按举盾未踩完美帧仍享 **65% 格挡减伤**，完美弹反引爆古铜震荡波强力击飞撞墙并大幅削韧；
  - **炽羽梅心镜**：11 帧精准招架、**3.0× 弹幕反射**，完美弹反瞬间叠 **2 层血梅香**、迸射 **3 枚追踪幽冥火矢**并额外回 **18 点安神能量**。
- 往生堂兵器架支持全武器特性预览（清晰标注 `含空中滑翔 / 将失去空中滑翔`、`13 帧宽窗 · 早按格挡减伤 65%`、`双镖 ×6 组`）与开局零门槛试用。

### 2. 手机《重生细胞》级近景比例、右手新四键、化蝶穿怪与灵动攀索
- **手机近景构图与极简 HUD（`src/ui/mobile_vitals.gd`）**：新增 `camera_framing`（`auto / mobile_close / standard`），手机端默认竖向 `240 px` 视口（胡桃占屏提升至 `~21%–25%`）、脚底稳落屏高 `80%` 并补足 `32 世界像素` 厚暗砖地基；纯触控模式将左上 HUD 压缩至 `≤16%` 屏高并自动隐藏底部重复四格栏（保留手柄混输底栏）。
- **右手肌肉记忆四键 + 2 帧触控保护**：右下核心主位 = **攻击**、正上方 = **跳**（带两格余跳弧标与补偿三跳 `159–161 px`）、攻击左侧 = **化蝶**、内弧 = **副手武器/弹反**；经过 `24,480` 组跨比例安全区扫描最小净距 `24.27 px`；启用触控主手近战首段前 2 帧化蝶抢断兜底，同时保持固定/随手双摇杆与过门第 1 帧不断步。
- **化蝶 80/80 必穿怪防回弹（`src/entities/player/dash_phase.gd`）**：`86 px` 穿距 + 最长 `0.14 s` 重叠脱离保护 + 靠墙敌体反推补偿，`80/80` 双向多敌穿出、`72/72` 迎面冲锋无伤、`0` 反向回弹且绝不穿实体墙。
- **武器收背与手脚交替攀索（`src/entities/player/climb_motion.gd`）**：零改动 373 项受保护基础精灵，运行时自动收背主副武器并重绘世界像素手脚按每 `17 px` 位移交替抓链蹬踏、停链随铁链同步微晃、下拉速降迸发暗金火花与 `0.14 s` 链顶流畅翻台。

### 3. 第一层「无妄坡」连贯多幕大长廊、11 种怪物与魂晶直拾防穿墙
- **连贯多幕大长廊（`layout = 4` · `src/core/wuwang_wings.gd`）**：9 个体量丰满的连贯大区，含 **望月渡（2,560–2,880 px · 4 幕）**、**千篁廊（2,560–2,880 px · 4 幕）**、**伏魂阵（1,920–2,160 px · 3 幕）** 与浮灯楼、无妄关双金门、忌火龛、悬灯栈、海灯密室、赤面岩；每局 66–67 名敌人，全 11 种怪（含丘丘风 **狂焰山魈 / 掷岩山魈** 与史莱姆风 **赤焰灵泥 / 玄冰灵泥** 及爆燃/碎冰元素联动），100% 兼容旧版 `layout 1/2/3` 存档。
- **魂晶贴身直拾 + 180/180 防隔墙阻断（`src/world/spirit_pickup.gd`）**：魂晶生成满 `0.10 s` 且距离 `≤ 28 px` 视线畅通即可贴身直拾（根治高速推进擦肩漏捡），常规落地吸附 `0.35 s` / 保留 `112 px` 半径并全程做 `Layers.WORLD` 遮挡检测（墙/地板/未破暗窖石板 `180/180` 阻断，两批 20 个随机种子验证连弩与盾牌收率均达 `~91%` 且零穿吸/零重计），出口门旁轻提示本房余晶。

### 4. 血月双阶段 Boss「无妄煞影」、4:3 平板镜头、暗黑国风结算页与四首原创 BGM
- **4:3 平板极端站位修复 & 血月冷白锐星预警（`boss_arena.gd` / `boss_wuwang.gd` / `plum_fire.gd`）**：Boss 动态拉远设硬上限 `MAX_VIEW_H = 339 px`（4:3 最低缩放由 `1.10×` 提至 `2.12×`，12,432 组站位零遗漏），超距时屏边显示 Boss 招式与火柱倒计时箭头；可弹反三连居合与瞬移背刺改用高反差**冷白核心 + 青金锐星闪光**与红印冲锋/重绘红梅地火柱彻底区分，火柱进入右下按钮区时按钮底图自然压低至 `0.22`。
- **全新暗黑国风胜 / 负双主题结算页（`src/ui/settlement_panel.gd`）**：胡桃当前皮肤高清立绘 + 台词气泡 + 朱砂/鎏金评级印章（`零伤赤蝶` 明确标示 `Boss 战零受击`）+ 5 枚核心战绩瓷片 + 智能去零斩获展卡 + 魂晶胶囊账单 + 朱红鎏金立体主钮；支持 120 组多比例防叠字与真实战斗败北/遗财折算闭环。
- **完整肉鸽局外成长**：重绘往生堂前厅 6 座互动站点、往生魂炉 5 项永久成长（满级 715 魂晶）、0～2 劫进阶挑战、**8 套全维度真差异化皮肤**、**18 项成就（10 显 + 8 隐）**、**4 首原创循环国风 BGM（2.41 MiB）** 与三槽防覆写双层存档。

---

## 🚀 本地源码运行与开发

本机环境要求：**Godot 4.8 Standard**（默认路径 `D:\code\tools\godot\Godot_v4.8-stable_win64.exe`）。

- **直接试玩**：双击 [Play-Game.cmd](Play-Game.cmd)（最新完整验收记录见 [M4G_PLAYTEST.md](M4G_PLAYTEST.md) 与 [M4F_PLAYTEST.md](M4F_PLAYTEST.md)）。
- **打开编辑器**：双击 [Open-Editor.cmd](Open-Editor.cmd)。
- **跨端发布配置**：[export_presets.cfg](export_presets.cfg) 已打通 Windows `x86_64` 与 Android `arm64-v8a`（`v325` · 16 KiB ELF 对齐 · AAPT2 `0` 诊断 · 372 基础帧无损打包 · `0` 官模泄漏）。

---

## 🧪 自动化验证与压测（4,539 / 4,539 通过）

建议在隔离 `%APPDATA%` / `%TEMP%` 与独立 `EMBERSONG_SETTINGS_PATH` 环境下运行，绝不触碰正式玩家存档与 `user://settings.cfg`：

```powershell
$godot = "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe"
$root = "D:\code\embersong"
$iso = Join-Path $env:TEMP ("embersong-verify-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $iso | Out-Null
$origApp = $env:APPDATA
$origTmp = $env:TEMP
$origCfg = $env:EMBERSONG_SETTINGS_PATH
$env:APPDATA = Join-Path $iso "appdata"
$env:TEMP = Join-Path $iso "temp"
$env:TMP = $env:TEMP
$env:EMBERSONG_SETTINGS_PATH = Join-Path $iso "settings.cfg"
$env:EMBERSONG_PREVIEW_OUT = Join-Path $iso "preview"
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:TEMP,$env:EMBERSONG_PREVIEW_OUT | Out-Null
try {
    # 1. 全量 4,539 项无头自动化断言（M1-M4E 3,556 + M4F 898 + M4G 85）
    & $godot --headless --path $root --script "res://tests/run_tests.gd"

    # 2. 主场景 180 帧无头冒烟检查
    & $godot --headless --path $root --quit-after 180

    # 3. 旧版 layout=3 10 万随机种子回归 + 1,408 武器挂点（2,180,947 状态）
    & $godot --headless --path $root --script "res://tests/m2_stress.gd"

    # 4. 新版 layout=4 多幕大长廊 4,096 种子实体可达性与 11 怪覆盖压测（45,056 状态）
    & $godot --headless --path $root --script "res://tests/m4e_stress.gd"

    # 5. Vulkan Forward Mobile 完整图形验收
    & $godot --path $root --resolution 1280x720 --script "res://tests/render_art.gd"
} finally {
    $env:APPDATA = $origApp
    $env:TEMP = $origTmp
    $env:TMP = $origTmp
    $env:EMBERSONG_SETTINGS_PATH = $origCfg
}
```

> **平台验证边界**：Windows 桌面（含独立发布 `.exe` Vulkan 冒烟）、M4E/M4F 跨版本旧档恢复（32 地图 + 120 动作 + 28 原版断点）、键鼠、模拟手柄与 20:9 / 21:9 / 4:3 模拟触控已全部通过自动化与实机核验；Android `arm64-v8a` APK（`v325`）已通过同证书升级链、16 KiB 对齐与零泄漏审计，实体手机/平板覆盖升级、双拇指盲按与 15 分钟持续游玩正在真机复测中。

---

## 🗺️ 分阶段开发路线图

| 里程碑 | 目标与核心内容 | 状态 | 文档 / 施工单 |
| --- | --- | :---: | --- |
| **M1 – M1.6** | 60Hz 打击感练功房、弹性清单接口、大弧度刀光、112×84 巨幽灵、Blender 128×96 胡桃分层动作与真实法线 | ✅ 已完成 | [CODEX_BLENDER_HUTAO_PROMPT.md](CODEX_BLENDER_HUTAO_PROMPT.md) |
| **M2** | 5+1 把武器库、3 副技能、无妄坡程序化地牢、诅咒宝箱、精英与断点续玩 | ✅ 已完成 | [CODEX_M2_PROMPT.md](CODEX_M2_PROMPT.md) |
| **M3A** | 第一层大地图（15～19 房 / 宽廊高塔）、6+1 怪物生态、打击感 2.0、+1/+2 武器词缀、18 遗物与双金色奖励门 | ✅ 已完成 | [CODEX_M3A_PROMPT.md](CODEX_M3A_PROMPT.md) |
| **M3.5 – M3.5.3** | 暗黑古风地貌、真实下沉暗窖与铁链/跳台双回程、三色卷轴与异常联动、夜行市重铸炉、全入口统一存档保护与实体阻挡通路验证 | ✅ 已完成 | [CODEX_M3_5_CRAFT_PROMPT.md](CODEX_M3_5_CRAFT_PROMPT.md) · [M3_5_2_PLAYTEST.md](M3_5_2_PLAYTEST.md) |
| **M3B（M3B.1 – M3B.4）** | **关底双阶段 Boss「无妄煞影」**、往生堂前厅 6 站与 5 项魂炉成长、0～2 劫难度与双精英、8 套胡桃装束、18 项显/隐藏成就、独立设置与三槽管理、全链路存档防覆写与双主混输 HUD | ✅ 已通过验收 | [CODEX_M3B_PROMPT.md](CODEX_M3B_PROMPT.md) · [M3B_PLAYTEST.md](M3B_PLAYTEST.md) · [M3B_4_PLAYTEST.md](M3B_4_PLAYTEST.md) |
| **M4B** | Windows 64 位绿色包与 Android `arm64-v8a` 签名 APK 构建与零泄漏审计、平板 `1.30×` 触控与浮动摇杆修复、内嵌 SIL OFL `Noto Sans SC` 安卓中文兜底字体 | ✅ 已通过验收 | [m4b_export_checks.gd](tests/m4b_export_checks.gd) |
| **M4C** | **电影级主封面与皮肤联动**、**8 套皮肤真差异化**、前厅重绘、Boss 精修与顶部血条零遮挡、4 首原创国风 BGM 与音效强化（**2,593 / 2,593**） | ✅ 已通过验收 | [CODEX_M4C_PROMPT.md](CODEX_M4C_PROMPT.md) · [M4C_PLAYTEST.md](M4C_PLAYTEST.md) |
| **M4D** | **真机移动端体验重构**：朱红鎏金主封面 CTA、全 UI 音效与墨韵转场、二段跳爬台物理修复、手机触控大钮按场景精简、**固定/随手双摇杆自选**（**3,126 / 3,126**） | ✅ 已通过验收 | [CODEX_M4D_MOBILE_UX_PROMPT.md](CODEX_M4D_MOBILE_UX_PROMPT.md) · [M4D_PLAYTEST.md](M4D_PLAYTEST.md) |
| **M4E** | **第一层大长廊重构（`v0.3.2-m4e` Release）**：**连贯多幕横版大长廊（`layout = 4`）**、**补偿三跳与过门无缝摇杆**、**双生态 4 新怪（冥面山魈 / 元素灵泥）**、重绘血月红梅地火柱与平台亮边（**3,556 / 3,556**） | ✅ 已发布 | [CODEX_M4E_MASTER_PROMPT.md](CODEX_M4E_MASTER_PROMPT.md) · [M4E_PLAYTEST.md](M4E_PLAYTEST.md) |
| **M4F** | **第一关真机极致体验重构（`v324`）**：**手机近景比例（`240 px`）与极简清爽 HUD**、**右手四键肌肉记忆重排**、**化蝶 80/80 必穿怪防回弹**、**三系双槽 5 把新武器（逐影连弩 / 落梅神弓 / 赤蝶符镖 / 玄铁镇狱盾 / 炽羽梅心镜）**、**武器收背手脚交替攀索**、**暗黑国风胜/负双结算页**（**4,454 / 4,454**） | ✅ 已通过验收 | [CODEX_M4F_POLISH_PROMPT.md](CODEX_M4F_POLISH_PROMPT.md) · [M4F_PLAYTEST.md](M4F_PLAYTEST.md) |
| **M4G** | **第一关发布前精准收尾（`v325`）**：**魂晶贴身直拾（0.10 s / 28 px）+ 180/180 防隔墙阻断（20 种子定型 112 px）**、**4:3 平板 Boss 最低缩放提至 `2.12×` 与屏边预警**、**血月三连居合冷白锐星预警与按钮避让**、兵器架滑翔/格挡提示、2 帧触控化蝶抢断、端到端真实败北全链路实录与落枪时限去抖动（**4,539 / 4,539**） | ✅ 工程通过（真机终测中） | [CODEX_M4G_PROMPT.md](CODEX_M4G_PROMPT.md) · [M4G_PLAYTEST.md](M4G_PLAYTEST.md) |
| **M4A** | 第二大关新生物群落、关间「往生驿站」、4～5 种高阶新敌人与二号双阶段关底 Boss（完整双大关肉鸽循环） | 📋 规划中 | 待立项 |

---

## ⚖️ 素材与合规说明

- 本项目为个人非商业性质的同人技术与独立游戏开发实践。
- 官方 MMD 模型原文件（`tools/blender_assets/hutao_mmd/`）、中间工程文件（`*.blend`、`*.pmx`、`*.pmd`）与本地验证输出（`tools/blender_assets/spike_out/`）均已在 [.gitignore](.gitignore) 中严格隔离，**绝不纳入本仓库提交或二次配布**。
