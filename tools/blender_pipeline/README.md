# 胡桃动作烘焙 · M1.6

游戏直接加载 [清单](../../assets/sprites/player_manifest.json) 和 [分层 PNG](../../assets/sprites/hutao/)。下面的操作只在改姿势、相机或武器时需要。

## 在本机重烘

从工程根目录运行 PowerShell。使用项目验证过的 Blender 4.2.23 LTS 和它自带的 Python、NumPy。脚本在后台打开本地 `tools/blender_assets/hutao_spike.blend`，读取已经导好的 294 骨骼 PMX 和关联贴图。所有姿势、形态键、饰件和材质节点的调整均留在本次进程内。请保持该基座及相邻的原模型与贴图在本地受保护目录。

先把一套完整资源生成到独立的预览目录。

```powershell
$blender = 'D:\code\tools\blender\blender-4.2.23-windows-x64\blender.exe'
$script = 'D:\code\embersong\tools\blender_pipeline\render_hutao_pipeline.py'
$preview = Join-Path $env:TEMP ('Embersong-art-' + [guid]::NewGuid().ToString('N'))
& $blender --background --python-exit-code 1 --python $script -- --out $preview
```

| 用途 | 接在第二个 `--` 之后的参数 | 输出范围 |
| --- | --- | --- |
| 全量更新游戏 | 不加参数 | `assets/sprites/` 中的全部正式序列，以及完整清单 |
| 试一个关键姿势 | `--out "$preview\probe" --actions attack_2 --frames 3` | 只写所选图片，帧号从零起算，保留原清单 |
| 迭代两组动作 | `--out $preview --actions attack_1 dive_slam` | 重烘两组本体与装备，将结果合并进已有清单 |
| 只改武器 | `--out $preview --weapons-only` | 复用已生成的身体和着地基准，单独渲染武器层并更新锚点 |
| 检查中间数据 | `--out $preview --buffers "$preview\passes"` | 额外导出每帧的 `.npz`，含材质索引、浮点颜色、镜头空间法线及校正前锚点 |

分组烘焙使用空预览目录时，只会生成该组的局部清单。正式目录的分组更新与武器单烘均要求已有完整输出。只改武器时，脚本仍会摆好同一具骨架用于遮挡，并验证左右腕骨与原清单吻合。改过人物、机位、材质或姿势时，应将受影响的本体与武器一起重烘。单帧试验使用独立目录，避免让旧锚点指向新图。

### 复核原始通道

需要逐像素追查时，用本机带 Pillow 与 NumPy 的 Python 执行 [verify_passes.py](verify_passes.py)。这是可选的离线检查。Godot 启动、无头单测和烘焙均不依赖系统 Python。

```powershell
& $blender --background --python-exit-code 1 --python $script -- --out $preview --buffers "$preview\passes"
$python = 'C:\Users\24042\AppData\Local\Programs\Python\Python312\python.exe'
& $python -X utf8 .\tools\blender_pipeline\verify_passes.py --out $preview --buffers "$preview\passes"
```

使用同一次完整烘焙的清单、PNG 和通道数据。检查会统计最终可见的 21 个材质与 24 种色码，逐个比较非描边像素的法线向量和两图的透明度。如果材质名存在但细节在全部姿势里都消失，也会报告具体名称。中间通道只用于本机检查，放在临时目录即可。

## 图层与像素

