# 《烬火长歌》M4D 移动端与核心体验复测

2026-12-31 · Godot 4.8 stable · 基线 `c89a3bf` · 当前未提交工作区

**工程验收通过，可以交给安卓玩家复测。** 全量 3,126 / 3,126，地图回归 100,000 个种子，图形、打包、签名、内容和独立 Windows 启动检查通过。此次在 Windows 电脑上做了双指事件回放与 Vulkan 取景，尚未在实体手机或平板上执行安装、覆盖升级和长时游玩。

## 安装与试玩

- [手机安装包](D:/code/embersong_builds/M4D-review/android/Embersong-arm64.apk) · 50.75 MiB · ARM64 · 0.3.2-m4d（322）。清单要求 Android API 24 及以上、OpenGL ES 3.0。沿用 M4C（321）试玩包的应用 ID `com.embersong.wuwang` 和 Android Debug 测试证书，采用 Release 导出，应用调试标志关闭。优先选择覆盖更新。若系统提示签名或版本冲突，保留旧安装和存档。
- [桌面扫码目录](C:/Users/24042/Desktop/烬火长歌-M4D-安卓试玩) · 在同一可信 Wi-Fi 下双击「手机扫码下载.cmd」，二维码每次有效 15 分钟，双击「停止分享.cmd」可提前关闭。仅在本机局域网提供单个 APK。若设备间不能互通，可用 USB 复制同目录的 APK 到手机。
- [Windows x64 绿色包](D:/code/embersong_builds/M4D-review/Embersong-M4D-Windows-x64.zip) · 60.35 MiB · 0.3.2.2。解压后让 `Embersong.exe` 和 `Embersong.pck` 保持同目录，双击 EXE。
- [交互对照页](D:/code/embersong_builds/M4D-review/index.html) · [原始 PNG](D:/code/embersong_builds/M4D-review/screenshots) · [静态双图](D:/code/embersong_builds/M4D-review/comparisons) · [校验和](D:/code/embersong_builds/M4D-review/SHA256SUMS.txt)。

## 五项变更

1. **封面与引导。** 空槽主按钮为「开始游戏」，有断点时显示「继续闯关」和地点。次级入口用墨玉面板和独立槽徽。七类菜单共用 0.12 秒高光、涟漪和四类合成提示音。0.18 秒墨色渐显层穿透输入，选项仍同步发出选择信号。前厅金红浮标指向最右侧石门，靠近后换成「出发闯关」，可直接触摸选择难度。
2. **跑跳。** 一段起跳保护 95 毫秒，松手系数从 0.48 调至 0.62。二段初速度从 −318 调至 −338，松手不截断。极快连按会覆盖第一跳的上升时间，因此在一段仍上升时，按尚未完成的 51 像素起跳距离短暂延后施加重力，继续用物理运动逐帧判碰。下降、滑翔、碰顶、冲刺、受击等情况不重复补高。向下意图需同时满足 `y > 0.72`、`y > abs(x) * 1.15`。台阶顶缘 28 像素内优先向上，脚差 2–16 像素能翻台，头顶刮角不超过 6 像素时可横移脱角。射线、整身扫掠和落点碰撞共同约束辅助，保留高墙反踢、完整石板与实体墙阻挡。
3. **触控分区。** 前厅常驻四个主钮和淡化蝶舞，靠近站点显示对应互动。练功庭院保留记录、重置、换装。地牢靠近可操作对象时显示互动。Boss 战去掉互动、重置、换装，使用右上角暂停保存退出。按钮隐藏时同时退出命中检测。纯触控压缩底栏，手柄混输保留四格。成就通知避开 Boss 血条，遮住角色的战斗按钮会淡化，命中范围不变。
4. **双摇杆。** 系统设置的「触控布局预设」下一行可选择「固定摇杆 / 随手摇杆」。固定模式默认启用，接受半径 1.55 倍内的偏心按下。随手模式依据左半屏有效落点生成，贴边时夹紧可视圆盘并避开底栏。正下拉时出现暖金方向提示。切换模式、失焦和弹出菜单会释放当前触点。旧配置缺新项时静默选固定，错误值也回退固定。
5. **提示语。** 触控时替换前厅站点、地牢、Boss、练功暂停和菜单里的键鼠词。前厅用「互动」，「记录」只用于练功存档。手柄和键鼠保留各自的操作提示。

