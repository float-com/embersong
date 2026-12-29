"""
《烬火长歌》胡桃官模 Blender 4.2 LTS 验证脚本（Spike）
只做导入验证、模型/材质/贴图盘点、.blend 保存，以及正/侧预览与三尺寸双方法像素渲染。
用法：
  blender.exe --background --python D:\code\embersong\tools\blender_assets\spike_import_and_render.py
"""

from __future__ import annotations

import json
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Vector

REPO_ROOT = Path(r"D:\code\embersong")
ASSETS_DIR = REPO_ROOT / "tools" / "blender_assets"
MMD_DIR = ASSETS_DIR / "hutao_mmd"
PMX_PATH = MMD_DIR / "胡桃.pmx"
BLEND_OUT = ASSETS_DIR / "hutao_spike.blend"
OUT_DIR = ASSETS_DIR / "spike_out"
REPORT_JSON = OUT_DIR / "spike_report.json"

CANVAS_SIZES: list[tuple[int, int]] = [
    (96, 80),
    (128, 96),
    (160, 120),
]

FOOT_MARGIN_RATIO = 0.08
CHAR_HEIGHT_RATIO = 0.78


def enable_mmd_tools() -> str:
    """Try enabling mmd_tools whether installed as a Blender 4.2 extension or legacy add-on."""
    import addon_utils

    candidates: list[str] = []
    for mod in addon_utils.modules():
        name = mod.__name__
        if "mmd_tools" in name.lower():
            candidates.append(name)

    for mod_name in candidates:
        try:
            addon_utils.enable(mod_name, default_set=True, persistent=True)
            if hasattr(bpy.ops, "mmd_tools") and hasattr(bpy.ops.mmd_tools, "import_model"):
                return mod_name
        except Exception as exc:
            print(f"[WARN] Failed enabling {mod_name}: {exc}")

    # Direct fallback names
    for fallback in ("bl_ext.user_default.mmd_tools", "mmd_tools"):
        try:
            bpy.ops.preferences.addon_enable(module=fallback)
            if hasattr(bpy.ops, "mmd_tools") and hasattr(bpy.ops.mmd_tools, "import_model"):
                return fallback
        except Exception:
            pass

    raise RuntimeError(
        f"mmd_tools add-on not available or failed to enable. Discovered candidates: {candidates}"
    )


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_world_and_lighting(center: Vector, height: float) -> None:
    scene = bpy.context.scene
    world = bpy.data.worlds.new("SpikeWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs[0].default_value = (0.095, 0.102, 0.168, 1.0)  # 无妄坡深夜背景色
        bg.inputs[1].default_value = 0.75

    # Clean, vibrant colors for pixel art (avoid Filmic/AgX desaturation)
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0

    def add_sun(name: str, energy: float, color: tuple[float, float, float], rot_deg: tuple[float, float, float]) -> None:
        ld = bpy.data.lights.new(name=name, type="SUN")
        ld.energy = energy
        ld.color = color
        ld.angle = math.radians(15.0)
        lo = bpy.data.objects.new(name=name, object_data=ld)
        scene.collection.objects.link(lo)
        lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)

    # Key light from front-left-top (lights character facing -Y cleanly in both front and side views)
    add_sun("KeySun", 2.6, (1.0, 0.96, 0.92), (52.0, 12.0, -35.0))
    # Soft cool moonlight fill from back-right so dark coat & twin-tails stay readable
    add_sun("FillSun", 1.15, (0.78, 0.88, 1.0), (65.0, -10.0, 140.0))
    # Subtle warm crimson rim light from below-front (echoes Hu Tao's lantern/Pyro motif)
    add_sun("RimSun", 0.65, (1.0, 0.72, 0.62), (105.0, 0.0, -75.0))