1. [pose_library.py](pose_library.py) 定义 15 组共 88 帧关键姿势。按 MMD 静止骨轴转换旋转，解算双腿、手臂，带动马尾、腰带和衣摆。为保留侧颜、帽徽与眼神，头部在导出时放至 1.32 倍，使用已有的眼部 UV、骨权重和表情。服饰上额外的立体红梅、金边、扣结与袜带由 [costume_details.py](costume_details.py) 挂到对应骨骼。
2. [weapon_meshes.py](weapon_meshes.py) 将护摩和红穗挂到右掌 `ダミー.R`，纸伞挂到左掌 `ダミー.L`。枪尖和伞顶使用物体原点，握持点使用手掌骨，腕点单独保留。武器姿势由握距、抬角、纵深和开伞量决定。
3. [render_hutao_pipeline.py](render_hutao_pipeline.py) 以侧视偏 17° 正交相机，在 128×96 画布直接渲染。Cycles CPU 单采样，滤镜宽度 0.01，透明胶片、Standard，关闭抗噪与运动模糊。`Hero` 排除武器，`Arms` 将身体与服装设为 Holdout。两者共享相机、姿势和深度关系。中间结果由浮点 EXR 传递，保留负法线与材质编号。
4. [compositor.py](compositor.py) 用材质索引隔离本体、护摩和纸伞，清除孤立点，周边加 1 像素 `#1a1019` 墨线。手指遮挡处不再画穿过手掌的枪杆描边。每张透明彩图都有同名 `_n.png`，两图的 Alpha 逐像素一致，取值只有 0 与 255。
5. 产物包括 88 对 `player_*`、88 对 `weapon_homa_*`、10 对 `weapon_parasol_*`。撑伞动作共 4 帧滑翔和 6 帧招架。每个 PNG 写到同目录临时文件再替换，最后写清单。原始文件呈索引色，正常外观请看游戏或 `courtyard-sheet.png`。

## 材质如何换装

启动时严格检查原始材质名集合。固定色区 11 项为 **面、面1、白目、目、睫、口舌、二重、眉、齿、目星、肌**。这些部位基于原贴图色彩烘焙，肤色有柔和明暗，虹膜适当增强对比，不参与装束重染。其余 10 个本体材质和新增的武器、饰件共享下表的八个槽。

| 槽 | 原始材质 | 附加部件 |
| --- | --- | --- |
| 0 HAT | 帽 | — |
| 1 EMBLEM | 帽_饰、神之眼AL | 红梅、伞面 |
| 2 HAIR | 发 | — |
| 3 COAT | 服、裤、鞋袜 | 燕尾翻折 |
| 4 TRIM | 戒指、新規 | 金饰、护手、伞骨、伞缘 |
| 5 LINING | 带1 | 领结、袖口与红衬 |
| 6 HEAT | — | 枪刃、赤炎核心与缠带 |
| 7 ECHO | — | 枪尾流苏、焰饰，运行时蝶翼 |

槽色按 `R = 24 + 30 × 槽号`、`G = 97 / 159 / 222`、`B = 253` 存为无损字节。枪杆深漆、火芯白点、符印墨色和外轮廓属于固定细节。调色板定义见 [outfit_catalog.gd](../../src/core/outfit_catalog.gd)，解码与闪白见 [palette_swap.gdshader](../../assets/shaders/palette_swap.gdshader)。

## 坐标、法线和验收

- 顶部为 `y = 0`，脚底位于 `[64, 88]`。鞋底实体最后一行为 86，含描边的最后一行为 87。以左右脚最低点共用一次整数偏移，同步作用于本体、武器、法线与所有挂点。跳跃高度由游戏物理控制。
- 由镜头的向右、向上、朝向观察者三条轴投影 Blender Normal Pass。为显示帽花所作的水平镜像同时作用于贴图、相机右轴和锚点。双面卡片背向法线先翻正，再归一化并以 `(N × 0.5 + 0.5) × 255` 编码。墨线使用平法线。Godot 在翻转精灵时处理法线朝向。
- 投影点相对角色的世界偏移为 `(坐标 − [64, 88]) × 0.60 × [朝向, 1]`。清单中 `weapon_anchors` 为枪尖，`grip_anchors`、`wrist_anchors` 为右掌和右腕，`offhand_anchors`、`offhand_wrist_anchors` 为左掌和左腕，`parasol_anchors` 为伞顶。逐帧点位只驱动表现。攻击节奏与命中范围仍由 60 Hz 帧表控制。
- [试玩手册](../../M1_PLAYTEST.md#复验) 提供无头、实机与录制命令。重点检查全套脚底、枪尖落点、两种朝向下的受光、两套装束以及 48×48 回退。游戏清单加载器仍支持其他尺寸。若美术规格调整，要同步修改这套正式输出的验收基准。
