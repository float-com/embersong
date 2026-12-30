# 《烬火长歌》M3.5.2 试玩与复验手册

> 本文档对应 **M3.5.2 / M3.5.3 专项收尾版**（已合入 Codex 对 M3.5.1 与 M3.5.2 两轮独立复审的全部修复项，保留 `M3_5_1_PLAYTEST.md` 并在第 40 行同步勘误；不提前进入 M3B）。

---

## 一、快速启动与隔离试玩

- 正常试玩：双击 [Play-Game.cmd](Play-Game.cmd) 启动游戏。
- 隔离存档启动（绝不触碰玩家正式存档 `user://saves`）：

```powershell
$godot = "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe"
$iso = Join-Path $env:TEMP ("embersong-m352-playtest-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $iso | Out-Null
$orig = $env:APPDATA
$env:APPDATA = $iso
try {
    & $godot --path "D:\code\embersong" -- --slot=1 --seed=7726
} finally {
    $env:APPDATA = $orig
}
```

---

## 二、本轮修复要点与试玩核对清单

### 1. 全入口统一存档保护（P0）
- **未来版本整槽只读**：只要任一槽位的 4 个文件（`slot_N_meta.json` / `.bak`、`slot_N_run.json` / `.bak`）中出现高于当前版本的 `schema_version > 1`、`expedition_version > 2` 或 `layout_version > 3`，整槽进入只读锁定。
  - 标题展示可只读回退查看合法 `.bak`，但**不自动写回、不轮换、不删除、不发出 `save_recovered` 误导提示**。
  - 进入练功庭院按 `C` 换装可临时试穿并提示「本槽位存档受保护，本次仅临时试穿」；按 `F` 保存、击杀、完美弹反、阵亡清理及直接调用 `save_meta`/`save_run`/`clear_run`/`clear_unreadable_slot`/`settle` 均拒绝写入，四文件存在性与原始字节完全不变。
- **无备份损坏层保护**：仅存损坏 `meta` 或损坏 `run` 且无有效备份时，绝不用内存默认值覆盖原文件，也不会新建 `.bak`。
- **损坏 `meta` + 有效 `run` 共存**：标题页「继续闯关」保持禁用状态，玩家可点击 **「新开一局」 → 「仅清除损坏永久档」 → 「保留有效断点」 → 「继续闯关」** 找回原局 `run_id` 与全部进度，不再静默覆盖有效断点。
- **结算中断后练功房保存**：若局内结算已写入 `settled_run` 回执但进程在删档前意外退出，标题页只读显示空槽，进入练功庭院时复用统一已结算判定清理过期旧档，按 `F` 可正常保存练功断点，同时保持活跃未结算断点、损坏层与未来版本保护，且绝不重复发放魂晶。

### 2. 布局 v3 必填成长字段与弹体快照校验（P1）
- 布局 v3 存档中 `extras.scrolls`、`extras.reforge_count`、`extras.weapon_synergies`、`extras.gadget_synergies` 全部为必填项。主档缺失任一项或类型/范围非法时，`Run.valid_data()` 与 `restore()` 直接拒绝且不污染当前局；若磁盘有完好 `.bak` 则自动回退恢复成长进度（如 `[2,1,1]` 卷轴与暗窖断点），无备份时进入受保护损坏态。
- 反弹箭 / 鬼火的 `syns` 仅允许出现在 `reflected == true` 的 `arrow`/`wisp` 上，且必须为无重复、至多 2 条的往生纸伞合法触发词缀；重复词缀（`["spread_wisp","spread_wisp"]`）、未知词缀（`["unknown"]`）、非反弹弹体夹带词缀、或任何非 `trinity` 弹体夹带 `syn_wisp`（无论 `true`、`false` 或非布尔值）均在读档前直接拒绝。

### 3. 赤面石魁宝匣完整保留两条联动词缀（P1）
- 种子 `7726` 进入 `r14`（赤面岩）击败赤面石魁，掉落的 **石魁宝匣** 完整保留生成器抽出的 +2 绝品兵器、基础词缀与 **两条联动词缀**（在种子 `7726 / r14` 中为 **+2 往生镇魂镰 · 残忍 · 霜华凝滞 · 血梅共振 +50%**）。
- 未开箱存读、对比卡预览、取消重开、确认装备及装备后存读均保持一致；重铸已装备武器不会反向修改地图数据。

