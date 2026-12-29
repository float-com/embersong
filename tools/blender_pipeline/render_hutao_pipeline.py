"""Run in Blender 4.2 background mode. See README.md for full and partial builds."""
import argparse
import json
import sys
from math import cos, sin, radians, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BASE = ROOT / 'tools/blender_assets/hutao_spike.blend'
DEST = ROOT / 'assets/sprites'
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent))  # Blender ships an add-on named pose_library
from blender_pipeline.pose_library import ACTIONS, Rig
from blender_pipeline.weapon_meshes import Equipment, MATERIALS
from blender_pipeline import compositor, costume_details

WIDTH, HEIGHT = 128, 96
FOOT = (64, 88)
PPM = 48.0
ANGLE = radians(17)
# Camera on the plum-blossom side. Reflect its raster once into the game's
# right-facing convention. Apply the same reflection to points AND normals.
RIGHT = Vector((-sin(ANGLE), -cos(ANGLE), 0))
TOWARD = Vector((cos(ANGLE), -sin(ANGLE), 0))
UP = Vector((0, 0, 1))
VIEW = np.array([RIGHT[:], UP[:], TOWARD[:]], dtype=np.float32)


def material(mat, code):
    """Unlit PMX albedo, hard texture cutout. Toon lighting uses the Normal pass."""
    mat.pass_index = code
    mat.use_nodes = True
    tree = mat.node_tree
    source = tree.nodes.get('mmd_base_tex')
    tex = source.image if source else None
    tree.nodes.clear()
    emit = tree.nodes.new('ShaderNodeEmission')
    out = tree.nodes.new('ShaderNodeOutputMaterial')
    if tex:
        if not tex.has_data:
            tex.pixels[0]  # Force Blender's lazy image read before validation.
        if not tex.has_data:
            raise RuntimeError('Missing PMX texture '+tex.name)
        base = tree.nodes.new('ShaderNodeTexImage')
        base.image = tex
        base.interpolation = 'Closest'
        tree.links.new(base.outputs['Color'], emit.inputs['Color'])
        alpha = tree.nodes.new('ShaderNodeMath')
        alpha.operation = 'GREATER_THAN'
        alpha.inputs[1].default_value = .45
        tree.links.new(base.outputs['Alpha'], alpha.inputs[0])
        mix = tree.nodes.new('ShaderNodeMixShader')
        tree.links.new(alpha.outputs[0],mix.inputs[0])
        tree.links.new(tree.nodes.new('ShaderNodeBsdfTransparent').outputs[0],mix.inputs[1])
        tree.links.new(emit.outputs[0],mix.inputs[2])
        tree.links.new(mix.outputs[0],out.inputs[0])
    else:
        if code not in MATERIALS:
            raise RuntimeError('Unknown PMX material '+mat.name)
        tree.links.new(emit.outputs[0],out.inputs[0])
    return mat


def collection(scene, name):
    group = bpy.data.collections.new(name)
    scene.collection.children.link(group)
    return group


