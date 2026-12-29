你现在承接 **《烬火长歌》 (`Embersong` / `D:\code\embersong`)** 的 **M1.6 正式胡桃官模 Blender 像素动作管线落地任务**：基于已完成验证的 Blender 4.2.23 LTS 环境与 `胡桃.pmx` 官模，输出 **`128×96` 英雄侧身像素序列帧 + 真实 3D 法线贴图 + 8 槽调色板换装编码 + 分图层 3D 护摩之杖/往生纸伞 + 完整 `player_manifest.json`**，无缝接入 M1.5 刚完成的清单驱动引擎接口。

请先完整阅读以下现成文件，严格对齐真实接口与路径：
- `src/art/player_manifest.gd`（严格遵守 `schema_version = 1` 与 `weapon_anchors` 规范）
- `src/art/procedural_pixel_factory.gd`
- `src/core/outfit_catalog.gd` 与 `assets/shaders/palette_swap.gdshader`（8 槽编码规则）
- `src/entities/player/player_controller.gd`
- `tools/blender_assets/spike_import_and_render.py` 与 `tools/blender_assets/spike_out/spike_report.json`

---

## 一、已拍板锁定的环境与规格（严禁偏离或重下环境）

1. **已就绪的本机工具与模型路径（直接使用，无需重新下载）**：
   - Blender：`D:\code\tools\blender\blender-4.2.23-windows-x64\blender.exe`（已安装并启用官方 `bl_ext.user_default.mmd_tools` v4.5.14）
   - 官方模型：`D:\code\embersong\tools\blender_assets\hutao_mmd\胡桃.pmx`（已验证 294 骨骼、21 本体材质、6/6 贴图无缺失）
   - 验证 `.blend` 基座：`D:\code\embersong\tools\blender_assets\hutao_spike.blend`
   - Python（含 Pillow 12.3）：`C:\Users\24042\AppData\Local\Programs\Python\Python312\python.exe`
   - Godot 4.8 控制台：`D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe`
2. **合规与版权红线**：
   - 绝对禁止把 `tools/blender_assets/hutao_mmd/` 内的 `.pmx`/贴图或 `*.blend` 移出 `.gitignore` 保护区或提交进仓库；
   - **不要替我执行 `git commit` 或 `git push`**。
3. **已拍板的画布与渲染规范**：
   - **画布尺寸**：**`128 × 96`** 像素
   - **脚底锚点**：**`foot_anchor = [64, 88]`**（每帧脚底严格贴合 `y = 88`，切换动作零跳脚）
   - **世界缩放**：`world_scale ≈ 0.58 ~ 0.64`（在 `288px` 纵视野的练功庭院中让胡桃视觉站高约 `45~48` 世界像素，与木桩、巡夜阴兵、灯笼栏杆比例自然协调，同时享有 `128×96` 的高精细剪影！）
   - **像素化方式（方式 A）**：直接低分辨率渲染关闭抗锯齿（`filter_size = 0.01`, `samples = 1`, `film_transparent = True`, `view_transform = 'Standard'`），**确保边缘干脆、零半透明灰边**；
   - **机位微调**：正交侧视为主、向镜头轻偏 **`14° ~ 18°` 英雄斜角**（既保持《重生细胞》凌厉横版奔跑/弓步挥枪剪影，又清晰露出乾坤泰山帽红梅徽、精致侧颜与双马尾层次）。

---

## 二、核心技术方案：胡桃本体 + 定制 3D 护摩/纸伞「分图层渲染」

为同时满足「**护摩之杖帅到顶配**」与「**M2 轻松扩展多把不同武器而不重渲胡桃**」，采用**分图层 + 手骨锚点架构**：

### 1. Blender 内程序化定制低模 3D「护摩之杖」与「往生纸伞」（方案 A）
- 在 `tools/blender_pipeline/weapon_meshes.py` 中用 Blender Python 按像素可读性精准建模（棱角锐利、比例略微夸张以保证 `128×96` 像素下极高辨识度）：
  - **护摩之杖**：赤金菱形双翼护手 + 炽红发光枪尖 + 暗红玄纹长杆 + 枪尾短红穗，挂接至胡桃右手手腕骨（`右手首` / `右ダミー`），材质分配至 `slot 6 (HEAT)` 与 `slot 4 (TRIM)`；
  - **往生纸伞**：朱红金边古风油纸伞（撑开态用于 `parry` 招架与 `glide` 滑翔），挂接至左手手腕骨（`左手首` / `左ダミー`），材质分配至 `slot 1 (EMBLEM)` 与 `slot 4 (TRIM)`。