### 4. 实体阻挡感知的破板通路验证（P1）
- `DungeonGenerator` 的 `safe_surfaces()`、`_open_slab_gaps()`、`_edge_valid()` 与 `valid_room_states_diag()` 现按玩家 `14×28` 碰撞体与真实 `Layers.WORLD` 实体计算单一连续净宽（`≥ 24 px`）、头部净空（`≥ 32 px`）与铁链通道净空（每侧 `≥ 8 px`），绝不合并断开的窄缝。
- 正常种子 `7726` 与 `-50000…49999` 全量 10 万种子压测均通过；人工构造的封口、过窄单缝、断开双窄缝、入口可进但回程切断、暗窖内部贯通石柱、以及未破板时的旁路漏口（含多暗窖独立核对）均会被精确拒绝并输出 `seed / room / broken / 阻塞原因`。

### 5. 夜行市重铸炉排版与暗窖铁链回程引导（P2）
- **重铸炉（`7726 / r10`）**：说明拆分为两行短句并由 `FieldMenu` 按实际字体像素宽度自动换行、动态计算面板高度；在 `1280×720` 下保持单行宽敞排版，在极窄内部视口（如 `540×720`、`420×720`）下自动切换为**双行选项排版（首行名称 + 独立价格位，次行完整词缀）**并动态增高行高与点击区，确保标签、词缀与价格零重叠、零截断。修前修后同条件对照见 `docs/showcase/m352/`。
- **暗窖铁链回程操作（`7726 / r3`）**：

| 输入设备 | 上爬靠近洞口 | 洞口翻上主路（参考：脚底 `Y ≤ 228`） | 注意事项 |
|---|---|---|---|
| **键鼠（WASD）** | 在 `x ≈ 432` 处按住 `W` 垂直上爬 | 接近洞口（`Y ≤ 228`）时加按 `D`，保持 `W + D` 向右落至主路约 `(495, 240)` | 全程只按 `W` 不推横向方向会在脱离链顶后直落回暗窖 `(432, 320)` |
| **键鼠（方向键）** | 按住 `↑` 垂直上爬 | 接近洞口时加按 `→`，保持 `↑ + →` 向右落至主路 | 松开后可随时再按 `↑` 重新抓链 |
| **手柄（模拟验证）** | 左摇杆 / 十字键向上 | 接近洞口时推向右上并保持 | 保留自由方向控制，无强制传送 |
| **F9 触控（模拟验证）** | 虚拟摇杆向上 | 接近洞口时推向右上并保持 | 亦可使用左侧石阶（`352..384, Y=304`）+ 单向石跳台（`384..424, Y=282`）跃回主路 |

> **设备验证边界**：键鼠输入、模拟手柄与 F9 模拟触控已通过桌面自动化与实机回放验证；Android / iOS 真机与实体蓝牙/USB 手柄仍待真机实测。

---

## 三、隔离验收命令

所有测试均在独立临时副本与隔离 `%APPDATA%` / `%TEMP%` 目录下执行，绝不读写玩家正式存档：

```powershell
$godot = "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe"
$root = "D:\code\embersong"
$iso = Join-Path $env:TEMP ("embersong-m352-verify-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $iso | Out-Null
$origAppData = $env:APPDATA
$env:APPDATA = $iso
try {
    & $godot --headless --path $root --script "res://tests/run_tests.gd"
    if ($LASTEXITCODE -ne 0) { throw "自动化测试失败" }
    & $godot --headless --path $root --quit-after 180
    if ($LASTEXITCODE -ne 0) { throw "主场景冒烟失败" }
    & $godot --headless --path $root --script "res://tests/m2_stress.gd"
    if ($LASTEXITCODE -ne 0) { throw "10 万种子压测失败" }
    & $godot --path $root --resolution 1280x720 --script "res://tests/render_art.gd"
    if ($LASTEXITCODE -ne 0) { throw "Vulkan Mobile 图形验收失败" }
    & $godot --headless --path $root --fixed-fps 60 "res://tests/record_m351.tscn" -- --movie-timing --from="$root\tests\fixtures\m351_r3_entry.json"
    if ($LASTEXITCODE -ne 0) { throw "暗窖连续输入回放失败" }
    & $godot --headless --path $root --fixed-fps 60 "res://tests/record_m351.tscn" -- --movie-timing --reforge-demo --from="$root\tests\fixtures\m351_shop_entry.json"
    if ($LASTEXITCODE -ne 0) { throw "重铸联动输入回放失败" }
} finally {
    $env:APPDATA = $origAppData
}
```
