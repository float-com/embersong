# 《烬火长歌》M3.5.2 修复提示词

请在 `D:\code\embersong` 的当前工作区继续开发。以刚交付的 M3.5.1 和 Codex 独立复审结果为准，直接完成下列修复、回归测试、图形复验和交付说明。完成后保留工作区，交给用户试玩和 Codex 复审。暂不开 M3B，不扩充 Boss、据点、武器、皮肤或成就。

**优先保护玩家存档。** 先解决练功房和自动恢复绕过保护的问题，再修复缺字段回退、弹体快照、石魁掉落、地图验证、重铸界面和攀爬说明。已经通过的下沉暗窖、双输入下砸、铁链脱离、跨版本续玩和奇术联动都要保留。

## 0. 开工前核对材料和基线

- 先读根目录 `M3_5_1_PLAYTEST.md`、`CODEX_M3_5_1_FIX_PROMPT.md`，再读下方复审目录中的 `M351_CODEX_REVIEW.md`、`logs/edge_cases.log`、`logs/cold_variants.log`、`logs/cold_read.log` 和 `scripts/` 下对应驱动。查看 `reforge.png` 的弹窗两侧。本文行号取自交付快照，改动后按函数名定位。
- 本机复审目录已解压。若只能使用同名 ZIP，解压到另一个临时目录，使用含 `scripts` 和 `logs` 的那一层。材料不可访问时，先按本文复现并补齐项目测试，报告缺失的原始证据，不能宣称已跑过外部驱动。

~~~text
C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-351\M351-review
C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-351\M351-review.zip
~~~

- 工作区包含 M3.5 与 M3.5.1 未提交的代码、资源和样本。复审时 HEAD 为 `254b399`，仅检出该提交会丢失本轮实现。先记录现状，不执行 reset、clean、stash、checkout 覆盖、git add、commit 或 push。不要改写复审包、历史存档样本、旧录像或既有对照图。
- 保持 Godot 4.8 Standard、mobile 渲染器、60 Hz 物理、强类型 GDScript、既有帧表与键位。保留 128×96 分层角色、48×48 程序化兜底、八槽调色板、F9 触控与三槽双层存档。不修改 `assets/sprites/hutao/` 和 `assets/sprites/player_manifest.json`，严禁访问 `tools/blender_assets/hutao_mmd/` 或任何 `*.blend`。手写场景与资源使用 `res://` 路径，不编造 UID。
- **测试与录制只用隔离副本、独立用户目录及合成样本。** 禁止读写或复制玩家正式存档。标题第一次读档前就要完成隔离。第 6 节提供复跑命令。改代码前用新副本跑一次专项复现，改完重新从工作区复制最终版本再验收。
- M3.5.1 原套件已独立通过 **1,941 项**，包括 M1–M3A 的 1,550 项、M3.5 的 170 项和 M3.5.1 的 221 项。独立检查另外暴露 **12 + 3 条失败断言**，部分来自同一根因。不要把它们从 1,941 中扣除，也不要用历史全绿代替本轮验收。

| 外部检查 | M3.5.1 复现结果 | M3.5.2 目标 |
|---|---|---|
| `independent.gd` | 5 条保护检查、4 条缺字段检查、1 条封口检查、2 条精英掉落检查失败 | 退出 0，出现 `INDEPENDENT CHECKS DONE violations=0`，所有正反例都实际执行 |
| `cold_export.tscn` → 新进程 `cold_read.tscn` | 正常暗窖断点能跨进程恢复，单按上方向会落回原处 | 两个进程退出 0，保持位置、破板、奖励与正确回程 |
| `followup_entry.gd` | 缺失卷轴字段未回退、重复和未知反弹词缀均被接受 | 退出 0，出现 `SECOND CHECKS DONE violations=0`，原始断点与合法反弹箭仍通过 |

## 1. P0 · 让所有存档入口遵守同一套保护规则

**定位。** `src/autoload/save_manager.gd` 的 `_load()` 约第 225 行只检查本层是否有未来版本，`_save()` 约第 234 行只在写 RUN 时额外检查整槽。`src/ui/title_screen.gd` 的 `reload_slot()` 会读永久档。`src/world/training_courtyard.gd` 的 `cycle_outfit()`、`_record_parry()`、`_record_kill()` 直接写永久档，练功断点的 F 键保护覆盖不到这些路径。

### 1.1 复现并明确允许的行为

下表用 `meta` 指永久档，`run` 指局内断点。每层都有主文件和 `.bak`。每个测试从独立目录开始，记录四个文件操作前后的存在性和原始字节。不存在的文件也要验证没有被新建。