- **支持未来外部替换**：若后续在 `tools/blender_assets/hutao_mmd/` 放入护摩 `.pmx` 则可扩展加载，当前直接使用脚本定制低模即可。

### 2. 分图层导出 + 精确手骨 2D 锚点（每帧自动产出）
编写可复现总脚本 `tools/blender_pipeline/render_hutao_pipeline.py`（配合 `pose_library.py`、`weapon_meshes.py`、`compositor.py`），对全部 **15 组动作、88 帧**（严格对齐 `FRAME_COUNTS`）渲染输出到 `assets/sprites/hutao/`：
- **层 A（胡桃本体）**：`player_<action>_<i >.png` + 真实 3D 法线图 `player_<action>_<i >_n.png`（不包含武器网格，保证未来 M2 换武器零重渲！）。
- **层 B（护摩/纸伞武器层，同机位透视遮挡）**：
  - 方案 1（首选最帅）：同机位单独渲染武器透明层 `weapon_homa_<action>_<i >.png` / `weapon_parasol_<action>_<i >.png`（开启对胡桃本体的 `Holdout` 遮挡，使枪杆穿插在身体前后时具备真实 3D 前后遮挡感！）并配法线图 `*_n.png`；
  - 同步将每帧护摩枪尖/握持手骨在 `128×96` 画布上的精确 2D 像素坐标写入 `player_manifest.json` 的 **`weapon_anchors`**（用于精确对齐 M1.5 的大弧度赤炎刀光起爆点、火焰粒子与未来 M2 独立贴图武器挂点！）。

### 3. 三通道渲染：保留美颜原色 + 8 槽实时换装 + 真实 3D 法线贴图
严格映射 `胡桃.pmx` 实测的 **21 个真实本体材质** 到 `palette_swap.gdshader`（`B = 253`, `R = 24 + 30 * slot`, `G ∈ {97 暗, 159 中, 222 亮}`）：
- **固定精致原色区（不编码，直接保留赛璐璐主渲染原色！）**：
  `面`、`面1`、`白目`、`目`、`睫`、`口舌`、`二重`、`眉`、`齿`、`目星`、`肌`
- **8 槽语义调色板映射区（支持「往生堂堂主」「宿雪桃红」及 M3 全部 8 套皮肤自动换装！）**：
  - `slot 0 (HAT)`：`帽`
  - `slot 1 (EMBLEM)`：`帽_饰`（红梅与帽饰）、`神之眼AL`、往生纸伞伞面
  - `slot 2 (HAIR)`：`发`
  - `slot 3 (COAT)`：`服`、`裤`、`鞋袜`
  - `slot 4 (TRIM)`：`戒指`、`新規`、护摩护手与伞骨金饰
  - `slot 5 (LINING)`：`带1`（腰带/丝带/红结）
  - `slot 6 (HEAT)`：护摩之杖枪刃与赤炎核心
  - `slot 7 (ECHO)`：枪尾焰饰与蝶翼点缀
- **3 阶赛璐璐明暗量化 + 干净 1px 描边**：
  - 主通道用 3 阶硬派 Toon 光照提取每像素明暗档（`97 / 159 / 222`）并与语义槽位合成无损 PNG；
  - 固定原色区（脸、腿、梅花瞳）保持自然柔和赛璐璐像素色，不被换装改色；
  - 自动清理孤立 1px 噪点，并在透明外轮廓外缘加 **干净 1px 深梅墨描边（`#1a1019`）**，确保胡桃在无妄坡暗夜木栏杆与月亮前轮廓极其锋利醒目！
- **真实 3D 法线贴图（`*_n.png`）**：
  - 由 Blender View-Space Normal Pass 转换导出，**务必在 Godot 练功房红灯笼左右两侧实机核对法线 X/Y 受光方向正确**（灯笼在左则左半边亮，绝不反向！）。

