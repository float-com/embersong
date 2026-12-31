# 《烬火长歌》M4C 试玩与复审记录

本机工作区 `D:\code\embersong`，基线 `0ff513a`。本轮未提交、未推送。以下相对日志与素材路径均以 `D:\code\embersong_builds\M4C-review` 为根目录。

## 试玩入口

- 打开 `index.html`，可切换三种比例与两套封面主题、对照原图、播放实机录像和四首原声。
- Windows 解压 `Embersong-M4C-Windows-x64.zip`，双击 `Play-M4C.cmd`。此启动器把试玩档与设置留在同目录 `playtest` 下。直接运行 EXE 会沿用系统默认的 Godot 用户目录。
- Android 测试包为 `android\Embersong-arm64.apk`。沿用本机导出脚本的 Android Debug 证书签名，限内部试玩。尚未在 Android 真机确认安装、物理安全区、持续帧率、手势、多点触控、外放及耳机效果。
- 录像 `Embersong-M4C.mp4` 为 Godot Movie Maker 的 Vulkan 画面与实时混音。成片 38.80 秒，1280×720，30 fps，1,164 帧，H.264 与 AAC 48 kHz 双声道。脚本使用临时解锁档，布置无妄坡敌人位置，并从一阶段 74% 血量和已充满的 Q 开始展示 Boss。后续伤害、血月转阶段、安神秘法与击杀均由战斗逻辑驱动。录制使用 0.66 主音量，转码时预留峰值空间并淡出片尾。未外接音乐。时间点约为第 3 秒进入前厅、第 6 秒换装、第 13 秒进入无妄坡、第 21 秒进入终战、第 28 秒触发血月、第 31 秒发动 Q。

## 改动

1. `src/ui/title_screen.gd` 从选中槽位读取正式装束。独立立绘、金色书法题字、往生印、墨痕高亮、赤蝶、梅枝、宫灯、飘烬和雾层使用分层绘制。立绘以同一底图联动衣饰、兵器、月光与粒子，面部及双手保留原色。继续沿用七个命中区和槽位相对坐标。封面与肖像使用内置 imagegen，依据现有工程素材制作，提示词见 `art-prompts.md`。
2. `outfit_accessories.gd` 为现有 88 帧姿态逐帧定位前后层。八套装束均配独立头像、头饰、披挂、小幽灵、刀光、化蝶拖尾、血梅香与巨幽灵。衣柜支持 X 切换动作、E 预览蝶舞，锁定装束可预览。挂点依赖当前 128×96 帧与动作帧数，替换角色动画后需重新标定。
3. 前厅更新窗外竹影、木构、灯火与衣柜、兵器架、魂炉、碑廊、练功桩、大门六站。Boss 双阶段九组姿势及法线重绘，顶部血条带 50% 刻度、架势条、破防闪金与血月标识。竞技场为幽灵光照层加入独立冷光，避免血月掩盖 Q 的造型。
4. `tools/audio_pipeline/generate_bgm.py` 以 Blender 4.2 内置 Python、NumPy 和 FFmpeg/libvorbis 离线生成四首 44.1 kHz 立体声 Ogg，共 2,529,040 字节。重复生成四个文件哈希一致。场景切换交叉淡化，暂停压低约 6 dB，主音量仅经主总线生效。音乐行在设置第 2 行，旧配置补 0.78。强化重击、暴击、弹反、Boss 破防与击杀、Q、劈斩和破板的低频与瞬态。
5. 商店候选断点按拟装备写入，保留实时招架直至交易确定。局内档和永久档分别注入失败，招架计时及落空标志恢复，成功卸伞后清除。精英与 Boss 使用同一阈值 `0.15 + 0.000001`。无妄关冲突进入独立模式，触控或 Esc 一次恢复控制，换局后四个文件哈希不变。

## 验收

| 检查 | 最终结果 | 证据 |
|---|---|---|
| 全量无头测试 | 2,593 / 2,593。历史 2,425，新增 168 | `acceptance.log` |
| M4C 专项 | 封面、肖像及边界 85，装束 51，Boss 17，音频 15 | `tests/m4c_*_checks.gd` |
| 主场景无头 180 帧 | 退出 0 | `headless-180.log` |
| Intel Iris Xe，Vulkan 1.3.250，Forward Mobile | 88/88 帧对及闪白、8/8 调色通道和各场景图形验收均通过 | `vulkan.log`、`render` |
| M3B.3 外部复审包 | 10/10，需复核项 0，复测后另补竞技场光照 | `m3b3_recheck.log`、`observations.log` |
| 双端导出及签名 | 两包各含 372 张无损角色帧，新增 10 图、4 曲、饰品等资源存在，排除项泄漏均为 0 | `build.log`、`content.log`、`VerifyContent.ps1` |
| Windows EXE 独立冒烟 | Vulkan 180 帧，退出 0 | `smoke-windows.log` |
| 基础资产保护 | 372 张 PNG、1 份清单、官模目录 8 文件，381 项 SHA-256 零变化 | `protected.log`、`protected.csv` |
| 录像与音轨 | 实机四段曲目切换、三次普通击杀、血月、Q、终战击杀 | `recording.log`、`video.json`、`mix.log` |