| 隔离样本和操作 | 当前观察或风险 | 修复后必须满足 |
|---|---|---|
| 仅有损坏的 `slot_1_meta.json`，无有效备份，标题进入练功房按 C | 实测 8 字节原始文件被 536 字节默认数据覆盖 | 允许本次练功试穿，损坏文件原样保留，不创建备份，不显示保存成功 |
| 正常 meta，未来版 run 分别放主档和备份，练功换装 | 两种情况下均写回了 meta | 整槽只读，四文件存在性和字节均不变 |
| 未来版 run，损坏 meta 主档，合法 meta.bak | 仅打开标题就回写了 meta | 可从合法备份读取供展示，不修复、不轮换、不删除，不发出已落盘恢复的误导提示 |
| 将未来版本依次放在 meta、meta.bak、run、run.bak，另一层分别正常或可恢复 | 原用例只对部分组合校验 | 标题、切槽、继续、新开、练功、保存、清除、结算及重启都不能改写任何一层 |
| 某层双损、仅损坏主档、仅损坏备份 | 存在但不可读可能被默认值覆盖 | 不当空槽，保留明确提示、换槽和取消。仅玩家明确确认后才允许清除授权的损坏层 |
| 无未来版本，主损备好，或完全正常的槽 | 正常写入与备份恢复必须可用 | 保留合法恢复、原子写入、备份轮换、换装持久化、击杀与弹反统计、正常结算且不重复发奖 |

### 1.2 实现与回归

1. 在 SaveManager 公共读写路径统一判定保护状态，判定本身只读，避免通过 `slot_state() → playable_run() → _load()` 循环或提前产生副作用。未来版本保护优先于恢复和清除。检查 `schema_version`、`expedition_version`、`layout_version` 各自的未来值。对合法参数的受保护写入、清除和结算返回 `ERR_FILE_UNRECOGNIZED`，保留非法参数校验。读取函数按原类型返回可读数据或安全结果。
2. 无未来版本但损坏层无可用备份时，不能将内存默认值当成写回许可。检查 `save_meta`、`save_run`、`settle`、`clear_run`、`playable_run` 中的自动清除、`clear_unreadable_slot` 以及练功死亡清理。`src/world/embersong.gd` 的 `_respond()` 清除损坏 meta 后若仍有有效 run，须保留断点或在替换前明确告知并确认，不能把同意清除损坏文件默认为放弃有效进度。
3. 从真实标题选择练功房，模拟 C、F，触发击杀、完美弹反和死亡，再切槽、返回标题、重启。C 覆盖已复现，击杀、弹反与死亡属于需补测的同类路径。健康槽做对照，受保护槽允许临时游玩。不要禁用整个练功房、所有换装或所有备份恢复来过测试。
4. **拆开冲突的旧断言。** `tests/core_checks.gd:186–201` 在 run 仍为 `schema_version=999` 时要求 `save_meta() == OK`。把“主档损坏但备份有效时仍可正常写入”的正例移到无未来版本的独立样本，保留其原有备份与参数校验。原未来版场景改验跨层拒写和四文件不变。扩展 `tests/m351_save_checks.gd:249–290`，覆盖未来 run 时写 meta、未来 meta 时读写 run、无备份损坏、有效断点与损坏永久档并存、三槽隔离。列出拆分前后的测试映射。

## 2. P1 · 缺字段回退和战斗快照校验

### 2.1 布局 v3 不可静默丢失成长

在 `src/core/dungeon_run.gd` 检查 `valid_data()`、`_valid_extras()` 约第 447–469 行、`_restore_extras()`。当前只在字段存在时校验，缺失后会回落到默认值。

- 从种子 `7726` 的 r3 真实游玩断点复制一份合法备份。仅从主档删除 `extras.scrolls` 后经标题继续。此前赤炎从 2 降回 1，`site_1` 仍显示已领。修复后主档必须被判无效，自动采用完好的备份，恢复 `[2,1,1]`、`broken_slabs=[0]`、已领取卷轴与暗窖位置。不能重复领奖，连续两次存读结果保持一致。
- 分别删除 `scrolls`、`reforge_count`、`weapon_synergies`、`gadget_synergies`，以及测试 null、错误类型、错误长度和非法值。每次只改变一个条件。v3 必填字段缺失时 `Run.valid_data()` 和 `restore()` 均应拒绝，失败不能污染现有局。再走磁盘与标题路径，验证有备份时回退，无可用备份时进入受保护状态。用非零重铸次数和非空词缀确认没有静默归零。合法初始值、空词缀槽仍可正常读取。
- 按已知历史格式处理缺省值。保留 M2 布局 1、M3A 纯 v2、M3.5 的 `craft_v2` 与 M3.5.1 v3，继续验证历史地图、站点顺序、随机序列、飞行弹体和旧奇术词缀的确定性兼容。不能把 v3 的损坏档当作旧格式，也不能任意放宽 `_same_layout()`。本轮无需为修复校验重排地图或重置旧局。

