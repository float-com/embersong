# 《烬火长歌》M4E 完整试玩与验收报告

2027-01-01 · Godot 4.8 stable · 基线 `39b8851` · 当前未提交工作区

**工程验收全部通过，可以开始双端试玩与真机复测。** 全量自动化测试 **3,556 / 3,556**（旧 3,126 + M4E 新增 430，经独立隔离复跑确认零报错、零警告），旧版 `layout = 3` 地图回归 100,000 种子与新版 `layout = 4` 多幕大长廊 4,096 种子全通，14 组 Vulkan 实拍对比/图鉴、162.68 秒 60 FPS 带原声通关录像、Windows 绿色包独立冒烟及 Android ARM64 `versionCode 323` 签名与扫码回读校验均已通过。当前所有画面与录屏均在 Windows Vulkan Forward Mobile 引擎及模拟触控下实测，尚未在实体安卓手机/平板及实体手柄上完成真机手感与帧率验收。

---

## 一、安装与审阅入口

- **综合互动复审页**：[index.html](file:///D:/code/embersong_builds/M4E-review/index.html)（内嵌 13 章节通关实录、14 组同机位改造前后对照与全部图鉴）
- **带原声通关录像**：[Embersong-M4E.mp4](file:///D:/code/embersong_builds/M4E-review/video/Embersong-M4E.mp4) · 348.78 MiB · `1600×720` / 60 FPS H.264 + 48 kHz 立体声 AAC · 时长 `02:42.68`（13 章节，种子 `7728`，全浮标随手摇杆触控通关）
- **Android ARM64 安装包**：[Embersong-arm64.apk](file:///D:/code/embersong_builds/M4E-review/android/Embersong-arm64.apk) · 50.73 MiB · `0.3.2-m4e`（`versionCode 323`）
  - 沿用 M4C（321）/ M4D（322）同一应用 ID `com.embersong.wuwang` 与 Android Debug 测试证书（SHA-256 `71b6b430c5cd4c3cd4d3ef48b3e5e3dd1c158579ce1447ee84505199a140ef2f`），Release 导出、`debuggable=false`、仅 `arm64-v8a`、16 KB 页对齐通过，并顺带修复 AAPT2 主题图标引用诊断（`0` 警告）。
  - 建议直接在旧版上**覆盖更新**，保留全部既有存档与配置。
  - APK SHA-256：`2A252A7AC2276D4E5B305D6C0B52FFCEFC50BD7FD0315C31BFDE8B99A176029E`（与桌面扫码目录 APK 逐字节一致）。
- **桌面扫码安装目录**：[烬火长歌-M4E-安卓试玩](file:///C:/Users/24042/Desktop/烬火长歌-M4E-安卓试玩)（同一局域网 Wi-Fi 下双击「手机扫码下载.cmd」有效 15 分钟，双击「停止分享.cmd」可随时关闭；局域网隔离时可直接 USB 拷贝同目录 APK）。
- **Windows x64 绿色包**：[Embersong-M4E-Windows-x64.zip](file:///D:/code/embersong_builds/M4E-review/Embersong-M4E-Windows-x64.zip) · 60.43 MiB（SHA-256 `7EE320AF0C63685A863B6528B90995191D75A60864729ABD58C9C050FA0DE939`）。解压后保持 `Embersong.exe`（99.74 MiB）与 `Embersong.pck`（23.77 MiB）同目录运行，或在开发目录双击 [Play-Game.cmd](file:///D:/code/embersong/Play-Game.cmd)。
- **文件完整性清单**：[SHA256SUMS.txt](file:///D:/code/embersong_builds/M4E-review/SHA256SUMS.txt) · 独立只读校验脚本 [VerifyDelivery.ps1](file:///D:/code/embersong_builds/M4E-review/VerifyDelivery.ps1)。

---

## 二、M4E 四大核心升级

### 1. 手感与机动性终极进化（补偿三跳 + 过门不断步 + 空中托举）

- **默认启用补偿三跳（方案 C）**：
  - 保留前两跳 M4D 已验证的手感与低台落点精度（一段 `-348 px/s`、`95 ms` 保护、`0.62` 松手截断；二段 `-338 px/s`、不截断、`51 px` 快点上升补偿）；
  - 第三跳主动触发 `-338 px/s`、不截断，在连续上升未达基准高度时以 `TRIPLE_JUMP_RISE = 103 px`、`TRIPLE_LIFT_LIMIT = 0.18 s` 做物理逐帧延后重力补偿（绝不瞬移、不穿顶、不附加无敌帧），第四次空按严格无效；
  - 仅真正站稳地面或抓链重置 `air_jumps_used = 0`；撞顶、受击、冲刺、落枪、下落、蹬墙跳、过门、跨进程读档均立即清零额外上升补偿，蹬墙不刷新空跳次数；
  - 第三跳在胡桃脚下迸发随当前皮肤配色的短促蝶火，触控「跳」键外弧同步显示两格空中余跳弧标。
- **过门无缝摇杆交接**：切换普通房门构建新房时，保留持续按住的固定/随手摇杆触点 ID、原点与偏移量，同时清空攻击/互动等瞬发键；实测进新房第 1 物理帧（`frames=1`）即顺滑继续奔跑，彻底消除 M4D 过门 45 帧停步问题，且转场抬手/暂停/失焦/弹窗均安全清零零漂移。
- **空中战斗与灯怪挡头优化**：练功房灯怪初始巡逻避开左侧起跳通道，起跳头顶轻擦浮空怪底缘时提供短促反馈与温和侧滑宽容；空中普攻前 2 次命中给予轻微滞空托举，化蝶与弹反保持丝滑取消普攻后摇。
- **跳跃与击杀存档完全兼容**：`dungeon_run.gd` 在 `extras` 持久化校验严格的 `air_jumps_used`（`0..2` 有限整数）并双写旧布尔 `air_jump_used`；跨版本旧档 `false/true` 自动迁移，空中读档清零上升补偿绝不白嫖跳高；`defeated` 兼容旧版 7 怪数组自动右侧补 0。

#### 实测跳高与过门数据（源自 `verify-suite.log` 与独立隔离复跑）

| 测试场景 | 实测抬升高度 | 稳定站台帧数 | 结论 |
|---|---:|---:|---|
| 60 Hz · 两次轻点（0°） | 107.09 px | 49 帧 | 保持 M4D 低台精准落点 |
| 60 Hz · 三次快点（0° / 30° / 40°） | 159.15–159.16 px | 48 帧 | 稳登 `152 px` 长平台，斜下不误落枪 |
| 60 Hz · 四次空按（0°） | 159.16 px | 48 帧 | 第四跳严格无效 |
| 100 Hz · 三次快点（0° / 30° / 40°） | 161.30–161.31 px | 78–79 帧 | 高刷设备稳定可控（低于 165 px 飘浮线） |
| 固定 / 随手摇杆持杆穿门 | — | `frames = 1` | 进房首帧直接恢复位移 |

### 2. 第一层「无妄坡」连贯多幕大长廊（`layout = 4`，`src/core/wuwang_wings.gd`）

- 保留旧版 `layout = 1 / 2 / 3` 原样不变以 100% 兼容历史存档与 10 万种子测试，新开局启用 **`Generator.CURRENT = 4`**，由 15–19 间单屏小方盒重构为 **9 个体量丰满的连贯大区**（换房切幕次数大幅减半，每局总敌人数提升至 **66–67 名**，11 种怪物完整出场）：
  - **三条多幕连贯大长廊**（单房内自然串联 3–4 幕无间断地形与战群）：
    - **望月渡**（4 幕：月渡残桥 → 夜竹林 → 沉灯古亭 → 三生祠，宽 `2,560–2,880 px`，示例种子 `7728` 为 `2,688 px`）
    - **千篁廊**（4 幕：听风栈 → 伏油道 → 双檐阁 → 夜行市，宽 `2,560–2,880 px`，示例种子 `7728` 为 `2,720 px`，内置重铸与暗门通海灯密室）
    - **伏魂阵**（3 幕：石鼓门 → 断旗台 → 镇魂庭，宽 `1,920–2,160 px`，示例种子 `7728` 为 `1,952 px`，含三波锁门挑战）
  - **完整特色大区与支线**：浮灯楼、无妄关（双金门 + Boss 入口）、忌火龛（诅咒宝箱）、悬灯栈（高塔支线）、海灯密室、赤面岩（精英战），三篇碑文与暗窖（铁链/跳台双回程）全部完整保留。
- **大长廊专属体验**：平滑朝向前瞻镜头、远端按区唤醒（绝不跨屏放冷箭）、舆图按真实宽高拉长并实时标出当前长廊推进点；基础主路仍保持双跳可达，三跳解锁更爽捷径与高台额外奖励，同时严格禁止三跳绕过锁门伏魂阵、完整石板与金门判定。

### 3. 新增双生态 4 种高人气新怪（`src/art/tribe_slime_art.gd`、`src/entities/enemies/tribe_slime_behavior.gd`）

全部配备独立像素帧、法线贴图、受击/预警/死亡演出与元素联动，仅在新版 `layout = 4` 自然刷新：

- **丘丘风「冥面山魈」**：
  - **08 狂焰山魈（`TORCH_BRUTE`）**：高举火把金光预警后高速冲锋撒火星，可被纸伞精准弹反触发大硬直与撞墙 25% 追伤/眩晕，受火焰异常时慌乱留破绽。
  - **09 掷岩山魈（`STONE_SLINGER`）**：高台/后排蓄力抛掷燃烧碎岩，弹道可被纸伞 2.5× 完美反射轰回，近身切换短棒挥击。
- **史莱姆风「元素灵泥」**：
  - **10 赤焰灵泥（`PYRO_SLIME`）**：Q 弹挤压拉伸弹跳扑击；击杀时原地红圈膨胀 `0.55 s` 后剧烈自爆，可反伤周围怪群并**直接引燃冥油触发爆燃连锁清屏**（实测油面目标 `83 → 33 HP` + 慌乱 `1.45 s`）。
  - **11 玄冰灵泥（`CRYO_SLIME`）**：自带脆冰皇冠护壳（普通轻击减伤 30%），任意火伤 / 彼岸蝶舞 / 重击 / 落枪可**一击破壳触发「碎冰」高伤与眩晕**（实测 `67 → 29 HP` + `0.83 s` 眩晕）。

### 4. 美术与战斗可读性集中精修

- **平台承托面与门台引导（`src/art/surface_art.gd`）**：可穿透木板顶面补齐 `1–2 px` 暖金古铜亮边、两端铜包角与下方托架，与物理碰撞盒严丝合缝；实体石台增厚立面投影，裂纹石板强化断续深缝与微尘；压暗背景屋檐水平高光，门台与上方门共享暗金菱纹标记。
- **场景纵深与前厅克制（`src/art/wuwang_silhouettes.gd`、`src/art/wing_landmarks.gd`、`src/art/hub_art.gd`）**：望月渡/千篁廊加入近景窄竹影与长廊柱廊、角色经过前景花枝平滑淡出；浮灯楼补垂直索具与错落灯串；赤面岩强化冷窗光、斜旗与断岩剪影；往生堂前厅补木梁明暗与接触影，仅高亮最近一座可用站点，突出右侧无妄坡出发石门。
- **Boss 二阶段地火柱重绘与可读性保护（`src/art/plum_fire.gd`）**：彻底重绘「红梅地火柱」为地面红梅符阵 + 青色安全区指引 + 亮金炽核与翻涌外焰的多层像素火柱；适度压暗血月背景高饱和纯红，收窄 Q 巨幽灵外围过宽泛光；人物靠近左下角时自动柔淡摇杆底图（命中区不变），脚底始终保留清晰短接触影。
- **八套皮肤实机远距轮廓核查（`src/art/outfit_accessories.gd`）**：手机视口比例双姿势 16 组剪影逐一复核，同步接入对应主题色第三跳蝶火。
- **顺带收尾**：修复 `tests/record_night.gd` r7 追敌贴墙通用补跳，修复 Movie Maker 播放四首 `.ogg` 提前退出时的音频收尾清理（4/4 零残留警告）。

---

## 三、全量验收证据汇总

| 验收项目 | 实测结果 | 详细日志 |
|---|---|---|
| **独立隔离全量回归**（本轮二次复跑） | ✅ **3,556 / 3,556**（3,126 M1–M4D + 430 M4E），退出码 0，耗时 177.77 s，0 错误 0 警告 | [verify-suite.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-suite.log) |
| **旧版地图 10 万种子压测（`layout = 3`）** | ✅ 100,000 种子，2,180,947 房间石板状态，1,408 武器握点与镜像全过 | [verify-legacy.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-legacy.log) |
| **新版多幕长廊压测（`layout = 4`）** | ✅ **4,096 种子**，45,056 房间状态，廊宽 `1,920–2,880 px`，敌数 `66–67`，11 种敌人全覆盖 | [verify-wing.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-wing.log) |
| **跨版本旧档迁移（3 阶段进程）** | ✅ `old 48/48` → `migrate 48/48` → `reload 48/48` 全过 | [verify-migrate-reload.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-migrate-reload.log) |
| **主场景冒烟与 Vulkan 图形验收** | ✅ 无头 180 帧退出 0；`render_art.gd` 常规 + 11 无妄 + 19 Boss 图全过 | [verify-render.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-render.log) |
| **同机位前后对比与展品图鉴** | ✅ 14 组高精拼图、45 项 GPU 展品、16 组手机比例皮肤剪影全部 `issues=0` | [verify-comparison.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-comparison.log) · [verify-gallery.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-gallery.log) |
| **全浮标触控一镜通关与二周目冷启** | ✅ 种子 `7728`，161.35 s，58 击杀，20 弹反，Boss 破防，77 魂晶，A 评，0 重复发奖 | [verify-floating.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-floating.log) · [verify-floating-reopen.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-floating-reopen.log) |
| **历史录制器与 Ogg 提前退出检查** | ✅ `record_night` 键鼠 / 触控与 `r7` 追敌回归全通；4 首 Ogg 提前退出 `issues=0` | [verify-night.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-night.log) · [verify-r7.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-r7.log) |
| **Windows 导出与独立冒烟** | ✅ PCK 986 项（0 泄漏），ZIP 解压后独立 Vulkan 180 帧退出 0，0 错误 | [verify-windows.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-windows.log) · [verify-content.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-content.log) |
| **Android 导出、升级签名与扫码回读** | ✅ APK 1,102 项（0 泄漏），v2/v3 同证书签名，`zipalign -P 16 4 OK`，Edge 模拟安卓扫码回读 SHA-256 逐字节一致 | [verify-upgrade.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-upgrade.log) · [verify-qr.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-qr.log) |
| **核心资产与仓库保护** | ✅ 372 张胡桃基础帧 + `player_manifest.json` 共 373 项与 566 项受测源码 SHA-256 漂移均为 0；官模零追踪、正式存档零触碰、未执行 Git 提交/推送 | [verify-final-source.log](file:///D:/code/embersong_builds/M4E-review/logs/verify-final-source.log) |

---

## 四、实拍对比图索引（`M4E-review/sheets/`）

| 拼图文件 | 展示内容 |
|---|---|
| [panoramas.png](file:///D:/code/embersong_builds/M4E-review/sheets/panoramas.png) | 望月渡（2688 px）、千篁廊（2720 px）、伏魂阵（1952 px）三张无间断长廊全景 |
| [bestiary.png](file:///D:/code/embersong_builds/M4E-review/sheets/bestiary.png) | 狂焰山魈、掷岩山魈、赤焰灵泥、玄冰灵泥四新怪图鉴与实战反制 |
| [elements.png](file:///D:/code/embersong_builds/M4E-review/sheets/elements.png) | 赤焰灵泥自爆引燃冥油连锁、玄冰灵泥火伤/重击破壳碎冰实拍 |
| [jump.png](file:///D:/code/embersong_builds/M4E-review/sheets/jump.png) | 望月渡 `152 px` 长台补偿三跳六帧对照（含脚下蝶火与跳键双弧格） |
| [pillars.png](file:///D:/code/embersong_builds/M4E-review/sheets/pillars.png) | 血月二阶段「红梅地火柱」M4D vs M4E 同机位对比 |
| [wall.png](file:///D:/code/embersong_builds/M4E-review/sheets/wall.png) · [sweep.png](file:///D:/code/embersong_builds/M4E-review/sheets/sweep.png) | Boss 战左墙摇杆自动淡出、Q 大招收窄外光晕保持预警清晰 |
| [gallery.png](file:///D:/code/embersong_builds/M4E-review/sheets/gallery.png) · [tower.png](file:///D:/code/embersong_builds/M4E-review/sheets/tower.png) · [cliff.png](file:///D:/code/embersong_builds/M4E-review/sheets/cliff.png) | 千篁廊平台亮边、浮灯楼垂直索具纵深、赤面岩冷窗光斜旗断岩前后对比 |
| [hall.png](file:///D:/code/embersong_builds/M4E-review/sheets/hall.png) · [threshold.png](file:///D:/code/embersong_builds/M4E-review/sheets/threshold.png) | 往生堂前厅木梁明暗接触影与单站点高亮对比 |
| [skins.png](file:///D:/code/embersong_builds/M4E-review/sheets/skins.png) · [controls.png](file:///D:/code/embersong_builds/M4E-review/sheets/controls.png) | 八套皮肤手机实机剪影对照与固定/随手双摇杆多比例布局图 |

---

## 五、手机真机复测建议

1. **覆盖升级与旧档验证**：直接在手机上扫码覆盖安装 `v323`，确认旧存档槽位、未完断点（若有）与摇杆设置完整保留。
2. **多幕连贯长廊爽感**：新开一局无妄坡（`layout = 4`），从「望月渡」一路向东冲过月渡残桥 → 夜竹林 → 沉灯古亭 → 三生祠，体会不黑屏切房的连续推进与前瞻跟镜。
3. **补偿三跳与过门不断步**：在望月渡起手长台和浮灯楼连续轻点三下「跳」体验登高与跳键两格余跳显示；持续按住摇杆穿过望月渡 → 千篁廊房门，验证进房首帧丝滑不断步。
4. **新怪元素互动与 Boss 新火柱**：用纸伞反弹狂焰山魈冲锋与掷岩山魈火岩；在冥油附近击杀赤焰灵泥看连锁爆燃，开彼岸蝶舞/落枪秒破玄冰灵泥冰壳；最终战重点检查二阶段新版红梅地火柱与左墙摇杆自动淡出的清晰度。