### 4. 15 组动作的《重生细胞》级武术骨骼姿态库（`tools/blender_pipeline/pose_library.py`）
基于 `胡桃.pmx` 实测的 294 根日文骨骼（`センター`、`腰`、`下半身`、`上半身`、`上半身2`、`首`、`頭`、`左/右肩`、`左/右腕`、`左/右ひじ`、`左/右手首`、`足.L/R`、`ひざ.L/R`、`足首.L/R` 以及双马尾和衣摆骨骼链）编写流畅干脆的动作关键帧：
- `idle (6)`：帅气侧身战斗站姿，护摩斜指后下方，自然呼吸与双马尾微晃；
- `run (8)`：前倾 20° 凌厉疾跑，大跨步交替，长枪斜向后拖拉出速度感，双马尾与燕尾长袍大幅后飞；
- `jump (4)` / `fall (4)` / `wall_slide (4)` / `glide (4)`：腾空收膝、下坠衣摆上翻、单手贴墙滑落、高举往生纸伞轻盈滑翔；
- `dash (5)`：极度流线型压低伏身化蝶突进；
- `attack_1 (7)`（前冲平刺）：蓄力回拉 → 弓步低重心全力直刺（枪尖大幅前探）；
- `attack_2 (8)`（挑空回扫）：拧腰由下至上大弧度斜挑，长发与衣摆顺势甩起；
- `attack_3 (8)`（赤炎贯刺）：大跨步踏地全身旋身贯刺（最高张力终结帧）；
- `dive_slam (6)`（赤炎落枪）：空中竖握护摩垂直高速下砸；
- `parry (6)`（纸伞招架）：左手帅气前撑往生纸伞挡于身前，右手持枪蓄势反击；
- `skill_e (6)`（彼岸蝶舞）：单手立诀燃焰旋枪爆发势；
- `ult_q (8)`（安神秘法）：大幅转身甩袖唤出炽焰巨幽灵；
- `hurt (4)`：干脆的受击后仰硬直。

---

## 三、Godot 引擎端最小增量接入

1. 在 `assets/sprites/player_manifest.json` 落盘完整 `128×96` 清单（包含全部 15 组动作、`foot_anchor: [64, 88]`、`world_scale`、`palette_encoded: true`、`weapon_anchors`，以及可选的 `weapon_layers` 分图层字段供胡桃本体 + 护摩/纸伞同帧叠加渲染）。
2. 在 `src/art/player_manifest.gd` 与 `src/entities/player/player_controller.gd` 中优雅支持可选的 `weapon_layers`（若存在分图层武器贴图则同步叠加显示在角色同 Sprite 位置并跟随翻转/调色板/闪白，若移除清单或外部帧仍 100% 无损回退 48×48 程序帧）。
3. 核对并微调 `player_controller.gd` 中大弧度赤炎刀光（M1.5 成果）与 `weapon_anchors` 的对齐位置，确保刀光正好从护摩枪尖炸出！

---

## 四、视觉自检与全量回归验收

1. **必须产出以下可视化验收图并亲自审视（如有歪骨、穿模、面部发糊、法线反向、锚点抖动，必须立即迭代修到帅为止！）**：
   - 新版 `128×96` **15 组动作全览 + 双装束（往生堂堂主 vs 宿雪桃红）高清对照图**；
   - **无妄坡练功庭院实机图**（展示常态站姿、护摩三连大弧度刀光、纸伞弹反、安神秘法巨幽灵、宿雪桃红换装）；
   - **新版 15 秒带原声实机战斗录像（MP4）**，便于我直接与 M1 的 48×48 大头 Q 版直观对比。
2. **全部无头与图形回归测试 100% 通过（零报错、零回退）**：
   ```powershell
   & "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --script "res://tests/run_tests.gd"
   & "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --quit-after 180
   & "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --path "D:\code\embersong" --resolution 1280x720 --script "res://tests/render_art.gd"
   ```
3. **最终汇报**：
   - 21 个材质 → 8 槽映射复核结果与法线方向验证结果；
   - 新增/修改文件清单；
   - 全部自动化测试与图形检查通过数；
   - 新版动作对照图、练功庭院实机图与 15 秒实机对比视频路径。