## 实测手感

以下半径以 1600 × 720、手机预设、设置 1.00×、未按下的逻辑像素计。M4C 手机系数 0.90，M4D 为 1.04，平板预设为 1.06。按钮另加 6 像素命中容差，按住时画面收至 92%。缩放设置保留 0.80–1.30，受安全区和短边余量约束。720 像素高时布局系数上限约 1.288，避免快捷区和战斗区相撞。

| 控件 | M4C 半径 | M4D 基础半径 | M4D 手机半径 |
|---|---:|---:|---:|
| 攻击 | 39.60 | 54 | 56.16 |
| 跳、化蝶、弹反 | 28.80 | 41 | 42.64 |
| 蝶舞、安神 | 28.80 | 35 | 36.40 |
| 互动 | 21.60 | 37 | 38.48 |
| 奇术 Ⅰ / Ⅱ | 21.60 | 31 | 32.24 |
| 饮药、换手、重置、换装 | 21.60 | 29 | 30.16 |
| 摇杆 | 53.10 | 68 | 70.72 |

| 测试 | M4C 峰值 | M4D 峰值 | M4D 落地 |
|---|---:|---:|---|
| 一段短按 / 长按 | 27.11 / 64.79 | 43.34 / 64.79 | 保留长短跳差异 |
| 两次各 50 ms，76 / 96 像素台 | 44.30–48.62 | 106.46–106.47 | 4 / 4，连续 19 帧 |
| 两次各 40 ms，76 / 96 像素台 | 40.67–44.50 | 107.60–108.16 | 4 / 4，连续 30 帧 |
| 40 / 50 ms，100 像素实心台 | 未取样 | 106.46–107.60 | 4 / 4，连续 20–32 帧 |
| 实际 Boss 左侧台，斜下 30°，两次各 50 ms | 22.59，触发落枪 | 106.47，正常二跳 | 连续 19 帧 |

前两组双跳覆盖空格和触摸。50 ms 在 60 Hz 按 3 帧，40 ms 在 100 Hz 按 4 帧，随后恢复游戏默认 60 Hz。76 像素台的两次按下相隔 100 ms，高台约 210 ms。旧版基础跳高为开发前的水平跑跳测量，最终触控回归增加了 30° 下斜。最后一行是两版严格同操作的独立 Vulkan 对照，冻结对手，使用原 Boss 竞技场碰撞体和双指事件，逐帧测最高点与落地。详见 [旧版数据](D:/code/embersong_builds/M4D-review/logs/m4c-jump-samples.txt)、[旧版 GPU](D:/code/embersong_builds/M4D-review/logs/vulkan-m4c.log)、[新版 GPU](D:/code/embersong_builds/M4D-review/logs/vulkan-m4d.log)。

## 验收证据

