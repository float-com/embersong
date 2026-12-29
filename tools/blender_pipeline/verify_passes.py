"""Cross-check a full 128x96 release against the retained Blender passes.

Run with the workstation's Python + NumPy + Pillow. No writes and no Blender
session are needed. Expected material semantics are independent of the baker.
"""
import argparse
from collections import Counter
import json
from pathlib import Path

import numpy as np
from PIL import Image


FIXED = "面 面1 白目 目 睫 口舌 二重 眉 齿 目星 肌".split()
BODY = {**dict.fromkeys(FIXED),
        '帽': 0, '帽_饰': 1, '神之眼AL': 1, '发': 2, '服': 3,
        '裤': 3, '鞋袜': 3, '戒指': 4, '新規': 4, '带1': 5}
DETAILS = {22: 4, 23: 5, 24: 1, 25: None, 26: 5, 27: 3,
           31: None, 32: 4, 33: 4, 34: 6, 35: 6, 36: 7, 37: None, 38: 6,
           41: 1, 42: 1, 43: 4, 44: 4, 45: 1}
LEVELS = (97, 159, 222)


def require(valid, message):
    if not valid:
        raise ValueError(message)


def read(path):
    with Image.open(path) as image:
        require(image.size == (128, 96) and image.mode == 'RGBA', f'Invalid source image: {path}')
        return np.asarray(image)


def check_layer(path, ids, vectors, names, sampled, tones):
    image = read(path)
    normal = read(path.with_name(path.stem + '_n.png'))
    alpha = image[:, :, 3]
    require(np.array_equal(alpha, normal[:, :, 3]) and set(np.unique(alpha)) == {0, 255},
            f'Opacity mismatch: {path}')
    # Outline pixels are manufactured after the EXR passes and have a flat normal.
    ink = np.all(image == (26, 16, 25, 255), axis=-1)
    surface = (alpha != 0) & ~ink
    n = vectors[surface].copy()
    n[n[:, 2] < 0] *= -1
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    error = np.abs((n * .5 + .5) * 255 - normal[surface, :3]).max()
    require(error <= .501, f'Normal error of {error:.4f} bytes in {path}')

    for index in np.unique(ids[surface]):
        selected = surface & (ids == index)
        rgb = image[selected, :3]
        if index in names:
            name = names[index]
            sampled[name] += len(rgb)
            slot = BODY[name]
        else:
            slot = DETAILS[index]
        if slot is None:
            require(not np.any(rgb[:, 2] == 253), f'Fixed region encoded in {path}')
        else:
            require(np.all(rgb[:, 0] == 24 + 30 * slot) and np.all(rgb[:, 2] == 253)
                    and set(np.unique(rgb[:, 1])).issubset(LEVELS),
                    f'Unexpected code for material {index} in {path}')
            for level in LEVELS:
                tones[slot, level] += int(np.count_nonzero(rgb[:, 1] == level))
    return int(surface.sum())


def verify(out, buffers):
    manifest = json.loads((out / 'player_manifest.json').read_text(encoding='utf8'))
    sampled, tones, counts = Counter(), Counter(), Counter()
    matched = 0
    for action, clip in manifest['actions'].items():
        for i in range(clip['frames']):
            tag = f'{action}_{i}'
            with np.load(buffers / (tag + '.npz'), allow_pickle=False) as passes:
                names = {int(k): v for k, v in json.loads(str(passes['names'])).items()}
                require(set(names.values()) == set(BODY) and len(names) == 21, f'Material set changed: {tag}')
                hero_ids = passes['Hero1']
                sole = next(key for key, name in names.items() if name == '鞋袜')
                dy = int(manifest['foot_anchor'][1] - 2 - np.where(hero_ids == sole)[0].max())
                layers = {'body': clip['pattern'], **clip['weapon_layers']}
                for key, pattern in layers.items():
                    layer = 'Hero' if key == 'body' else 'Arms'
                    file = out / pattern.format(i=i)
                    ids = np.roll(passes[layer + '1'], dy, axis=0)
                    vectors = np.roll(passes[layer + '2'], dy, axis=0)
                    matched += check_layer(file, ids, vectors, names, sampled, tones)
                    counts[key] += 1
    require(counts == {'body': 88, 'homa': 88, 'parasol': 10}, f'Incomplete release: {counts}')
    missing = sorted(set(BODY) - set(sampled))
    require(not missing, f'No surviving samples for PMX materials: {missing}')
    grid = [[tones[slot, level] for level in LEVELS] for slot in range(8)]
    require(all(min(row) > 0 for row in grid), f'Incomplete palette: {grid}')
    print('PMX 21/21 | 11 fixed, 10 dyed | visible samples by material')
    print(json.dumps(dict(sampled), ensure_ascii=False))
    print('Palette 24/24 | shadow, middle, highlight by slot')
    print(grid)
    print(f'Normals: {matched} non-ink samples match Blender, max tolerance 0.501 byte')
    print('RGBA pairs with identical binary alpha:', dict(counts))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--out', type=Path, default=Path(__file__).resolve().parents[2] / 'assets/sprites')
    parser.add_argument('--buffers', type=Path, required=True, help='Pass directory from a full --buffers build')
    args = parser.parse_args()
    verify(args.out, args.buffers)
