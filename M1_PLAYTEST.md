# 《烬火长歌》试玩手册 · M1.6 胡桃分层动作

## M1.6 看角色与武器

双击 [Play-Game.cmd](Play-Game.cmd) 进入练功庭院，无需启动 Blender。按 `R` 回到出生点，按 `C` 对比往生堂堂主和宿雪桃红。注意帽徽、红梅、双马尾、枪尖和纸伞应同时换色，眼睛和皮肤保持原色。

- 向右跑，按住空格越过最高点观察撑伞。空中按 `下 + J` 看收伞落枪，触地时双侧地裂从枪尖迸出。
- 在木桩左侧连按 `J` 三次，在第二、三枪之间短按 `D` 追上被击退的目标。在另一侧面朝左重复，观察刀光、枪尖和火光翻转。
- 等青色鬼火近身时按 `K`。纸伞随左手展开，挡住弹幕时冲击波从伞面发出。按 `H → G → Q` 观察甩袖、巨幽灵和低血回复。

默认使用 [正式清单](assets/sprites/player_manifest.json) 和 [分层序列](assets/sprites/hutao/)。重烘方法、材质对照和坐标定义见 [Blender 管线](tools/blender_pipeline/README.md)。

## M1.5 先看这三处

- 在出生点按 `J → J → J`，观察赤金平刺、弯月上挑、螺旋贯刺。再按 `R → H → E`，起手结束后重复三连，对比弧光宽度、余烬、红梅、照亮的地面和终结技金边。特效独立绘制，伤害仍按下方 60 Hz 帧表结算。
- 二段跳后按 `下 + J`。下坠时火柱跟着枪身移动，碰地才产生双侧地裂和冲击波。受击中断或按 `R` 可清掉尾焰。
- 在木桩左边按 `R → H → G → Q`。巨幽灵使用 10 帧独立绘制的 112×84 原生图和配对法线，横扫 0.57 秒，领结、手势和两色尾焰会动。巨幽灵保持 1∶1 世界像素，收招后恢复 24×24 跟宠。

## 先试这四招

双击 [Play-Game.cmd](Play-Game.cmd) 进入无妄坡练功庭院。双击 [Open-Editor.cmd](Open-Editor.cmd) 打开 Godot 4.8 工程。默认使用 1 号档，有练功断点时直接恢复。按 `R` 回到木桩左侧。

1. **护摩三连**　原地按三次 `J`，每次间隔约 0.35 秒。木桩面板记录连击、单次伤害、最近 4 秒的 DPS 与血梅香层数。满血三枪分别造成 17、19.55 和 28.9 点伤害。飘字取整，面板保留一位小数。
2. **蝶舞穿怪**　按 `R` 重置，依次按 `H`、`G`、`E`。起手动作结束后向右按 `Shift` 穿过木桩。松开方向键，等红梅跳伤，再轻点 `A` 转身按 `Q`，看小幽灵扫过木桩和绿色回血数字。
3. **弹反还击**　向右越过木桩。阴兵头顶金色叹号即将消失时按 `K`，听到金属声就按 `J` 还击。青色鬼火贴身时再按 `K`，观察它变金并回击灯灵。错过招架可在橙色血条消退前反击。
4. **试穿与续玩**　按 `C` 比较两套装束的帽子、头发、衣摆、枪头、小幽灵领结、肖像和化蝶残影。按 `F` 保存练功断点，关掉游戏再打开。装束独立保存在局外档，换装无需另按 `F`。

## 键位

| 动作 | 键鼠 | Xbox | PlayStation | Switch | 触屏 |
| --- | --- | --- | --- | --- | --- |
| 移动和方向 | WASD / 方向键 | 左摇杆 / 十字键 | 左摇杆 / 十字键 | 左摇杆 / 十字键 | 左侧按住并拖动 |
| 跳跃、二段跳、滑翔 | 空格 | A | × | B | 跳 |
| 护摩之杖 | J / 鼠标左键 | X | □ | Y | 攻击 |
| 往生纸伞 | K / 鼠标右键 | RB | R1 | R | 弹反 |
| 化蝶闪避 | Shift / L | B | ○ | A | 化蝶 |
| 彼岸蝶舞 | E | LB | L1 | L | 蝶舞 |
| 安神秘法 | Q | Y | △ | X | 安神 |
| 保存练功断点 | F | 按下左摇杆 | L3 | 按下左摇杆 | 记录 |
| 试穿下一套 | C | 按下右摇杆 | R3 | 按下右摇杆 | 换装 |
| 重置角色、敌人和场上特效 | R | Menu | Options | ＋ | 重置 |