| 项目 | 结果 |
|---|---|
| [全量隔离测试](D:/code/embersong_builds/M4D-review/logs/automated.log) | `tests/run_tests.gd` 退出 0，旧 2,593 + 新 533 = 3,126 / 3,126，零报错、零警告 |
| 布局 | 四场景 × 四分辨率 × 两预设 × 三档缩放共 96 组。按钮中心派发、隐藏按钮、摇杆、底栏、手柄混输、地图保留区及 Boss 血条均通过。1.00× 最小净间距 23.59，1.30× 为 18.61 像素 |
| [地图压力](D:/code/embersong_builds/M4D-review/logs/stress.log) | `tests/m2_stress.gd` 验过 −50,000 至 49,999 共 100,000 个种子，2,180,947 个房间石板状态，1,408 组武器握点及镜像 |
| [主场景](D:/code/embersong_builds/M4D-review/logs/headless-180.log) / [图形](D:/code/embersong_builds/M4D-review/logs/render-art.log) | 无头 180 帧及 `tests/render_art.gd` 退出 0。Vulkan 1.3.250 Forward Mobile，Intel Iris Xe，调色板、法线、88 对轮廓和固定色检查通过，常规图形输出 121 张 |
| [专项取景](D:/code/embersong_builds/M4D-review/logs/gallery.log) | 两版同种子，1600 × 720 手机、1280 × 960 平板 1.00× / 1.30×，共 78 张原图和 41 组可切换对照。部分镜头固定位置与招式。新版脚本核实四种 UI 声源可播放，暂停菜单仍有确认音 |
| [双端导出](D:/code/embersong_builds/M4D-review/logs/build.log) / [内容审计](D:/code/embersong_builds/M4D-review/logs/content.log) | `build_and_verify.ps1` 通过。372 帧无损导入。Windows PCK 972 项、APK 1,063 项，均含新 UI、肖像和四首 BGM，未检出官模源件、工具、测试、文档、配置私钥或存档 |
| [Android 升级核对](D:/code/embersong_builds/M4D-review/logs/upgrade.log) | 仅 arm64-v8a。apksigner v2、v3 通过，与上次 M4C 包同证书。zipalign 16 KB 对齐通过。桌面、导出和扫码回读三份 SHA-256 一致 |
| [Windows 独立冒烟](D:/code/embersong_builds/M4D-review/logs/smoke-windows.log) | ZIP 解压后 EXE 和 PCK 均与导出原件逐文件哈希一致。`smoke_test_exe.ps1` 在解压目录用 Vulkan 跑 180 帧，退出 0，零报错、零警告 |
| [保护检查](D:/code/embersong_builds/M4D-review/logs/protected.log) | 372 张基础 PNG 和 player_manifest.json 共 373 项前后哈希相同。152 个场景、脚本和配置与五份隔离副本一致。未改官模原文件，未使用正式存档，未执行 Git 提交或推送 |

四个已存在的测试文件 `scene_checks.gd`、`m3a_field_checks.gd`、`m3b2_checks.gd`、`m4b_export_checks.gd` 原本依赖落指生成摇杆。相应测试现在显式选择随手模式，原断言均保留。新增 `tests/m4d_mobile_ux_checks.gd` 覆盖默认固定、随手模式和边界条件。

## 复现实验

在工程外复制当前的 `src`、`tests`、`assets`、`project.godot` 与 `export_presets.cfg`。各次试验将 APPDATA、TEMP、TMP 和 EMBERSONG_SETTINGS_PATH 指向独立临时目录。在 PowerShell 中令 `$godot` 为 Godot 4.8 控制台程序，`$stage` 为隔离工程，`$output` 为本次新建的输出目录。

```powershell
& $godot --headless --path $stage --import
& $godot --headless --path $stage --script res://tests/run_tests.gd
& $godot --headless --path $stage --quit-after 180
& $godot --headless --path $stage --script res://tests/m2_stress.gd
$env:EMBERSONG_PREVIEW_OUT = Join-Path $output 'render'
& $godot --path $stage --resolution 1280x720 --rendering-method mobile --rendering-driver vulkan --script res://tests/render_art.gd
$env:EMBERSONG_M4D_OUT = Join-Path $output 'screenshots'
& $godot --path $stage --resolution 800x450 --rendering-method mobile --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --quit-after 1250 res://tests/m4d_preview.tscn
```

专项取景通过独立 SubViewport 输出原生目标分辨率，外层窗口为 800 × 450。对照组把相同的 `m4d_preview.gd` 和 `m4d_preview.tscn` 放入另一个从 `c89a3bf` 导出的隔离副本，在上述最后一条命令末尾追加 `-- --before`。完整自动化使用正常计时，固定帧率仅用于图形取景。

## 真机复测建议

1. 有旧进度先覆盖更新，进游戏检查原槽、断点和设置。用空槽验证「开始游戏」与最右侧石门的路径。
2. 保持右偏下跑动，极快点两下跳，再试刻意正下拉跳跃与攻击。重点观察台边反踢和窄顶角。
3. 在系统设置中切换固定、随手和触控缩放，重启后验证。左手持续移动，右手连续点攻击、跳和化蝶。
4. 验证刘海、手势条、低帧率和多点触控下的表现。遇到问题记录机型、系统、触控预设与缩放、所在房间，尽量保留截图或短录屏。
