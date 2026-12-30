# 《烬火长歌》M3.5.1 试玩与复验手册

> 本文档对应 **M3.5.1 修复与独立验收版**（保留 `M3_5_PLAYTEST.md` 与 `M3A_PLAYTEST.md` 供跨版本对照；不提前进入 M3B）。

---

## 一、快速启动与隔离试玩

- 正常试玩：双击 [Play-Game.cmd](Play-Game.cmd) 启动游戏。
- 隔离存档启动（不影响正式玩家 `user://saves`）：

```powershell
$godot = "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe"
$iso = Join-Path $env:TEMP "embersong-m351-playtest-appdata"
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

## 二、固定种子 `7726` 推荐复验路线（布局 v3）

- **推荐种子**：`7726`（布局版本 `layout_version = 3`）
- **房间与武器**：
  1. `r0`（望月渡）：拾取 **赤梅折扇**（主槽）或 **鬼火灯笼**（副槽 2），穿门入 `r1`。
  2. `r1`（荒竹道）：击败巡夜敌群，拾取 **幽冥双蝶刃**（非护摩主武器），穿门入 `r2`（残塔梯）攀爬至 `r3`。
  3. **`r3`（千篁廊）完整立体验证**：
     - **铁链攀爬与脱离**：走到西侧铁链（`x = 122, top = 128, bottom = 236`），按 `W / ↑` 上爬穿过木栈（`y = 176`），再按 `S / ↓` 一路下爬至实地（`Y = 240`）；到达实地/链端即刻脱离，持续按住下方向不反复抓回，直接按 `D / →` 无需跳跃即可走开。
     - **链旁木台下穿优先**：跳上 `y = 176` 单向木栈（靠近 `x = 122` 铁链），**先按住 `S / ↓` 再按 `Space`**，优先顺畅下穿木台，不误抓链、不向上起跳、不触发下砸。
     - **非护摩武器双下砸与破板**：跳过地刺（`x = 296`）与石阶台（`x = 356..392, Y = 224`），站上发光的实心裂纹石板（`x = 400..464, Y = 240`，实心 `WORLD` 碰撞，直接按 `S + Space` 无法下穿绕过）。起跳后在空中按 **`S + Space`** 或 **`S + J`**（若按 `X` 换手至槽 2 则为 `S + K` 或 `S + Space`，纸伞所在槽仍触发招架），以 **幽冥双蝶刃** 砸碎石板（`60 ms` 破板顿帧、单次下震与碎石、带实墙视线判定的震击眩晕/伤害暗窖守卫）。
     - **下沉暗窖（`Y = 320`，低于主路 `80 px`）**：落入实心石砌暗窖（横向范围 `x = 352..544`，高度 `Y = 256..320`，相机无露底且脚底位于底部技能栏上方），击败被震晕的巡夜阴兵（`436, 319`），右行至 **`(508, 320)`** 按 `F` 研读 **三色威力卷轴**。
     - **暗窖内冷启动续玩**：按 `Esc` → 选 `保存并返回标题` → 标题页按 `Enter` 继续闯关，角色恢复在暗窖 `Y = 320`、裂口保持开启、已领卷轴不再刷新。
     - **可见路线返回主路**：
       - **路线 A（铁链，M3.5.2 勘误修正，详见 `M3_5_2_PLAYTEST.md`）**：回到暗窖铁链（`x = 432, top = 204, bottom = 316`，视觉锚定于石口边缘，破板前不可隔板抓取），先按住 `W`（方向键 `↑`；手柄/触控向上）垂直上爬，接近洞口（脚底 `Y ≤ 228`）时加按 `D`（方向键 `→`；手柄/触控推向右上）并保持 `W + D`，向右翻上主路 `Y = 240`（约 `(495, 240)`）。若全程只按 `W` 不推横向方向，脱离链顶后会直落回暗窖 `(432, 320)`，松手后可再次按 `W` 重新抓链。
       - **路线 B（石阶 + 返回跳台）**：沿暗窖西侧实心石阶（`352..384, Y = 304`）跳上单向石跳台（`384..424, Y = 282`），再经 `400..464` 裂口跃回主路 `Y = 240`（五把主武器均可无遗物完成）。
       - 离房入 `r2` 或 `r4` 再返回 `r3`，石板开口与已领奖励持续保留。
  4. **`r10`（夜行市）重铸与同款换词缀**：
     - 走向 **词缀重铸炉**（`508, 240`）按 `F`，面板清晰标明纸伞词缀仅在 **招架近战或反弹弹幕命中时触发**；重铸价格按 `25 → 40 → 55 → 70 → 85` 封顶递增，有替代项时不重复洗出相同词缀，取消/钱不足/非法槽位不扣费。
     - 重铸池与掉落池统一受 `Synergy.eligible_synergies()` 约束：幽灵爆弹排除「背刺追伤」并实装「追魂余火」（带防无限连锁标记）；鬼火灯笼实装按真实飞行方向判定的「背刺追伤」；血梅引爆符排除「背刺追伤 / 血梅共振」并实装「追魂余火」；往生纸伞在近战招架与远程反射（保持 2.5 倍反伤）命中时均可触发状态词缀。
     - 拾取与已装备奇术同名但词缀不同的掉落时，界面允许在原槽替换并保留该槽冷却，另一槽禁止重复，完全相同的配置禁止重复购买。

---

## 三、操作矩阵（键鼠 / 手柄 / F9 触控）

| 场景 | 键鼠 | 手柄（模拟验证） | F9 触控（模拟验证） |
|---|---|---|---|
| 抓链上下爬 | `W / S` 或 `↑ / ↓` | 左摇杆 / 十字键上/下 | 虚拟摇杆上/下 |
| 单向木台下穿 | 按住 `S` + `Space` | 下 + `A` | 摇杆下拉 + 跳 |
| 空中下砸（全 5 主武器） | 空中 `S + Space` 或 `S + 对应主武器键` | 空中下 + `A` 或下 + 对应主武器键 | 空中摇杆下拉 + 跳或攻击 |
| 武器换手 | `X`（换手后仍按实际主武器槽下砸，纸伞槽招架） | 对应换手键 | 触控换手按钮 |
| 互动 / 研读 / 重铸 | `F` | `X / A` | 互动按钮 |
| 暂停 / 舆图 / 触控开关 | `Esc` / `Tab` 或 `M` / `F9` | `Start` / `Back` | 顶栏暂停 / 舆图按钮 |

> **设备覆盖边界**：键鼠输入、模拟手柄事件（`InputEventJoypadButton` / `InputEventJoypadMotion`）与 F9 模拟触控（`InputEventScreenTouch` / `InputEventScreenDrag`）均已通过自动化回归验证；Android / iOS 真机与实体蓝牙/USB 手柄仍待真机实测。

---

## 四、旧存档版本与保护说明

| 存档来源 | 版本标识 | M3.5.1 行为 |
|---|---|---|
| M2 历史样本（`tests/fixtures/m2_run.json`） | `expedition_version=1`（布局 1） | 保持原 10–12 房拓扑与在途折扇弹体续玩，二次存读一致 |
| M3A 历史样本（`tests/fixtures/m3a_run.json`，取自 `5e22c56`） | `expedition_version=2, layout_version=2`（无 `biome`） | 按纯 M3A 规则校验并保留原地图续玩，二次存读不改地图、不重发奖励 |
| M3.5 历史样本（`tests/fixtures/m35_run.json`） | `expedition_version=2, layout_version=2`（含 `biome` / `craft_v2`） | 按 M3.5 v2 规则校验并保留原地图；旧版非法奇术词缀（如爆弹 `vs_behind`）免费确定性归一为合法词缀且重复存读幂等 |
| M3.5.1 新局 | `expedition_version=2, layout_version=3` | 启用下沉暗窖、分段地面、实心石板与严格单品词缀校验 |
| 损坏主档 + 合法备份 | — | 自动从 `.bak` 恢复，保留原进度 |
| 双份损坏 / 仅存损坏 `.bak` | — | 标题页标示「存档损坏（已保护）」，点击新开弹出保护菜单（切换槽位 / 保留返回 / 明确确认后清除重开），绝不静默覆盖 |
| 未来版本（出现于 `meta` / `run` 任一主档或 `.bak`） | `schema > 1` 或 `expedition > 2` 或 `layout > 3` | 全槽只读锁定，标示「新版存档（只读）」，开局、写入、轮换、删除、清理与结算均拒绝越界，原始字节逐字节保留 |

---

## 五、可复跑验收与录制命令

所有命令运行前先隔离 `%APPDATA%` 以保护正式玩家存档：

```powershell
$godot = "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe"
$root = "D:\code\embersong"
$iso = Join-Path $env:TEMP "embersong-m351-verify-appdata"
New-Item -ItemType Directory -Force -Path $iso | Out-Null
$origAppData = $env:APPDATA
$env:APPDATA = $iso
try {
    & $godot --headless --path $root --script "res://tests/run_tests.gd"
    if ($LASTEXITCODE -ne 0) { throw "自动化测试失败" }

    & $godot --headless --path $root --quit-after 180
    if ($LASTEXITCODE -ne 0) { throw "主场景冒烟失败" }

    & $godot --headless --path $root --script "res://tests/m2_stress.gd"
    if ($LASTEXITCODE -ne 0) { throw "种子与挂点压测失败" }

    & $godot --path $root --resolution 1280x720 --script "res://tests/render_art.gd"
    if ($LASTEXITCODE -ne 0) { throw "完整图形验收失败" }

    # 连续实机输入回放（可加 --write-movie 输出 AVI）
    & $godot --headless --path $root --fixed-fps 60 "res://tests/record_m351.tscn" -- --movie-timing --from="$root\tests\fixtures\m351_r3_entry.json"
    if ($LASTEXITCODE -ne 0) { throw "暗窖连续输入回放失败" }

    & $godot --headless --path $root --fixed-fps 60 "res://tests/record_m351.tscn" -- --movie-timing --reforge-demo --from="$root\tests\fixtures\m351_shop_entry.json"
    if ($LASTEXITCODE -ne 0) { throw "重铸联动输入回放失败" }
} finally {
    $env:APPDATA = $origAppData
}
```

### 重新从零生成正常游玩起点断点

```powershell
& $godot --headless --path $root --fixed-fps 60 "res://tests/record_m351.tscn" -- --prep-r3="$root\tests\fixtures\m351_r3_entry.json"
& $godot --headless --path $root --fixed-fps 60 "res://tests/record_m351.tscn" -- --prep-shop="$root\tests\fixtures\m351_shop_entry.json"
```