- 跳跃途中松开可提前削顶，空中再按可二段跳。下落时按住跳跃滑翔。向墙施力可滑墙，此时按跳向反方向蹬出。
- 木台上用 **下 + 跳** 下穿。空中用 **下 + 攻击** 发动赤炎落枪。触控时左摇杆也支持斜下方向。
- `H` 设为 45% 血量，`G` 充满安神秘法，`B` 开关战斗气泡，`F9` 显示或隐藏桌面触控预览。预览支持鼠标拖动摇杆和点击按键，实际触摸支持独立多指。
- 手机和平板默认显示触控。按钮根据安全区和屏幕比例布置。可在 `touch_controls.gd` 的 `control_scale` 和 `control_opacity` 调整缩放和透明度。
- `Tab` / 手柄 Back 与 `1`、`2` / 双扳机以及屏幕上的 Ⅰ、Ⅱ 是 M2 预留输入。M1 同时携带护摩和纸伞，可直接攻击、招架。

## 核对打击感

[运动与战斗常量](src/core/combat_constants.gd) 按 60 Hz 物理步进。[攻击帧表](src/core/frame_data.gd) 使用物理帧。美术帧按动作进度采样，攻击首个生效帧对应枪身伸展的姿势。

| 动作 | 前摇 / 判定 / 后摇 | 基础倍率 | 射程 | 击退速度 x / y |
| --- | --- | --- | --- | --- |
| 前冲平刺 | 5 / 3 / 10 | 1.00 | 45 px | 112 / −25 |
| 挑空回扫 | 6 / 4 / 12 | 1.15 | 46 px | 160 / −172 |
| 赤炎贯刺 | 9 / 4 / 17 | 1.70 | 62 px | 335 / −24 |
| 赤炎落枪 | 5 / 6 / 15 | 1.85 | 两侧各 51 px | 305 / −118 |
| 纸伞招架 | 0 / 11 / 11 | 反射 2.5 倍 | 受击时判定 | 近战眩晕 1.4 秒 |

规格书规定招架窗、武器效果和移动常量。未逐段指定的枪招帧数、距离、基础伤害 17 和纸伞后摇采用上表试玩值。落枪起手后单独等待触地，再进入震地判定。

- **移动**　常态 / 蝶舞跑速 188 / 220 px/s。地面加减速 2300 / 2700，空中 1500 / 620 px/s²。上升 / 下落重力 980 / 1540 px/s²，落速上限 480，滑墙 65，纸伞 82 px/s。
- **跳跃**　一段 / 二段初速 −348 / −318 px/s，松开时上升速度乘 0.48，蹬墙初速 (±215, −335)。离开平台可在 0.10 秒内起跳，跳跃缓冲 0.12 秒，动作预输入 0.15 秒，下穿屏蔽木台 0.18 秒。
- **化蝶**　335 px/s × 0.21 秒，完整位移 70.35 px，无敌 0.28 秒，冷却 0.42 秒。攻击进入后摇即可取消。蝶舞期间每次穿过同一敌人只结算一次穿刺火伤和一层血梅香。
- **弹反**　11 帧约 183 ms。成功时充能 20、清空纸伞冷却、1.5 秒内下一次主手攻击必暴。普通招架冷却 0.75 秒。轻击 / 重击 / 弹反 / 大招分别顿帧 35 / 65 / 110 / 100 ms。弹反追加 0.25 倍速持续 0.14 秒并恢复至 1 倍速，移动端请求 25 ms 震动。
- **彼岸蝶舞**　消耗当前生命 25%，最低留 1 点，持续 8 秒，冷却 12 秒。击杀每次延长 0.8 秒，累计最多 4 秒。火伤 +45%，攻击距离 +20%。血梅香持续 6 秒，每 1.5 秒跳一次，最多 3 层，续层保留下一跳的时间。
- **血之灶火**　生命值不高于 50% 时火伤 +33%、攻速 +12%，贯刺与落枪必暴，暴击倍率 1.6。蝶舞与半血火伤加成相加。
- **安神秘法**　满 100 能量可放。按施放前血量锁定效果，前方扇区半径 126 px，贴身也可命中。基础伤害 58，半血伤害 +40%。每个命中目标回复 8% 最大生命，半血回复 16%，最多计 5 个目标。**低血回血按本次 M1 要求翻倍。** 规格书 v2.0 第 4.1 节另写了 12%，对应常量 `ULTIMATE_LOW_HP_HEAL_MULTIPLIER` 现为 2.0。
- **橙血与撞墙**　遭敌人攻击后有 2.8 秒吸回窗口，最多回复损失的 70%。开 E 扣血不产生橙血。击退横向撞墙速度至少 190 px/s，追加原伤害的 25% 并眩晕 1 秒。