### 2.2 反弹箭和鬼火的异常词缀

- 查 `src/core/combat_snapshot.gd` 的 `_valid_shot()`、`src/entities/projectiles/wisp_projectile.gd` 的 `snapshot()/resume()` 和 `src/core/synergy_catalog.gd` 的物品适用规则。对存档中的 `syns` 在恢复前校验数组类型、元素类型、允许数量、重复、纸伞适用范围、弹体种类和反弹状态。避免先转换非法值再尝试处理。
- 合法反弹箭带 `["inflict_frost"]` 必须可恢复。`["spread_wisp","spread_wisp"]`、`["unknown"]` 两个已复现的人工反例必须被拒绝。补测非反弹弹体夹带词缀、错误类型和不适用词缀。旧版合法无词缀弹体保持兼容。以发射时的有效快照为准，避免后续换手误伤在途弹体。
- 顺带检查 `src/entities/projectiles/gadget_projectile.gd` 的 `syn_wisp` 类型和允许的弹体，保留防递归行为。实际读档后验证纸伞反弹仍为 `18 → 45`，合法附加效果只触发一次。区分人工构造的损坏输入与正常游玩故障。

## 3. P1 · 石魁宝匣保留实际生成的两条联动词缀

**复现。** 种子 `7726`，r14 击败石魁。生成器的 `spoils` 站点已经给 +2 往生镇魂镰 `soul_scythe` 生成了基础属性 `cruel` 和联动词缀 `[inflict_frost, vs_blossom]`。进入场景后宝匣的 `Point.synergies` 为 `[]`，玩家选中装备后仍为 `[]`。这是正常掉落流程中的问题。

- 对照 `src/world/dungeon_room.gd:624–668`。普通站点跳过 `spoils`，专用 `_elite_chest()` 只复制物品、等级和基础属性。让击杀时创建与读档重建的宝匣都从同一个站点完整复制数据，数组独立，禁止重投词缀或额外消耗随机序列。旧档或旧布局本来没有联动词缀时保持原样。
- 检查 `src/world/dungeon_builder.gd` 的 `interact()`、`_offer_item()`、`_choice()`，让对比卡、确认装备、换手和再读档的结果与源站点一致。不要给全部 +2 物品强行补随机属性，也不要硬编码上述种子或镰刀。
- 扩展 `tests/m3a_field_checks.gd:269` 或增加专项套件。先确认源站点确有两个有效词缀，再比较 **生成结果 → 击杀掉落 → 未开箱存读 → 菜单预览 → 取消重开 → 实际装备 → 装备后存读**。核对等级、旧属性与两条联动内容，抽查命中附霜和血梅增伤。宝匣只能领取一次，重铸已装备武器不应反向修改地图数据。

## 4. P1 · 破板后的路线验证必须考虑实体阻挡

这是人工构造的验证器反例。正常种子 `7726` 的暗窖已实测可进可出，请保留原有地形。

1. 生成新布局 `7726 / r3`，确认裂口在 `x=[400,464)`、`Y=240`。正常 `floor_segments[0]` 为 `Rect2i(16,240,384,16)`。在测试实例中将其改成 `Rect2i(16,240,448,16)`，左侧实体延伸到 x=464，彻底封死裂口。原 `Gen.valid_room_states(room)` 错误地返回 true。
2. 对照 `src/world/dungeon_room.gd` 的 `_build_sunken_floor()`、`src/core/dungeon_generator.gd` 的 `safe_surfaces()`、`_surface_has_open_slab()`、`_edge_valid()`、`_room_state_key()` 和 `valid_room_states_diag()`。根据当前破板状态和真实实体占用，计算剩余连续净宽、头部净空和可用通路。角色当前碰撞体为 14×28，核对 `src/entities/player/player_controller.gd` 的脚底原点和实际裕量。铁链、落点与跳出路线均不能穿越实墙。不要把分开的窄缝宽度简单相加。
3. 自动化至少覆盖正常开口、全封口、过窄残缝、留有合法宽度的部分遮挡、入口可进但回程被切断。未破时主路应可走，暗窖应封闭。破板后应能从真实落点到奖励再返回主路。把正常、异常、恢复正常三种几何在同一进程按顺序验证，确保缓存不会跨地形或破板状态误命中。失败诊断应含种子、房间、石板状态和阻塞原因。
4. 保留原有拓扑、危险区、跳跃和挂点检查。将新判定接入 `generator.valid()` 与 `tests/m2_stress.gd` 的实际执行路径，复跑 100 个常规种子和 `-50000…49999` 全量压测。上轮 2,180,947 是包含未破状态的房间与石板组合数量，1,408 是挂点核验数量。报告实测值，说明差异。用代表性物理回放交叉核对，禁止为通过压测绕开异常地图或删除负例。