def configure_render_engine() -> str:
    scene = bpy.context.scene
    # Prefer EEVEE Next in Blender 4.2 for crisp MMD shader compatibility & speed
    for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = engine
            break
        except Exception:
            continue

    if scene.render.engine == "BLENDER_EEVEE_NEXT":
        scene.eevee.taa_render_samples = 16
        if hasattr(scene.eevee, "use_shadows"):
            scene.eevee.use_shadows = False  # Clean cel/pixel readability without harsh self-shadow blobs
    elif scene.render.engine == "CYCLES":
        scene.cycles.device = "CPU"
        scene.cycles.samples = 16
        scene.cycles.use_denoising = False

    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.compression = 15
    return scene.render.engine


def compute_mesh_bounds() -> tuple[Vector, Vector, int, int]:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    mesh_count = 0
    vert_count = 0

    for obj in bpy.data.objects:
        if obj.type != "MESH" or obj.hide_render:
            continue
        mesh_count += 1
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        vert_count += len(mesh.vertices)
        mat_world = eval_obj.matrix_world
        for v in mesh.vertices:
            w = mat_world @ v.co
            min_v.x = min(min_v.x, w.x)
            min_v.y = min(min_v.y, w.y)
            min_v.z = min(min_v.z, w.z)
            max_v.x = max(max_v.x, w.x)
            max_v.y = max(max_v.y, w.y)
            max_v.z = max(max_v.z, w.z)
        eval_obj.to_mesh_clear()

    return min_v, max_v, mesh_count, vert_count


def audit_model() -> dict:
    armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    bone_count = sum(len(a.data.bones) for a in armatures)
    sample_bones = [b.name for b in armatures[0].data.bones[:25]] if armatures else []

    materials = [m.name for m in bpy.data.materials]
    images_info = []
    missing_textures = []
    for img in bpy.data.images:
        if img.name in ("Render Result", "Viewer Node"):
            continue
        abs_path = bpy.path.abspath(img.filepath) if img.filepath else ""
        exists = bool(abs_path and os.path.exists(abs_path)) or (img.packed_file is not None)
        entry = {
            "name": img.name,
            "filepath": img.filepath,
            "abs_path": abs_path,
            "exists": exists,
            "size": [int(img.size[0]), int(img.size[1])],
        }
        images_info.append(entry)
        if not exists:
            missing_textures.append(entry)

    # Check if any material/object hints at weapon (Homa)
    weapon_hits = [
        name
        for name in (materials + [o.name for o in bpy.data.objects])
        if any(k in name.lower() for k in ("homa", "护摩", "spear", "weapon", "枪", "杖"))
    ]

    return {
        "armature_count": len(armatures),
        "bone_count": bone_count,
        "sample_bones": sample_bones,
        "material_count": len(materials),
        "materials": materials,
        "texture_count": len(images_info),
        "textures": images_info,
        "missing_textures": missing_textures,
        "weapon_hits": weapon_hits,
    }