def setup(scene, body, rig, scratch, gear_only):
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.max_bounces = 0
    scene.cycles.transparent_max_bounces = 16
    scene.cycles.seed = 0
    scene.cycles.use_animated_seed = False
    scene.cycles.filter_width = .01
    scene.render.use_persistent_data = True
    scene.render.resolution_x = WIDTH
    scene.render.resolution_y = HEIGHT
    scene.render.resolution_percentage = 100
    scene.render.filter_size = .01
    scene.render.film_transparent = True
    scene.render.use_motion_blur = False
    scene.render.dither_intensity = 0
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    scene.camera.data.sensor_fit = 'VERTICAL'
    scene.camera.data.type = 'ORTHO'
    scene.camera.data.ortho_scale = HEIGHT / PPM
    scene.camera.rotation_euler = (-TOWARD).to_track_quat('-Z','Y').to_euler()
    for obj in scene.objects:
        if obj.type == 'LIGHT':
            obj.hide_render = True
    names = {i: mat.name for i, mat in enumerate(body.data.materials, 1)}
    if set(names.values()) != set(compositor.BODY) or len(names) != 21:
        raise RuntimeError(f'Unexpected PMX material list: {names}')
    for i, mat in enumerate(body.data.materials, 1):
        material(mat,i)
    mats = {code:material(bpy.data.materials.new(data[0]),code) for code,data in MATERIALS.items()}
    actor = collection(scene,'Body')
    items = collection(scene,'Items')
    for group in list(body.users_collection):
        group.objects.unlink(body)
    actor.objects.link(body)
    costume_details.dress(actor, rig, mats)
    gear = Equipment(items, rig, mats, RIGHT, TOWARD)
    main = scene.view_layers[0]
    main.name = 'Arms'
    main.layer_collection.children['Body'].holdout = True
    if not gear_only:
        figure = scene.view_layers.new('Hero')
        figure.layer_collection.children['Items'].exclude = True

    # Float EXRs avoid clipping signed normals and material indices to [0,1].
    scene.use_nodes = True
    tree = scene.node_tree
    tree.nodes.clear()
    for layer in scene.view_layers:
        layer.use_pass_normal = True
        layer.use_pass_material_index = True
        layer.pass_alpha_threshold = .5
        render = tree.nodes.new('CompositorNodeRLayers')
        render.layer = layer.name
        file = tree.nodes.new('CompositorNodeOutputFile')
        file.base_path = str(scratch)
        file.format.file_format = 'OPEN_EXR'
        file.format.color_depth = '32'
        file.format.color_mode = 'RGBA'
        file.format.exr_codec = 'NONE'
        # Reuse the default socket. Clearing it leaks its data in Blender 4.2.
        file.file_slots[0].path = layer.name+'Image'
        for key in ('Image','IndexMA','Normal'):
            slot = file.inputs[0] if key == 'Image' else file.file_slots.new(layer.name+key)
            tree.links.new(render.outputs[key],slot)
    return gear, names


def pixels(path, raw=False):
    image = bpy.data.images.load(str(path),check_existing=False)
    if raw:
        image.colorspace_settings.name = 'Non-Color'
    if tuple(image.size) != (WIDTH, HEIGHT):
        raise RuntimeError('Invalid Blender pass size')
    data = np.empty(WIDTH*HEIGHT*4,dtype='f')
    image.pixels.foreach_get(data)
    bpy.data.images.remove(image)
    return data.reshape(HEIGHT, WIDTH, 4)[::-1,::-1].copy()


def cached_body(out, spec, i, markers):
    # A different weapon can reuse the original body without rendering the
    # Hero layer. Match its exact subpixel grounding by the two wrist sockets.
    wrist = spec['wrist_anchors'][i]
    dy = round(wrist[1]-markers['wrist'][1])
    for key, field in [('wrist','wrist_anchors'),('left_wrist','offhand_wrist_anchors')]:
        old = spec[field][i]
        point = markers[key]
        if abs(old[0]-point[0])>.002 or abs(old[1]-point[1]-dy)>.002 or abs(dy)>3:
            raise ValueError('Pose changed, rebuild this action before replacing its equipment')
    path = out / spec['pattern'].format(i=i)
    frame = np.rint(pixels(path,raw=True)[:,::-1]*255).astype(np.uint8)
    matte = (frame[:,:,3]!=0) & np.any(frame!=compositor.INK,axis=-1)
    return dy, compositor.shifted(matte,-dy)


def render(scene, rig, gear, action, index, scratch):
    key, base = rig.apply(action,index)
    phase = tau*index/ACTIONS[action][0]
    gear.apply(key,phase)
    # Leave one sample for the outer ink. A final integer correction for
    # subpixel contact is shared by every layer and projected marker.
    origin = base + (FOOT[1]-1 - HEIGHT*.5)/PPM
    scene.camera.location = TOWARD*5 + UP*origin
    bpy.context.view_layer.update()

    def project(point):
        return [round(FOOT[0] + RIGHT.dot(point)*PPM, 3),
                round(HEIGHT*.5 + (origin-point.z)*PPM, 3)]

    markers = {
        'tip': project(gear.homa.matrix_world.translation),
        'grip': project(rig.palm('R')), 'wrist': project(rig.wrist('R')),
        'left_grip': project(rig.palm('L')), 'left_wrist': project(rig.wrist('L')),
    }
    if key.umbrella:
        markers['parasol'] = project(gear.paper.matrix_world.translation)
    bpy.ops.render.render()
    passes = {}
    for layer in scene.view_layers:
        def get(name):
            return pixels(scratch/f'{layer.name}{name}{scene.frame_current:04d}.exr')
        rgba, ids, normals = get('Image'), get('IndexMA')[:,:,0].round().astype('i'), get('Normal')
        normals = normals[:,:,:3] @ VIEW.T
        ids[rgba[:,:,3]<.5] = 0
        passes[layer.name] = (rgba, ids, normals)
    return passes, markers