所有正式验收命令均使用隔离 APPDATA、TEMP、TMP 与设置文件，退出码均为 0，Godot 正式验收日志错误与警告均为 0。验收阶段未接触正式玩家档。

### 复核时留意

- 商店专项在开伞后先建断点，失败时内存、序列化数据和磁盘招架字段一致。旧版外部脚本在开伞前保存，局内写入被阻断时旧盘值仍是 0，内存维持开伞时的 0.3666667 秒。永久档写入失败时，已回滚的盘值和内存均为 0.3666667 秒。
- 高负载下曾出现历史三连击、下劈恢复的时间敏感断言失败。对应记录见 `development/tests-final.log`。停止录屏后独立执行原命令全部通过，未放宽断言或修改战斗计时。开发中残影节点兼容问题已修复，录制器在退出前淡出并释放音频，最终日志没有对象泄漏。
- 固定姿态截图由实机场景布置，八套总览由游戏内角色、刀光着色器和 Q 帧同屏绘制。截图位于 `screenshots`，包括 16∶9、20∶9、4∶3 双主题封面，`outfits.png`、`wardrobe.png`、`hall.png`、`hall-wide.png`、`boss-p1.png`、`boss-break.png`、`boss-p2.png` 和录像截帧 `reel-ultimate.png`。

## 包体对比

按本机原 `D:\code\embersong_builds\windows` 与 `android` 文件计，单位 MiB，准确字节见 `sizes.csv`。原目录的二进制文件保留不动。

| 文件 | 上一版 | M4C | 变化 |
|---|---:|---:|---:|
| Windows EXE | 99.74 | 99.74 | 0 |
| Windows PCK | 15.78 | 23.67 | +7.89 |
| Android arm64 APK | 42.91 | 50.73 | +7.81 |

## 复现

以下示例在本机新的 PowerShell 7 进程里顺序执行。它沿用已安装的 Godot 4.8 导出模板、SDK 和 JDK，仅把编辑器配置和所需模板复制到新的临时用户目录。导出脚本会清理输出位置的旧 Windows 产物，请使用示例中的独立目录。

```powershell
$ErrorActionPreference = 'Stop'
$tooling = Join-Path $env:APPDATA 'Godot'
$root = Join-Path $env:TEMP ('M4C-' + [guid]::NewGuid().ToString('N'))
$env:APPDATA = Join-Path $root 'appdata'
$env:TEMP = Join-Path $root 'temp'
$env:TMP = $env:TEMP
$env:EMBERSONG_PREVIEW_OUT = Join-Path $root 'preview'
$env:EMBERSONG_SETTINGS_PATH = Join-Path $root 'settings.cfg'
$templates = 'export_templates\4.8.stable'
New-Item -ItemType Directory -Force -Path $env:TEMP, $env:EMBERSONG_PREVIEW_OUT, "$env:APPDATA\Godot\$templates" | Out-Null
Copy-Item "$tooling\editor_settings-4.8.tres" "$env:APPDATA\Godot"
Get-ChildItem "$tooling\$templates\*" -Include 'windows_*x86_64*','android*' | Copy-Item -Destination "$env:APPDATA\Godot\$templates"
$engine = 'D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe'
$project = 'D:\code\embersong'
& $engine --headless --path $project --script res://tests/run_tests.gd
& $engine --headless --path $project --quit-after 180
& $engine --path $project --resolution 1280x720 --script res://tests/render_art.gd
foreach ($size in '1280x720','1600x720','1280x960') {
    & $engine --path $project --resolution $size --script res://tests/m4c_cover.gd
}
& $engine --path $project --resolution 1280x720 --fixed-fps 30 res://tests/m4c_showcase.tscn -- --stills
& $engine --path $project --resolution 1280x720 --fixed-fps 30 --write-movie "$env:TEMP\demo.avi" res://tests/m4c_showcase.tscn
$dest = Join-Path $env:TEMP ("M4C-" + [guid]::NewGuid().ToString('N'))
& 'D:\code\embersong_builds\build_and_verify.ps1' -Source $project -OutRoot $dest
& 'D:\code\embersong_builds\smoke_test_exe.ps1' -WinDir "$dest\windows"
& 'D:\code\embersong_builds\M4C-review\VerifyContent.ps1' -Directory $dest
```