def make_ortho_camera(name: str, location: Vector, rotation_deg: tuple[float, float, float], ortho_scale: float) -> bpy.types.Object:
    cam_data = bpy.data.cameras.new(name=name)
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "VERTICAL"
    cam_data.ortho_scale = ortho_scale
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new(name=name, object_data=cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = location
    cam_obj.rotation_euler = tuple(math.radians(a) for a in rotation_deg)
    return cam_obj


def render_image(cam_obj: bpy.types.Object, width: int, height: int, out_path: Path, transparent: bool, filter_size: float, samples: int) -> None:
    scene = bpy.context.scene
    scene.camera = cam_obj
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = transparent
    scene.render.filter_size = filter_size
    if scene.render.engine == "BLENDER_EEVEE_NEXT":
        scene.eevee.taa_render_samples = samples
    elif scene.render.engine == "CYCLES":
        scene.cycles.samples = samples
    scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if not PMX_PATH.exists():
        raise FileNotFoundError(f"PMX model not found: {PMX_PATH}")

    clear_scene()
    mmd_mod = enable_mmd_tools()
    print(f"[INFO] Enabled mmd_tools module: {mmd_mod}")

    bpy.ops.mmd_tools.import_model(
        filepath=str(PMX_PATH),
        files=[{"name": PMX_PATH.name}],
        directory=str(PMX_PATH.parent),
        scale=0.08,
        clean_model=False,
        remove_doubles=False,
        types={"MESH", "ARMATURE", "PHYSICS", "DISPLAY", "MORPHS"},
    )

    # Fix any transparent blend modes or alpha settings cleanly if needed
    min_v, max_v, mesh_count, vert_count = compute_mesh_bounds()
    center = (min_v + max_v) * 0.5
    height = max_v.z - min_v.z
    print(f"[INFO] Bounds min={min_v}, max={max_v}, height={height:.4f}m, meshes={mesh_count}, verts={vert_count}")

    setup_world_and_lighting(center, height)
    engine = configure_render_engine()

    # Framing math: character stands upright along +Z, faces -Y.
    # World height of ortho frame so character fills 78% height with 8% bottom foot margin.
    world_h = height / CHAR_HEIGHT_RATIO
    cam_z = min_v.z + (0.5 - FOOT_MARGIN_RATIO) * world_h
    dist = max(4.0, height * 3.0)

    # Front camera at -Y looking +Y (character faces camera directly)
    front_cam = make_ortho_camera(
        "CamFront",
        Vector((center.x, center.y - dist, cam_z)),
        (90.0, 0.0, 0.0),
        world_h,
    )
    # Pure side-profile camera at -X looking +X (since character faces -Y, camera right = -Y => character faces RIGHT!)
    side_cam = make_ortho_camera(
        "CamSide",
        Vector((center.x - dist, center.y, cam_z)),
        (90.0, 0.0, -90.0),
        world_h,
    )

    # Save .blend in hutao_mmd sibling directory (D:\code\embersong\tools\blender_assets\hutao_spike.blend)
    bpy.context.scene.camera = side_cam
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"[INFO] Saved .blend to: {BLEND_OUT}")

    # Step 5: Front and Side high-res preview images
    preview_front = OUT_DIR / "preview_front.png"
    preview_side = OUT_DIR / "preview_side.png"
    render_image(front_cam, 640, 640, preview_front, transparent=False, filter_size=1.5, samples=32)
    render_image(side_cam, 640, 640, preview_side, transparent=False, filter_size=1.5, samples=32)

    # Step 6: Side-profile orthographic transparent renders at 96x80, 128x96, 160x120
    # Method A: direct low-res with anti-aliasing disabled (filter_size=0.01, samples=1)
    # Method B: 4x high-res render (to be nearest-neighbor downsampled in Python/Pillow)
    render_manifest = []
    for w, h in CANVAS_SIZES:
        foot_x = w // 2
        foot_y = int(round(h * (1.0 - FOOT_MARGIN_RATIO)))

        direct_path = OUT_DIR / f"side_{w}x{h}_direct_noaa.png"
        hi4x_path = OUT_DIR / f"side_{w}x{h}_4x_src.png"

        render_image(side_cam, w, h, direct_path, transparent=True, filter_size=0.01, samples=1)
        render_image(side_cam, w * 4, h * 4, hi4x_path, transparent=True, filter_size=1.0, samples=16)

        render_manifest.append(
            {
                "size": [w, h],
                "foot_anchor": [foot_x, foot_y],
                "direct_noaa": str(direct_path),
                "hi4x_src": str(hi4x_path),
                "downsampled_nearest": str(OUT_DIR / f"side_{w}x{h}_4x_nearest.png"),
            }
        )

    audit = audit_model()
    report = {
        "blender_version": bpy.app.version_string,
        "mmd_tools_module": mmd_mod,
        "render_engine": engine,
        "pmx_path": str(PMX_PATH),
        "blend_path": str(BLEND_OUT),
        "mesh_count": mesh_count,
        "vertex_count": vert_count,
        "bounds_min": [round(min_v.x, 4), round(min_v.y, 4), round(min_v.z, 4)],
        "bounds_max": [round(max_v.x, 4), round(max_v.y, 4), round(max_v.z, 4)],
        "character_height_m": round(height, 4),
        "preview_front": str(preview_front),
        "preview_side": str(preview_side),
        "renders": render_manifest,
        "audit": audit,
    }
    REPORT_JSON.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[INFO] Wrote spike report to: {REPORT_JSON}")


if __name__ == "__main__":
    main()