## 存档

默认目录是 Godot 的 `user://saves/`，Windows 通常位于 `%APPDATA%\Godot\app_userdata\《烬火长歌》 Embersong\saves\`。三槽互相独立。默认使用槽位 1。以下命令可直接试玩槽位 2，也可改为 3。

```powershell
& "D:\code\tools\godot\Godot_v4.8-stable_win64.exe" --path "D:\code\embersong" -- --slot=2
```

| 文件 | 写入与恢复 |
| --- | --- |
| `slot_<N>_meta.json` | 装束选择、永久武器和装束解锁、成就时间与进度、升级、魂晶、碑文、劫数与累计统计。换装、击杀、完美弹反时保存。宿雪桃红会记住试穿选择，暂不计为永久解锁。 |
| `slot_<N>_run.json` | 包含种子、房间图、探索记录、血量、血瓶、武器、副技能、词条、魂币、诅咒与时长。练功场按 F 保存当前位置、血量、大招能量、双槽顺序与已用时间，重进同槽自动恢复。敌人、弹幕、临时增益与冷却重新开始。 |

`R` 重置当前练功，不改磁盘断点。练功阵亡只清理当前槽的练功断点及其备份。其他房间的断点不会被练功房改写。M2 接入真实关卡续玩，M3 接入图形化选档入口。

`schema_version` 为 1。写入前校验字段，使用同目录临时文件、刷新、关闭和重命名。第二次起把有效旧主档保留为 `.bak`。损坏时从备份恢复。更高版本的主档和备份受到保护。64 位种子使用十进制字符串存储，避免 JSON 数字精度损失。

## 美术和外部覆盖

游戏基准 1280×720，`mobile` 渲染器，`canvas_items + expand`，像素吸附和最近邻采样。相机保持约 288 世界像素的纵向视野，720p 下约为 2.5 倍。正式帧 128×96，脚底锚点 [64, 88]，倍率 0.60，待机站高 47.4 世界像素。内置兜底帧 48×48，身体碰撞盒保持 14×28。HUD 肖像和文字在独立画布显示。

| 资源 | 约定 |
| --- | --- |
| 主角动作 | 外部序列由 `assets/sprites/player_manifest.json` 指定画布和锚点。无清单时内置动作可直接使用，也兼容 M1 的 48×48 单张 `player_<动作>_<从零开始的帧号>.png`。 |
| 贴图和法线 | 如 `player_idle_0.png`、`player_idle_0_n.png`。其他示例有 `ghost_idle_0`、`dummy`、`guard`、`lantern_wisp`、`stone`、`platform`、`lantern`。法线缺失或尺寸不匹配时由高度场生成。 |
| 实时替换 | 开发版图形模式约每秒检查清单与源文件。改锚点、倍率、帧率或编码开关时复用纹理。替换一张图时更新对应的贴图对。M1 散图沿用原位更新。打包时需将清单 JSON 和动态引用的图片一并包含在导出资源中。 |
| 肖像和远景 | `hu_tao_portrait.png`、`hu_tao_snow.png` 为两套装束的独立 HUD 肖像，`assets/scenery/moon_pass.png` 为月夜远景。主角正式动作由 Blender 基于本地 PMX 基座、手工关键姿势与自建武器烘焙。 |
| 文字与声音 | 可放置 `assets/fonts/ui.ttf` 或 `ui.otf`。音效放入 `assets/audio/`，扩展名按 wav、ogg、mp3 查找。启动时无覆盖文件则使用系统字体和预合成 PCM，Headless 静音。 |

### 接入外部角色序列

[示例清单](assets/sprites/player_manifest.example.json) 演示了最简的单层替换。正式清单已随资源一起提供，试验时建议用临时输出目录，避免覆盖正式动作。游戏内按 `C` 可比较两套装束。

| 字段 | 含义 |
| --- | --- |
| `schema_version` | 当前为整数 1。清单损坏或版本未知时恢复内置动作。 |
| `frame_size` | 每张外部 PNG 的实际宽、高，单位为源像素。支持正整数尺寸，包括奇数画布。 |
| `foot_anchor` | 从画布左上边界量到双脚支撑点的 `[x, y]`，可含小数。脚贴底边时 y 等于画布高度。所有帧使用相同的地面基准，跳跃位移由角色控制器负责。 |
| `world_scale` | 一个源像素对应多少世界单位。保持同样身高时，可用目标世界身高除以源图人物身高。角色中心偏移为 `(frame_size / 2 − foot_anchor) × world_scale`，转身时将横向偏移取反。 |
| `palette_encoded` | `true` 解码八色，`false` 用原色和独立受击闪白材质。原色角色的衣服不随 C 重染，肖像、粒子和其他内置动作仍跟随当前装束。 |
| `actions.<动作>` | `frames` 是帧数，`fps` 是播放速度，`loop` 决定循环或停在最后一帧。`pattern` 是相对清单目录的 PNG 路径，用 `{i}` 插入从 0 开始的帧号，允许子目录。外部动作帧数与战斗判定帧互相独立。 |
| `actions.<动作>.weapon_anchors` | 可选的逐帧武器发光点数组，每帧一个与脚底同坐标系的 `[x, y]`。省略时按该动作的播放进度取内置枪尖轨迹。 |
| `weapon_layers` | 可选对象，键为图层名，值为帧路径模式。按声明顺序叠加到本体，继承偏移、缩放、翻转、调色板、闪白和残影。 |
| `grip_anchors`、`wrist_anchors` | 右手握点与腕骨的投影坐标，按帧排列。 |
| `offhand_anchors`、`offhand_wrist_anchors`、`parasol_anchors` | 左手握点、左腕关节、伞顶。最后一项只在滑翔和招架时提供。 |
| `sync_to_pose` | 为 `true` 且帧数与内置动作一致时按动作阶段取帧。攻击在首个判定帧伸枪，落枪在空中保持第 3 张，着地切到第 4 张。默认按 `fps` 播放。 |

清单存在时，每个动作整组生效。未列出、缺少本体或武器彩图、尺寸不一致的动作使用内置帧，其他有效动作继续播放。法线图可单独缺失，缺失或尺寸不符会按该帧自动生成。无清单时自动恢复 M1 散图和内置帧的优先顺序。

**正式与兜底动作图集** 均有 15 行。按顺序为 `idle` 6、`run` 8、`jump` 4、`fall` 4、`wall_slide` 4、`glide` 4、`dash` 5、`parry` 6、`attack_1` 7、`attack_2` 8、`attack_3` 8、`dive_slam` 6、`skill_e` 6、`ult_q` 8、`hurt` 4。每套共 88 帧。图集每行前 8 格为往生堂堂主，后 8 格为宿雪桃红，空格透明。

**八色编码** 按帽身、红梅、发色、主袍、金边、里衬与袖口、武器主辉、蝶翼顺序编号 0 至 7。无损 PNG 的 RGB 使用 `(24 + 30 × 编号, 明暗, 253)`，暗部 / 中间色 / 高光分别取 97 / 159 / 222。皮肤及五官使用固定色。两套装束共享八色动作源图，使用不同的粒子、残影和幽灵领结色。

**音效 ID** 包括 `swing`、`light`、`heavy`、`critical`、`parry`、`dash`、`wall`、`ultimate`、`outfit`、`achievement`、`skill` 和 `fire`。

## 文件清单

| 位置 | 内容 |
| --- | --- |
| 根目录 | `project.godot`、`Play-Game.cmd`、`Open-Editor.cmd`、`M1_PLAYTEST.md` |
| `src/autoload/` | `game_events.gd`、`hitstop_manager.gd`、`input_router.gd`、`sfx_synth.gd`、`save_manager.gd` |
| `src/core/` | `collision_layers.gd`、`combat_constants.gd`、`frame_data.gd`、`combat_math.gd`、`run_state.gd`、`weapon_catalog.gd`、`outfit_catalog.gd` |
| `src/art/` | `procedural_pixel_factory.gd`、`player_manifest.gd`、`combat_effect.gd`、`pixel_brush.gd`、`flame_strike_art.gd`、`ultimate_ghost_art.gd`、`courtyard_art.gd`、`courtyard_props.gd` |
| `src/entities/player/` | `player_controller.gd`、`ghost_companion.gd`、`pixel_trail.gd` |
| `src/entities/enemies/`、`src/entities/projectiles/` | `training_enemy.gd`、`wisp_projectile.gd` |
| `src/world/` | [training_courtyard.tscn](src/world/training_courtyard.tscn)、`training_courtyard.gd`、`courtyard_atmosphere.gd` |
| `src/ui/` | `hud.gd`、`touch_controls.gd`、`ui_type.gd` |
| `assets/shaders/` | `palette_swap.gdshader`、`hit_flash.gdshader`、`afterimage.gdshader`、`shockwave.gdshader`、`low_hp_vignette.gdshader` |
| `assets/sprites/`、`assets/scenery/` | `player_manifest.json`、`hutao/` 内 186 对彩图与法线、`hu_tao_portrait.png`、`hu_tao_snow.png`、`player_manifest.example.json`、`moon_pass.png` |
| `tools/blender_pipeline/` | `render_hutao_pipeline.py`、`pose_library.py`、`costume_details.py`、`weapon_meshes.py`、`compositor.py`、`verify_passes.py`、`README.md` |
| `tests/` 逻辑 | `run_tests.gd`、`core_checks.gd`、`entity_checks.gd`、`scene_checks.gd`、`manifest_checks.gd`、`effect_checks.gd`、`layered_checks.gd` |
| `tests/` 图形 | `render_art.gd`、`hero_preview.gd`、`normal_preview.gd`、`combat_preview.gd`、`record_combat.gd`、`record_combat.tscn` |

## 复验

第一条运行 M1 至 M1.6 的无头断言，覆盖玩法、存档、后备帧、清单、武器分层与枪尖位置。第二条让主场景运行 180 帧。第三条由 GPU 渲染两套动作，核对八色、轮廓、固定色、闪白、翻转与落脚点。三层法线先用水平和垂直对照光验证，再到庭院内对比实际红灯笼的开关。图形测试固定两名游走敌人以便复现，测试与录像均用临时存档目录。

```powershell
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --script "res://tests/run_tests.gd"
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --quit-after 180
& "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --path "D:\code\embersong" --resolution 1280x720 --script "res://tests/render_art.gd"
```

图形检查默认输出到 `%TEMP%\Embersong\`，可用环境变量 `EMBERSONG_PREVIEW_OUT` 指定其他目录。文件名前缀均为 `courtyard-`，格式为 PNG。

| 后缀 | 内容 |
| --- | --- |
| `sheet`、`frames` | 128×96 分层角色双装束对照和透明图集 |
| `48-sheet`、`48-frames` | 48×48 程序帧双装束对照和透明图集 |
| `layers`、`lamp-left`、`lamp-right` | 本体、武器遮挡、法线与换装对照，庭院内红灯笼左右受光 |
| `combat` | 实机九幅近景，按屏幕像素裁取 |
| `idle`、`snow`、`guard`、`parry` | 双装束站姿、撑伞与成功弹反 |
| `thrust`、`sweep`、`finisher` | 常态三连，另有加 `-e` 后缀的半血蝶舞三连 |
| `meteor`、`dive`、`ultimate` | 赤炎落枪下坠、触地和安神秘法横扫 |

### 录制可复现的实机对照

下面两次均由 Godot Movie Maker 按 60 帧录制。第二次用隔离目录选择 48×48 兜底帧，无需改名或删除正式资源。

```powershell
$godot = 'D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe'
$out = Join-Path $env:TEMP ('Embersong-takes-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $out | Out-Null
$common = @('--path', 'D:\code\embersong', '--resolution', '1280x720', '--fixed-fps', '60', '--quit-after', '945')
& $godot @common --write-movie "$out\hutao.avi" 'res://tests/record_combat.tscn'
& $godot @common --write-movie "$out\fallback.avi" 'res://tests/record_combat.tscn' -- --fallback
```

脚本发出按键并让灯灵发射一枚可反弹的鬼火。普通伤害、弹反、治疗和音效都走游戏逻辑。两条录像应分别输出 `TAKE 128` 和 `TAKE 48`，且 `parry 1 heals 2 OK=true`。录制留有头尾余量，交付视频从第 12 帧起取 900 帧，即 15 秒。图集展示全部姿势，录像集中于三连、滑翔、落枪、纸伞弹反、蝶舞、安神秘法与换装。

M1.6 图形验收环境为 Windows Vulkan Mobile。Android、iOS 真机和实体手柄尚待实测。
