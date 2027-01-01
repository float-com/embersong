# 《烬火长歌》M4F 试玩与终审报告

**结论　第一关工程验收通过，可交付首轮真机试玩。** 模拟触控、图形渲染和安装包检查均通过。安卓实体机的覆盖升级、长时间帧率、拇指遮挡与实体手柄体验留给真机复审。本轮只改往生堂与第一关「无妄坡」，未开放第二大关。

| 项目 | 本次交付 |
|---|---|
| 基线 | Godot 4.8 stable，M4E `d2993a9`，未提交工作区 |
| 总回归 | **4,454 / 4,454**，含 M1–M4E 原有 3,556 项与 M4F 新增 898 项 |
| Android | `com.embersong.wuwang`，`0.3.2-m4f`，versionCode **324**，ARM64，沿用 v323 测试签名 |
| Windows | `0.3.2.4`，x64，ZIP 内仅有 EXE 与 PCK，解压后独立 Vulkan 冒烟通过 |
| 隔离与资产 | 372 张基础帧和 1 份清单的 SHA-256 变化为 **0**。未修改官模原件，未读写正式玩家存档，未执行 commit 或 push |

[打开离线互动复审页](file:///D:/code/embersong_builds/M4F-review/index.html)　·　[90 秒双流派精选](file:///D:/code/embersong_builds/M4F-review/video/Embersong-M4F.mp4)　·　[完整连弩通关](file:///D:/code/embersong_builds/M4F-review/video/Embersong-M4F-Crossbow.mp4)　·　[完整镇狱盾通关](file:///D:/code/embersong_builds/M4F-review/video/Embersong-M4F-Warden.mp4)

## 1　先试玩

1. **安卓**　手机和电脑连接同一可信 Wi-Fi，在电脑桌面打开 [烬火长歌-M4F-安卓试玩](file:///C:/Users/24042/Desktop/烬火长歌-M4F-安卓试玩/)，双击 `手机扫码下载.cmd`。扫码后用浏览器下载 [Embersong-arm64.apk](file:///D:/code/embersong_builds/M4F-review/android/Embersong-arm64.apk)。分享 15 分钟后结束，可双击 `停止分享.cmd` 提前关闭。正式交付时没有常驻分享进程，文件未上传网盘。局域网客户端隔离时可通过 USB 复制 APK。
2. **已有 v323**　点「更新」并保留原应用。若系统提示签名或版本冲突，先取消并保留提示截图，避免误删旧存档。升级后先核对旧槽中的房间、配装和余额。试新玩法请用空槽，保留要继续的旧局。
3. **Windows**　[下载绿色包](file:///D:/code/embersong_builds/M4F-review/Embersong-M4F-Windows-x64.zip)，解压到新目录，保持 `Embersong.exe` 和 `Embersong.pck` 同级。按 F9 切换触控显示。设置里的「镜头景别」可以切换「自动 / 手机近景 / 标准远景」。
4. **首轮配装**　前厅兵器陈列架 → 互动 → 槽位 2 → 逐影连弩或玄铁镇狱盾 → 确认出战配装 → 向右进入无妄坡石门。两把试用武器在新槽首屏可选。默认初装仍为护摩之杖和往生纸伞。
5. **一分钟手感复测**　按住移动并点内弧射击，起跳后继续射击，松手看外圈回弹。迎面靠近石魁时向前化蝶，回身接攻击。在铁索上试上爬、松手、下拉和翻台。第二局把连弩换成镇狱盾，分别试精准弹反和提早举盾，留意只有纸伞能够滑翔。

## 2　两条路线如何核对

在 Windows 上用 Godot 4.8 的 Vulkan Forward Mobile 渲染器和 Movie Maker 录制。视口为 1600 × 720，游戏按每秒 60 帧推进。视频使用游戏实际输出的 PNG 帧和同时录到的 48 kHz 双声道混音，保留前厅、无妄坡、Boss 一阶段和二阶段配乐及音效。**60 FPS 表示成片的时间基准，不能据此推断安卓设备的实时性能。**

脚本 `tests/record_m4f.gd` 继承现有通关驱动，通过前厅兵器架选择配装，读取敌人状态来决定操作时机。界面选择转成屏幕点击，移动使用拖动事件。两条长片分用空存档目录与相同种子 `7728`。脚本没有代扣敌方生命、代发奖励或将角色传送到关底。它能验证规则、关卡和状态衔接，玩家容错感仍需真人试玩。

| 录像 | 片长与总帧 | 击败 / 弹反 / 破防 | 结算与复开 |
|---|---|---|---|
| 双流派精选 | 01:30.000，5,400 帧 | 从两条原片按原速顺剪 9 段 | 只在剪切边缘处理 50 毫秒的音频过渡 |
| 护摩 + 逐影连弩 | 02:27.433，8,846 帧 | 58 / 0 / 0 | A「零伤赤蝶」，35 + 15 + 18 = 68 魂晶，余额 0 → 68 |
| 护摩 + 玄铁镇狱盾 | 02:47.950，10,077 帧 | 58 / 15 / 2 | A「三连破影」，46 + 15 + 18 = 79 魂晶，余额 0 → 79 |

- 两局均经过 11 幕长廊和 4 次过门，进入血月二阶段，看到了生效中的红梅地火，结算后回前厅。两条片记录的是完整主线通关，保留了未探索的支路。两局实际探索均为 5 / 9 个区域。另起进程只载入各自的测试存档，验证 1 劫解锁、已结算关卡无活动断点、魂晶没有重复发放。
- 连弩录像中的 `parry` 是沿用的副手**输入动作名**，装备连弩时发送射击。实际成功弹反次数见终局 Outcome 字段，可查 [连弩录像日志](file:///D:/code/embersong_builds/M4F-review/logs/take-bow.log) 和 [镇狱盾录像日志](file:///D:/code/embersong_builds/M4F-review/logs/take-warden.log)。Boss 战第 7,823 帧发动彼岸蝶舞，下一次状态记录显示生命从 120 变为 90，符合技能消耗当前生命 25% 的设定。「零伤赤蝶」记录 Boss 战是否受过敌方伤害，与全局评级分开。
- 复审页「逐帧复核」提供触点开关、0.25× / 0.5× 慢放、单帧步进、生命与 Boss 血量采样。选中精选片的「在原片查看」可切换到该帧的原始录像。界面辅助标记不写入视频。原始输入、位置轨迹、事件与账单保存在 `evidence/crossbow/` 和 `evidence/warden/`，片段起止见 `video/showcase-edits.json`，起点包含、终点不包含。
- 原片内可直接按章节跳转。三次起跳各按住 3 帧，起按间隔 6 帧，越过高差 152 世界像素的平台，站稳 8 个物理步。该处录像每次按住 50 毫秒。自动化另有 40 毫秒短按覆盖。

| 复审目标 | 原片位置 | 要看什么 |
|---|---|---|
| [望月渡登高](file:///D:/code/embersong_builds/M4F-review/index.html#crossbow/jump) | 连弩 00:12.38 起 | [第 820 帧](file:///D:/code/embersong_builds/M4F-review/video/frames/crossbow/ascent.png) 看余跳弧标、高台落地与卷轴交互 |
| [夜竹林化蝶](file:///D:/code/embersong_builds/M4F-review/index.html#crossbow/dash) | 连弩 00:25.93 起 | [第 1,673 帧](file:///D:/code/embersong_builds/M4F-review/video/frames/crossbow/dash.png) 看过身、落点与追击 |
| [三生祠攀索](file:///D:/code/embersong_builds/M4F-review/index.html#crossbow/chain) | 连弩 00:43.88 起 | 2,659 帧起攀，2,697 帧滑降，2,741 帧翻台，2,756 帧站稳 |
| [连续居合破防](file:///D:/code/embersong_builds/M4F-review/index.html#warden/parry) | 镇狱盾 02:23.25 起 | 在 8,625 / 8,680 / 8,737 帧弹反，Boss 跪地 2.2 秒 |
| [二阶段地火](file:///D:/code/embersong_builds/M4F-review/index.html#warden/fire) | 镇狱盾 02:31.87 起 | 地火柱起爆，9,229 / 9,282 / 9,337 帧再次弹反破防 |
| [入账后回前厅](file:///D:/code/embersong_builds/M4F-review/index.html#warden/receipt) | 镇狱盾 02:39.55 起 | 比较实际击败种类、余额和前厅显示 |

## 3　实现与边界核验

### 镜头、HUD 和右手键

- `camera_framing` 保存为 `auto`、`mobile_close` 或 `standard`。缺项或非法值回到自动。自动模式下，显示触控或宽高比至少 1.85 时启用近景，16:9 桌面键鼠维持 288 世界像素。近景前厅与地牢的竖向基准为 240，画面线性放大 20%。地基新增暗砖和石阶下沿。
- 同一站位下，前厅角色脚底在屏高 80.42%，夜竹林为 80.00%。以 720 高画布计算，分别留 141 和 144 像素至下缘。Boss 近景基准为 256，会随双方拉开距离和高度变化调整。4:3、16:9、20:9、21:9 的边缘与近身配置验证了角色脚底、抬手与至少三条预警带，遮挡处的按键会淡出。
- **身高口径**　同一套基础精灵不改像素，默认待机的非透明基础帧占比从 16.46% 增至 19.75%。加入实装帽饰、披肩与袖饰后，默认待机均值从 17.85% 增至 **21.42%**，奔跑从 16.93% 增至 20.31%。八套装束各帧按六个饰品相位复测，待机均值为 21.42%–24.67%。没有把粒子或武器算进角色高度，长饰品和姿态会改变外轮廓。详见 [基础帧测量](file:///D:/code/embersong_builds/M4F-review/logs/height.log) 和 [实装测量](file:///D:/code/embersong_builds/M4F-review/logs/silhouettes.log)。
- 纯触控肖像 68 × 68，血量与安神横条并置，一行血瓶、卷轴与魂币。左上占高 114 / 720，约 **15.83%**。波次移到顶部，地图减淡，底部四格不绘制。F9 + 手柄混输保留底栏，按键避让底栏。
- 核心四键按右下、正上方、左侧、内弧依次为攻击、跳、化蝶、副手。攻击半径基准 54，跳键保留两格余跳弧。外圈保留蝶舞、安神与局内战术键，互动随场景和站点出现。
- 4 场景 × 4 比例 × 2 预设 × 3 缩放共 96 组，最小圆边净距 **24.69** 画布像素。每组均核对布局和中心触摸派发。独立追加 10 档宽度、6 组安全区、2 预设、4 场景、0.80–1.30 每 0.01 一档，合计 24,480 组几何检查。220,320 个可见按键的最小圆边净距 **24.27**，两侧命中区各扩 6 后余 12.27。为保留地图、摇杆与按键间距，大缩放在空间不足时按可用区域封顶。追加测试使用逻辑画布裁边，不模拟各厂商的系统手势抢占。

[20:9 镜头](file:///D:/code/embersong_builds/M4F-review/sheets/lens-1600.png)　·　[21:9 镜头](file:///D:/code/embersong_builds/M4F-review/sheets/lens-1680.png)　·　[4:3 Boss](file:///D:/code/embersong_builds/M4F-review/sheets/boss-hud.png)　·　[极远两端](file:///D:/code/embersong_builds/M4F-review/screenshots/actions/opposite-960.png)　·　[混合输入](file:///D:/code/embersong_builds/M4F-review/screenshots/after/mixed-1600.png)　·　[安全区日志](file:///D:/code/embersong_builds/M4F-review/logs/sweep-insets.log)

### 化蝶、背刺和铁索

- `dash_phase.gd` 只暂时关掉敌人碰撞。400 × 0.215 秒给出 86 世界像素的正常穿距，无敌保持 0.28 秒。仍重叠时顺行滑出，额外穿体至多 0.14 秒，不延长无敌。实体墙始终可碰撞。若墙挡住出口，按缺口让重叠敌体做受墙约束的分离，避免角色向前侧弹回。起手和穿出时生成蝶影与「蝶舞 · 穿背」反馈。
- 60 / 100 Hz、双向、盾卫 / 石魁 / Boss / 并排双石魁 / 反向山魈、起点偏移 0 / 8 / 35 / 50，**80 / 80** 到达背面。最小角色与末敌中心横距 24.50，最大反向位移 0。另有空墙与墙角夹怪断言。独立试验再用山魈实际冲锋逻辑和 382 像素每秒的初速，30、50、60、90、100、120 Hz 双向共 72 次全部穿出且无掉血。12 次不化蝶对照均受到伤害。结果限定在这些物理配置内。
- 首轮图形验收暴露了短刃背刺退化。相距 48 像素发起化蝶后，落点相距 38 像素，原双刃第一刀的滑步加速不足。现在玩家在化蝶冷却期发起双刃第一击时，从原定义的滑步速度起步，仍走真实移动和碰撞，不扩大刀刃判定。原 M3A 站位和伤害断言保持不变。新增 8 条覆盖左右、60 / 100 Hz、命中与过远应落空两种结果。
- `climb_motion.gd` 和 `climb_chain.gd` 共同处理武器收背、换手、脚部蹬链、链身微摆、下滑音效与金色火花。每 17 世界像素推进换手节拍，停留不空转。60 / 100 Hz 实测伸缩约 0.95–1.05，最大倾斜约 5.49°，链顶翻越时长目标 0.14 秒，采样到 8 / 14 个有效帧。

[石魁穿背](file:///D:/code/embersong_builds/M4F-review/sheets/dash-golem.png)　·　[Boss 穿背](file:///D:/code/embersong_builds/M4F-review/sheets/dash-boss.png)　·　[双刃回身背刺](file:///D:/code/embersong_builds/M4F-review/screenshots/render/m3a-behind.png)　·　[冲锋对照](file:///D:/code/embersong_builds/M4F-review/logs/live-charge.log)　·　[攀索连拍](file:///D:/code/embersong_builds/M4F-review/sheets/chain.png)

### 三系武器与存档

两槽直接出招，换手会互换槽位、精炼和联动词缀。槽位 1 用 J / 鼠标左键 / 手柄 X，槽位 2 用 K / 鼠标右键 / RB，键盘 X 或触控「换手」调换位置。防御武器所在槽显示弹反，射击武器显示弹药弧，副近战显示副攻。双近战或近战 + 远程无法弹反。拒绝双防御导致无攻击手段的配装。赤梅折扇保留原三段中距折返。

| 兵器 | 机制与本轮核验 |
|---|---|
| 逐影连弩 | 8 发，可走射、空射和按住连发。血梅香、灼烧或冥油目标必暴 |
| 落梅神弓 | 5 发，短蓄力贯穿。距离至少 96 世界像素或第二个及之后目标必暴，火箭一击破冰 |
| 赤蝶符镖 | 6 组，每组两枚弧线追踪。对同一目标连续第三镖必暴，每组一次 1/3 挂梅判定 |
| 往生纸伞 | 11 帧，2.5 倍弹幕反射，子弹时间，1.5 秒内下一次主手必暴，独享空中滑翔 |
| 玄铁镇狱盾 | 13 帧，未精确弹反时举盾保护期减伤 65%。反震击退与削韧，实际撞墙可额外追伤 25% 并眩晕约 1 秒 |
| 炽羽梅心镜 | 11 帧，3 倍反射，攻击者叠 2 层血梅，追发 3 矢并额外回复 18 安神 |

- `ranged_volley.gd` 处理扫掠命中、墙体遮挡、贯穿顺序、按次消耗、自动回弹和击杀回收。连弩、神弓、符镖分别在停射 0.48、0.74、0.52 秒后开始补弹。远程击杀和近战补刀都会回收附着弹药。
- **远投边界**　投掷距离 260 像素时，符镖可能尚未命中就已自动回满。复测发现原先与弹药绑定的挂梅判定会一起丢失。现由飞镖保留本次判定，命中存活目标后同时消耗双镖的标记。固定触发与不触发两种投掷，分别做直接命中、飞行中 JSON 存取后命中，四项均验证双镖共用一层上限，不会重复补弹。
- `arsenal_extra_art.gd` 提供独立图标和武器造型。`guard_arts.gd` 处理镇狱盾震波与梅心镜反击。兵器架可翻页预览其余三把，局内实际装备后永久收录。72 个种子的开局台、商店、带品质物品池均见到五把新增兵器。全部验证 +1 / +2、词缀重铸、局内与永久配装、非法 ID 拒绝及在途弹道恢复。
- 扩展兵器池只在 layout 4 新局记录 `arsenal_version = 1`。缺少该字段的旧地图用原商品池重建，不把新武器强塞进旧断点。M4E 生成的 layout 1 / 2 / 3 / 4 各 8 个存档在新版本重读，原地图结构以及再次序列化恢复均通过。永久档缺项延续默认配装。
- **动作中途迁移**　用 M4E 的 5 把原有主武器分别搭配纸伞，双向、两种槽位顺序、普通攻击 / 化蝶 / 举伞，分别在第 1 帧和第 8 帧记录，共 120 份 JSON 动作快照。M4F 新进程逐份验证旧格式、还原动作、继续 49 个物理步，检查冲刺方向、弹反剩余时长、攻击进度、落地和敌人碰撞恢复。全部通过。此处只测动作块，完整局内地图另由上面的 32 份临时档验证。

[兵器图鉴](file:///D:/code/embersong_builds/M4F-review/sheets/arsenal.png)　·　[兵器架](file:///D:/code/embersong_builds/M4F-review/screenshots/actions/rack.png)　·　[M4E 生成](file:///D:/code/embersong_builds/M4F-review/logs/legacy-old.log)　·　[M4F 恢复](file:///D:/code/embersong_builds/M4F-review/logs/legacy-new.log)　·　[动作截取](file:///D:/code/embersong_builds/M4F-review/logs/combat-m4e.log)　·　[动作续接](file:///D:/code/embersong_builds/M4F-review/logs/combat-m4f.log)　·　[独立回放](file:///D:/code/embersong_builds/M4F-review/logs/compatibility.log)

### 结算面板

`field_menu.gd` 将新版结算委托给 `settlement_panel.gd`、`settlement_layout.gd` 和 `settlement_ornament.gd`。胜利用暖金朱漆、蝶光和红梅，败北用幽青灯火与夜雾。按当前装束显示独立肖像、台词、评级印章与称号。五项战绩、一到两行有效击败卡、六项魂晶账单、余额变化、荣誉与碑文、回前厅与返回标题的按钮分别排版。零击败时显示「此行轻装探路 · 尚未斩敌」。

两种主题 × 5 档宽度 × 0–11 种击败组成 120 组布局。逐组检查实际字体测量框、面板和按钮边界、卡片间隔及零计数过滤。另测 8 套独立肖像与触屏、鼠标、键盘、手柄的按压和单次确认。对比图使用固定战绩以方便比较，图鉴和动作连拍也会预置站位、装备、敌人或受击时机。真实通关的账单另存于两条录像中。

[20:9 胜负对照](file:///D:/code/embersong_builds/M4F-review/sheets/result-1600.png)　·　[4:3 胜负对照](file:///D:/code/embersong_builds/M4F-review/sheets/result-960.png)　·　[零击杀](file:///D:/code/embersong_builds/M4F-review/screenshots/actions/outfit-0.png)　·　[八套肖像](file:///D:/code/embersong_builds/M4F-review/sheets/portraits.png)　·　[854 × 720 窄屏](file:///D:/code/embersong_builds/M4F-review/screenshots/after/victory-854.png)　·　[连弩实录账单](file:///D:/code/embersong_builds/M4F-review/video/frames/crossbow/receipt.png)　·　[镇狱盾实录账单](file:///D:/code/embersong_builds/M4F-review/video/frames/warden/receipt.png)

## 4　复测范围与结果

在工程外投影并核对运行所需的源码、测试、项目设置和资产，单独设置应用数据、临时目录和用户配置路径。导出只对隔离副本切换签名流程。本轮没有从原工程目录启动游戏或编辑器。[对照记录](file:///D:/code/embersong_builds/M4F-review/logs/check-projection.log) 同时复核了测试、两条录像、冷启动与打包副本。测试存档和演示场景均未进入安装包。

| 最终验收 | 结果 |
|---|---|
| [M4E 基线](file:///D:/code/embersong_builds/M4F-review/logs/before-suite.log) | 3,556 / 3,556 |
| [完整回归](file:///D:/code/embersong_builds/M4F-review/logs/full-final.log) | 4,454 / 4,454。M4F 镜头、触控和化蝶 419，兵器 101，战斗 102，攀索 16，结算 260 |
| [主场景](file:///D:/code/embersong_builds/M4F-review/evidence/status/smoke.txt) | 无头 180 帧，正常退出 |
| [旧布局](file:///D:/code/embersong_builds/M4F-review/logs/layout3.log) | 100,000 个种子，范围 −50,000 至 49,999。验证 2,180,947 个房间状态与 1,408 组握点、镜像 |
| [长廊](file:///D:/code/embersong_builds/M4F-review/logs/layout4.log) | 4,096 个种子，45,056 个状态。房宽 1,920–2,880，保留两跳可达的主路线、密室及返程 |
| [Vulkan 完整图形回归](file:///D:/code/embersong_builds/M4F-review/logs/render-art.log) | 121 张图，包含调色、剪影、闪白、战斗和界面。设备为 Intel Iris Xe，Vulkan 1.3.250，Forward Mobile |
| [定点对照](file:///D:/code/embersong_builds/M4F-review/logs/vulkan-after.log) 与 [动作分镜](file:///D:/code/embersong_builds/M4F-review/logs/vulkan-actions.log) | M4E、M4F 各 23 张，同一套截帧脚本。M4F 再拍 49 张动作与肖像。连同完整图形回归共 216 张 |
| [独立复跑](file:///D:/code/embersong_builds/M4F-review/logs/independent.log) | 全新隔离副本运行 RecheckM4F 的 All，包含两局无头通关、各自冷启动。最终各阶段退出码均为 0，日志错误与警告均为 0 |
| [双流派精选](file:///D:/code/embersong_builds/M4F-review/logs/verify-video-showcase.log) / [连弩](file:///D:/code/embersong_builds/M4F-review/logs/verify-video-crossbow.log) / [镇狱盾](file:///D:/code/embersong_builds/M4F-review/logs/verify-video-warden.log) | H.264，1600 × 720，恒定 60/1，AAC 双声道 48 kHz。FFprobe 逐片核对帧数、声画时长和章节，FFmpeg 全片解码 |

录制与无头验收各自从空槽出发，使用不同进程。连弩的 1,640 条触摸事件、2,704 行状态记录以及镇狱盾的 1,412 条触摸事件、3,130 行状态记录分别逐字节相同。排除无头模式未播放的音乐事件后，游戏事件分别为 101 和 109 条，顺序、帧号和内容一致。每次运行单独生成局号，账单与解锁结果一致。查看 [逐项比对](file:///D:/code/embersong_builds/M4F-review/logs/route-match.log) 和 [核对脚本](file:///D:/code/embersong_builds/M4F-review/evidence/check_route_match.py)。

两条视频的图像、输入记录和生命曲线各自取样。日志里的状态可能比已经绘制的画面晚一个物理步，逐帧看攻击时请同时参考画面和输入。检查三条影片每一帧的显示时间戳，均从 0 起步并以 1/60 秒递增。精选片 9 段全部按剪辑表映射回两条长片，核对每帧的 100 × 45 亮度缩略图和左右声道。为避免淡入淡出与编码边缘影响，每段音频比对略去两端各 100 毫秒。5,400 帧的平均亮度绝对误差为 0.129 / 255，单帧均值最高约为 0.4902 / 255，9 段中最低音频相似度为 0.99847。使用 [剪辑核对脚本](file:///D:/code/embersong_builds/M4F-review/evidence/check_movie_edits.py) 独立比对，详见 [复核结果](file:///D:/code/embersong_builds/M4F-review/logs/check-movie-edits.log)。

原 3,556 项均保留。冲刺断言的文字从 70.35 更新到 86，位置精度和无敌判断未放宽。旧副手近战的两处键名判断同步为「副攻」。11 种击败卡的单行次序改为 6 + 5 两行，保留原有宽度与面板约束，增加卡片两两碰撞和第二个按钮的避让。保留原先的存档、击中、几何和伤害断言。

### 调试期间发现的问题

1. **双刃背刺与远投挂梅**　两处均先用反例确认，再修复并加入常规回归。原始失败和修复后日志见 [过程记录](file:///D:/code/embersong_builds/M4F-review/evidence/diagnostics/README.md)。
2. **落枪计时受并行负载影响**　早期一次全量跑到 4,441 / 4,442，旧 M3.5 测试要求 25 个物理步内收完落枪后摇。它跨过一段按实际时间判定的 65 毫秒顿帧。积压的物理步在极短时间内连续执行时，游戏仍判定处在顿帧。M4E 和 M4F 的分组复现均能触发。切换测试用固定时钟，各连续 6 轮 × 35 条全过。正式验收保留原时钟和原判定，单独跑的 4,454 条也全部通过。重负载机器仍可能见到这项波动。
3. **同时启动两路 Vulkan 录制时出现一次设备丢失**　早期盾牌录制中断，未使用任何中断片段。仅凭 Godot 日志无法确认具体驱动原因。最后两路按顺序独立实录并完整解码。建议复审时避免同时导出两路 Movie Maker。
4. **临时素材**　工程外的 `.M4F-dev` 保留两次旧试录产生的临时帧与两条成片的 PNG / WAV 源序列。自动审批拦截了清理旧试录临时帧的命令，仅提示策略阻止。这些原始序列合计约 19.5 GiB，未进入复审压缩包和游戏安装包。
5. **验证范围**　电脑上的模拟触控与浏览器手机视口能检验触摸派发和下载链路。它们无法测出设备实际帧率、发热降频、系统边缘手势、刘海遮挡与长时间手部疲劳。未在安卓实体机上安装或升级，也未用实体手柄走完整关。

## 5　发布核验

| 交付物 | 字节数 | SHA-256 |
|---|---:|---|
| [Embersong-arm64.apk](file:///D:/code/embersong_builds/M4F-review/android/Embersong-arm64.apk) | 53,396,936 | `FA6529AC48FA96E6A68875A0FD75A3370EB8DC70788B4BF3B53CD64A2CE7434D` |
| [Embersong-M4F-Windows-x64.zip](file:///D:/code/embersong_builds/M4F-review/Embersong-M4F-Windows-x64.zip) | 63,452,049 | `7AC67FFCC2BA8B2BC72ECAD84DBEA558EB4F6254B23A5C72B85A828C8F135617` |

- **Android**　minSdk 24，targetSdk 36，仅 arm64-v8a，release，debuggable=false。与 v323 相同包名和证书，版本号从 323 递增至 324。APK v2、v3 签名验证通过。证书 SHA-256 为 `71b6b430c5cd4c3cd4d3ef48b3e5e3dd1c158579ce1447ee84505199a140ef2f`。通过 `zipalign -c -P 16 4`，两份原生库的全部 PT_LOAD 段对齐为 16 KiB。[签名与清单](file:///D:/code/embersong_builds/M4F-review/logs/verify-apk.log) · [ELF 检查](file:///D:/code/embersong_builds/M4F-review/logs/verify-elf.log)
- **主题图标**　未签名导出物漏带编译后的 `res/mipmap-anydpi-v26/themed_icon.xml`。签名前从本机 Godot 4.8 对应模板补回原始 548 字节，校验其余 1,119 项内容指纹无变化，重新对齐、签名。AAPT2 诊断为 0。复建时含此步骤的 [RestoreIcon.ps1](file:///D:/code/embersong_builds/M4F-review/RestoreIcon.ps1) 只用于未签名文件。[核验记录](file:///D:/code/embersong_builds/M4F-review/logs/themed-icon.log)
- **Windows**　核验 ZIP 内容、EXE 版本和解压文件哈希。解压至独立目录，用隔离用户数据启动实包 180 帧，确认使用 Vulkan，正常退出。[启动日志](file:///D:/code/embersong_builds/M4F-review/logs/verify-win.log)
- **资源**　Android 包中 1,123 个条目，Windows PCK 中 1,004 个条目。各含全部基础帧、清单、4 份游戏音乐和本轮功能资源，按检查规则均无禁入条目。测试脚本、存档、官模目录、构建工具和签名私钥均不随游戏发布。复审包另含测试证据和可读的源码差异，请单独使用 APK 或 Windows ZIP 分发试玩。[包内核查](file:///D:/code/embersong_builds/M4F-review/logs/verify-content.log)
- **桌面扫码**　二维码回读、下载响应头、部分请求、完整下载和文件 SHA-256 比对通过。在 Edge 的 360 × 740 模拟安卓视口中点击下载，文件指纹与正式交付的 APK 一致。只在本机验证，未向公网或云盘上传。[下载测试](file:///D:/code/embersong_builds/M4F-review/logs/phone.log)

## 6　交给复审者

解压完整复审包，直接双击 `index.html`。所有图片、视频、轨迹和对照均相对当前目录读取，无需联网或启动服务。网页版报告见 `report.html`。如果只转交玩家试玩，可直接发对应的游戏包。

用 Edge 在 6 种窗口尺寸下检查了布局。在 1,440 × 900 与 360 × 780 两个视口中还验证了对照滑杆、图鉴、三条视频、逐帧前进和后退、精选与长片互跳、章节定位、触点叠加与慢放。报告页另测 5 种尺寸。查看 [复审页实测](file:///D:/code/embersong_builds/M4F-review/logs/site-test.log)、[报告检查](file:///D:/code/embersong_builds/M4F-review/logs/reader-test.log) 和 [逐帧复核截图](file:///D:/code/embersong_builds/M4F-review/evidence/browser/site-scope1440.png)。

1. **校验交付**　在复审目录用 PowerShell 7 运行以下命令。第一行只校验本包，第二行额外对照原工程和本机桌面。清单覆盖包内各文件，自身除外。

```powershell
pwsh -NoProfile -File .\VerifyDelivery.ps1
pwsh -NoProfile -File .\VerifyDelivery.ps1 -Source 'D:\code\embersong' -Phone 'C:\Users\24042\Desktop\烬火长歌-M4F-安卓试玩'
```

2. **独立复跑**　脚本只复制清单所列的 586 个文件，逐项检查 SHA-256，目标为全新临时目录。源目录变化会中止复跑，便于确认复审版本。默认使用本机 Godot 4.8 路径，可用 `-Source`、`-Godot` 和 `-Out` 覆盖。脚本默认运行 Smoke 与 Full，All 增加图形、定点截图、压力与通关复开。它不承担重新签名或导出成片的工作。

```powershell
pwsh -NoProfile -File .\RecheckM4F.ps1 -Stages All
```

要验证跨版本读取，可在同一个复审包中单独运行下列命令。它用新副本载入 32 份 M4E 临时地图档和 120 个动作块，校验输入样本未被改写。样本均由脚本生成，无正式存档。

```powershell
pwsh -NoProfile -File .\RecheckCompatibility.ps1
```

3. **检查差异**　[源码差异](file:///D:/code/embersong_builds/M4F-review/evidence/M4F-changes.patch) 包含修改的 38 个文件与新增的 20 个文件，共 58 个工程文件。已在单独的 M4E 副本应用并验证，从 566 个文件得到与测试版本逐字节一致的 586 个文件。当前工作区已经包含这些改动，无需再次应用。报告、施工单、复审资料均不在源码差异中。工作区根目录另有来源未确定的未跟踪文件 `306`，大小为 3 字节，本次保留，已排除在源码差异和两个游戏包外。可查 [改动清单](file:///D:/code/embersong_builds/M4F-review/evidence/changes.txt)、[还原验证](file:///D:/code/embersong_builds/M4F-review/logs/review-patch.log)、[测试版本指纹](file:///D:/code/embersong_builds/M4F-review/evidence/tested-source.csv) 与 [受保护指纹](file:///D:/code/embersong_builds/M4F-review/evidence/protected.csv)。
4. **回看证据**　`logs/` 与 `evidence/status/` 记录重验结果，`evidence/diagnostics/` 留下早期失败和复现条件。截图见 `screenshots/before`、`after`、`actions`、`render`。精选使用的剪辑点在 [片段表](file:///D:/code/embersong_builds/M4F-review/video/showcase-edits.json) 内。帧号从 0 计，播放页的轨迹每 3 帧采样一次，触点用原始事件表示，轻点松开后的淡出仅为读图辅助。

### 真机复审清单

| 操作 | 通过标志 |
|---|---|
| 在保留 v323 的设备更新并核对旧槽，只在空槽开始新局 | 原槽、永久解锁、配装、货币符合更新前记录，旧图与旧设置可读 |
| 同一站位切换「自动」「手机近景」「标准远景」，左右各旋转一次 | 近景脚底有余量，缺口不遮住按键与血量，纯触控无重复底栏。接手柄时底栏回归 |
| 试固定与随手摇杆，横移中跳三次、射击、化蝶穿怪、立刻回身 | 手指不必盖住中心战斗区，没有误取消、误落枪、穿墙或弹回 |
| 两套配装各通关一次，另做一次零击杀败北 | 连弩不产生弹反，盾牌可精准反击或减伤。胜负不同，击杀和到账与本局相符，重启后不重复发奖 |
| 地火密集时开启大招，持续游戏 15 分钟以上 | 看得清脚底、预警与跳键余量。记录机型、系统版本、发热、帧率变化与发生问题的区域 |

发现异常时请优先记录版本、机型、屏幕比例、摇杆模式、触控缩放、配装、关卡和录像时间点。通关对照可直接引用复审页中的路线与原片帧号。