def run(args):
    if not bpy.app.background:
        raise RuntimeError('Use --background to protect unsaved work in the editor')
    if bpy.app.version[:2] != (4,2):
        raise RuntimeError('Use the validated Blender 4.2 LTS environment')
    out = args.out.resolve()
    protected = BASE.parent.resolve()
    if any(folder and folder.resolve().is_relative_to(protected)
           for folder in (out, out/'hutao', args.buffers)):
        raise RuntimeError('The model directory is read-only')
    if args.frames and out == DEST:
        raise RuntimeError('Frame probes need a separate --out directory')
    bpy.ops.wm.open_mainfile(filepath=str(BASE), load_ui=False, use_scripts=False)
    scene = bpy.context.scene
    body = next(o for o in scene.objects if o.type=='MESH' and not o.hide_render)
    rig = Rig(body.find_armature(),body)
    out.mkdir(exist_ok=True,parents=True)
    manifest = {
        'schema_version':1, 'frame_size':[WIDTH,HEIGHT], 'foot_anchor':list(FOOT),
        'world_scale':.60, 'palette_encoded':True, 'actions':{}
    }
    path = out/'player_manifest.json'
    if args.weapons_only or args.actions:
        if path.exists():
            manifest = json.loads(path.read_text(encoding='utf8'))
        elif out == DEST or args.weapons_only:
            raise RuntimeError('Run a complete build before updating in place')
    with TemporaryDirectory(prefix='embersong-passes-') as temp:
        scratch = Path(temp)
        gear, names = setup(scene,body,rig,scratch,args.weapons_only)
        for action in args.actions or ACTIONS:
            count, fps, loop = ACTIONS[action]
            patterns = {'homa':f'hutao/weapon_homa_{action}_{{i}}.png'}
            if action in ('glide','parry'):
                patterns['parasol'] = f'hutao/weapon_parasol_{action}_{{i}}.png'
            spec = dict(frames=count, fps=fps, loop=loop, pattern=f'hutao/player_{action}_{{i}}.png',
                        weapon_layers=patterns,weapon_anchors=[],grip_anchors=[],wrist_anchors=[],
                        offhand_anchors=[],offhand_wrist_anchors=[])
            if action not in ('idle','run','glide','wall_slide','hurt'):
                spec['sync_to_pose'] = True
            for i in range(count):
                if args.frames and i not in args.frames:
                    continue
                passes, markers = render(scene,rig,gear,action,i,scratch)
                prefix = f'{action}_{i}'
                if args.buffers:
                    args.buffers.mkdir(exist_ok=True,parents=True)
                    np.savez_compressed(args.buffers/(prefix+'.npz'),
                                        **{layer+str(j):array for layer,values in passes.items()
                                           for j,array in enumerate(values)},markers=json.dumps(markers),
                                        names=json.dumps(names))
                lock = cached_body(out,manifest['actions'][action],i,markers) if args.weapons_only else ()
                compositor.write_frame(out/'hutao',prefix,passes,names,markers,FOOT[1],*lock)
                for key, field in [('tip','weapon_anchors'), ('grip','grip_anchors'), ('wrist','wrist_anchors'),
                                   ('left_grip','offhand_anchors'), ('left_wrist','offhand_wrist_anchors'),
                                   ('parasol','parasol_anchors')]:
                    if key in markers:
                        spec.setdefault(field,[]).append(markers[key])
                print('FRAME',prefix,markers['tip'],flush=True)
            manifest['actions'][action] = spec
    if not args.frames:
        staging = path.with_suffix('.json.tmp')
        staging.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
        staging.replace(path)
    print('Embersong export complete',out)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--out',type=Path,default=DEST)
    parser.add_argument('--actions',nargs='+',choices=list(ACTIONS))
    parser.add_argument('--frames',nargs='+',type=int)
    parser.add_argument('--buffers',type=Path)
    parser.add_argument('--weapons-only',action='store_true')
    run(parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []))
