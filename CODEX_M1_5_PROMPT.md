你现在承接 **《烬火长歌》 (`Embersong` / `D:\code\embersong`)** 的 **M1.5 专项架构与打击视觉升级**（仅做以下 3 项高价值底座升级，**暂不开 M2 的新武器库与程序化地牢**，等胡桃官模 Blender 验证定好最终画布尺寸后再开 M2）。

请先完整阅读 `M1_PLAYTEST.md`、`src/art/procedural_pixel_factory.gd`、`src/art/combat_effect.gd`、`src/entities/player/player_controller.gd`、`tests/render_art.gd`。

---

### 核心纪律（先读再动）
1. **零回退红线**：不破坏 M1 全部 303 项测试、60Hz 手感、8 槽调色板换装、三槽双存档、`F9` 触控预览与 48×48 程序化兜底帧。
2. **禁止锁死外部精灵尺寸为 48×48 或 80×64**：必须改为**清单驱动（Manifest-Driven）**，未来 Blender 实测选定 `96×80`、`128×96` 或 `160×120` 任一尺寸，只需更新清单文件即可零改代码生效。
3. **绝对不要碰 `tools/blender_assets/hutao_mmd/`**（该目录为受 `.gitignore` 保护的官方模型原文件，只读不提交）。
4. **不要替我执行 `git commit` 或 `git push`**，改完跑通全量无头测试与图形验收并汇报。

---

### M1.5 必须交付的 3 项核心升级

#### 1. 清单驱动（Manifest-Driven）弹性角色精灵接口
- 在 `src/art/procedural_pixel_factory.gd` 与 `src/entities/player/player_controller.gd` 中引入可选清单文件：`res://assets/sprites/player_manifest.json`（清单不存在时无缝回退当前 48×48 程序化序列帧）。
- 清单 Schema 至少支持：
  ```json
  {
    "schema_version": 1,
    "frame_size": [128, 96],
    "foot_anchor": [64, 90],
    "world_scale": 0.5,
    "palette_encoded": true,
    "actions": {
      "idle": { "frames": 6, "fps": 8, "loop": true, "pattern": "player_idle_{i}.png" },
      "run": { "frames": 8, "fps": 12, "loop": true, "pattern": "player_run_{i}.png" }
    }
  }
  ```
- **关键能力**：
  - 按 `frame_size`、`foot_anchor` 与 `world_scale` 自动计算 `AnimatedSprite2D / Sprite2D` 偏移与缩放，保证不同画布尺寸（`48×48`、`96×80`、`128×96`、`160×120`）落地脚底精确贴合地面且不偏离碰撞箱；
  - 支持单动作级热替换（某动作有外部文件则用外部帧，未覆盖动作自动回退程序帧），支持法线图 `*_n.png` 自动加载或高度场自动补全；
  - 支持 `palette_encoded: false`（原色外部帧直接绕过 8 槽色码重映射，仅保留 `hit_flash` 受击闪白）与 `palette_encoded: true`（走现有 8 槽调色板换装）双模式无缝切换；
  - 开发期热重载监听 `player_manifest.json` 变更。

#### 2. 独立大跨度赤炎刀光弧影层（突破角色帧框）
- 改造 `src/art/combat_effect.gd` 与玩家攻击表现：彻底淘汰单薄细红杠，改为独立于角色画布之外的高质感像素刀光层：
  - `attack_1`（前冲平刺）：锐利赤金焰矛穿刺锥 + 枪尖火尾残粒；
  - `attack_2`（挑空回扫）：宽幅弯月赤炎上挑弧光 + 余烬飘散；
  - `attack_3`（赤炎贯刺）：长距离螺旋赤焰突刺冲击锥 + 红梅花瓣爆散（半血触发「血之灶火」叠加炽金高光边）；
  - `dive_slam`（赤炎落枪）：竖直流星火柱下坠尾迹 + 落地双侧炽焰地裂冲击波；
  - 开「彼岸蝶舞」期间，全部刀光宽度/长度、动态点光亮度与梅花残影数量明显增强，视觉上更具《重生细胞》级的凌厉张力。

#### 3. 重做 Q 大招「安神秘法」巨型炽焰幽灵（根治 Mixel 马赛克穿帮）
- 严禁把小幽灵像素图直接等比放大 4 倍！
- 在高精原生像素画布（例如 `96×72` 或 `112×84`，严格保持与场景/角色一致的 **1:1 像素颗粒密度**）重绘大招巨型炽焰小幽灵（顺滑圆润像素轮廓、俏皮月牙笑眼、醒目大红领结、周身流动的赤金与幽蓝鬼火尾焰 + 法线贴图），横扫时附带火焰拖尾、扭曲冲击波与动态强光。

#### 4. 测试与视觉验收
- 在 `tests/` 新增针对 **Manifest 驱动精灵加载器**的完整无头单元测试（覆盖：无 manifest 回退、自定义 `96×80` / `128×96` / `160×120` 脚底锚点与缩放换算、局部动作覆盖、非法 JSON 容错回退、`palette_encoded` 开关切换）。
- 跑通以下全部验收命令并重新输出实机预览图（重点展示**新版大弧度赤炎刀光**与**新版同密度高精安神秘法巨幽灵**）：
  ```powershell
  & "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --script "res://tests/run_tests.gd"
  & "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\code\embersong" --quit-after 180
  & "D:\code\tools\godot\Godot_v4.8-stable_win64_console.exe" --path "D:\code\embersong" --resolution 1280x720 --script "res://tests/render_art.gd"
  ```