## 5. P2 · 修复重铸说明溢出和暗窖回程引导

### 重铸炉

- 在 `7726 / r10` 打开夜行市重铸炉，对比复审包 `reforge.png`。1280×720 下标题下方的整句说明越过左右边框。`src/world/dungeon_builder.gd:366–368` 拼接长句，`src/ui/field_menu.gd` 的 `_panel()` 和 `_draw()` 按固定面板和手工换行排版。
- 可优先改为两条短句，例如“重铸会替换所选装备的联动词缀。”和“纸伞在近战招架或反弹命中时触发。”按实际字体宽度与可用内边距布局，必要时换行并留出选项空间。不能靠截断规则、极小字号或隐藏纸伞说明处理。
- 在 1280×720 和项目支持的窄安全区或 F9 触控布局检查说明、四个选项、最长词缀组合、价格、返回键和点击区域。若改通用菜单，同时回归卷轴、商店、换装比较和暂停界面。给出修前修后同条件截图，逐张查看。可将新增图放在 `docs/showcase/m352/`，保留旧对照。

### 暗窖回程

- 修正 `M3_5_1_PLAYTEST.md` 第 40 行或在原位置明确指向勘误，更新本轮试玩说明。种子 `7726 / r3` 在 x≈432 处按住 W 上爬，接近洞口时加按 D，保持 W+D 向右落到主路。方向键为 ↑ 再加 →，手柄和触控对应向上再向右上。参照 `tests/record_m351.gd:418–427`，脚底 Y≤228 是该回放的转向参考。
- 实测只按 W 150 个物理帧会回落至暗窖，W+D 能站到约 (495,240)。保留方向控制，勿为迎合旧文案添加强制传送或改跳跃参数。如果游戏内已有同类提示一并校正。验证松开后可以重新抓链，原石阶跳台路线仍可用。

## 6. 隔离复现与最终验收

在独立 PowerShell 进程中执行下方命令。每次都新建副本。首次复现令 `$finalPass = $false`，记录修前结果。修复完成后换新进程改为 `$true`，从最终工作区重新复制，按顺序跑完。复审包路径可按实际解压目录更换。副本中生成的图和日志保存在本次 `$base` 下，提交给用户时给出绝对路径。原始外部驱动保持不变，项目内另加正式测试。

~~~powershell
$ErrorActionPreference = 'Stop'
$finalPass = $false
$source = 'D:\code\embersong'
$godot = 'D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe'
$review = 'C:\Users\24042\.codex\visualizations\2026\12\29\01a2c02a-e79f-7b20-b9ec-30f9320400d3\review-351\M351-review'
$base = Join-Path ([System.IO.Path]::GetTempPath()) ('embersong-m352-' + [guid]::NewGuid().ToString('N'))
$copy = Join-Path $base 'project'
$logs = Join-Path $base 'logs'
$env:APPDATA = Join-Path $base 'appdata'
$env:TEMP = Join-Path $base 'temp'
$env:TMP = $env:TEMP
$env:EMBERSONG_PREVIEW_OUT = Join-Path $base 'preview'
New-Item -ItemType Directory -Path $base,$copy,$logs,$env:APPDATA,$env:TEMP,$env:EMBERSONG_PREVIEW_OUT | Out-Null
Write-Output "本次验收目录 $base"
foreach ($name in 'project.godot','src','tests','assets') {
    Copy-Item -LiteralPath (Join-Path $source $name) -Destination $copy -Recurse
}
Get-ChildItem -LiteralPath (Join-Path $review 'scripts') -File | Copy-Item -Destination $copy
Set-Content -LiteralPath "$copy\override.cfg" -Encoding Ascii -Value @('[application]','config/use_custom_user_dir=true','config/custom_user_dir_name="EmbersongCodex351Review-01a2c02a"')

function Invoke-Embersong352Check {
    param([string]$Label, [string[]]$GodotArgs, [switch]$Reproduction)
    $logPath = Join-Path $logs "$Label.log"
    & $godot --path $copy --log-file $logPath @GodotArgs
    $code = $LASTEXITCODE
    Add-Content -LiteralPath "$logs\exit-codes.txt" -Value "$Label $code"
    if ($code -ne 0 -and -not ($Reproduction -and -not $finalPass -and $code -eq 1)) {
        throw "$Label 退出码 $code，请检查 $logPath"
    }
}

Invoke-Embersong352Check 'verify_dir' @('--headless','--script','res://check_dir.gd')
$paths = (Get-Content -LiteralPath "$logs\verify_dir.log" -Raw).Replace('\','/')
if (-not $paths.Contains($env:APPDATA.Replace('\','/')) -or -not $paths.Contains($env:TEMP.Replace('\','/'))) {
    throw '用户数据或临时路径未隔离，请先排查'
}
Invoke-Embersong352Check 'edge_cases' @('--headless','--script','res://independent.gd') -Reproduction
$replay = @('--headless','--fixed-fps','60')
$r3 = "--from=$copy\tests\fixtures\m351_r3_entry.json"
$shop = "--from=$copy\tests\fixtures\m351_shop_entry.json"
Invoke-Embersong352Check 'cold_export' ($replay + @('res://cold_export.tscn','--','--movie-timing',$r3))
$cold = Join-Path $env:TEMP 'review-cold-crypt.json'
if (-not (Test-Path -LiteralPath $cold -PathType Leaf)) { throw '跨进程断点不存在' }
Invoke-Embersong352Check 'cold_read' ($replay + @('res://cold_read.tscn','--','--movie-timing',"--from=$cold"))
Invoke-Embersong352Check 'cold_variants' @('--headless','--script','res://followup_entry.gd') -Reproduction

if ($finalPass) {
    if (-not (Select-String -LiteralPath "$logs\edge_cases.log" -SimpleMatch 'INDEPENDENT CHECKS DONE violations=0' -Quiet)) { throw '第一组反例未完整通过' }
    if (-not (Select-String -LiteralPath "$logs\cold_variants.log" -SimpleMatch 'SECOND CHECKS DONE violations=0' -Quiet)) { throw '第二组反例未完整通过' }
    Invoke-Embersong352Check 'run_tests' @('--headless','--script','res://tests/run_tests.gd')
    Invoke-Embersong352Check 'smoke' @('--headless','--quit-after','180')
    Invoke-Embersong352Check 'stress' @('--headless','--script','res://tests/m2_stress.gd')
    Invoke-Embersong352Check 'vulkan' @('--resolution','1280x720','--script','res://tests/render_art.gd')
    Invoke-Embersong352Check 'route' ($replay + @('res://tests/record_m351.tscn','--','--movie-timing',$r3))
    Invoke-Embersong352Check 'reforge' ($replay + @('res://tests/record_m351.tscn','--','--movie-timing','--reforge-demo',$shop))
}
Get-Content -LiteralPath "$logs\exit-codes.txt"
Get-ChildItem -LiteralPath $logs -Filter '*.log' | Select-String -Pattern 'SCRIPT ERROR|ERROR:|WARNING:|leaked|leaks|^FAIL '
~~~

修前只有两组反例允许出现预期的失败退出码 1，需核对具体失败行与完成标志，不能把编译异常当成成功复现。修后全部要求退出 0。请检查每个日志，确认没有脚本错误、警告、泄漏、提前退出和遗漏的用例。失败时查明原因、修复，再用新的最终副本重跑。若某项因环境受阻，明确实际完成范围和剩余项。不要改外部测试、固定返回成功、跳过场景、删除断言或修改旧样本来消除失败。

## 7. 交付给用户与 Codex 复审

1. 将关键检查接入 `tests/run_tests.gd`，保留历史断言语义与 1,941 项基线覆盖，分开统计新增用例。历史冲突按第 1 节拆分说明，不得放低门槛。独立包的检查与项目断言分开报告。
2. 提交本次工作说明和 `M3_5_2_PLAYTEST.md`。列出每个问题的复现条件、根因、改动文件与函数、修前修后结果和测试名。附四文件字节对照、旧档与 v3 回退结果、宝匣三阶段词缀、封口负例诊断及正常回程证据。
3. 给出隔离方式、实际命令、退出码、日志目录、完整 Vulkan 截图、两条真实输入回放结果和跨进程断点结果。提供重铸弹窗对比图及修正后的攀爬操作。区分桌面模拟、真机实测、人工构造反例与正常游玩。不要求为本次修复重录无关长视频。
4. 核对本轮文件差异和保护范围，说明未验证项及已知风险。**不提交、不推送、不开始 M3B。** 保留现场，等待用户试玩与 Codex 独立复审。
