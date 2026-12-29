"""Quantise the Blender passes at their native resolution, with no filtering."""
import struct
import zlib
import numpy as np

from .weapon_meshes import MATERIALS

BODY = {
    '面':None, '面1':None, '白目':None, '目':None, '睫':None, '口舌':None,
    '二重':None, '眉':None, '齿':None, '目星':None, '肌':None,
    '帽':0, '帽_饰':1, '神之眼AL':1, '发':2, '服':3, '裤':3, '鞋袜':3,
    '戒指':4, '新規':4, '带1':5,
}
INK = (26,16,25,255)


def png(path, pixels):
    """Blender's PNG colour management must not transform ID or normal bytes."""
    def chunk(tag, value):
        return struct.pack('>I',len(value))+tag+value+struct.pack('>I',zlib.crc32(tag+value))
    h,w,channels = pixels.shape
    assert pixels.dtype == np.uint8 and channels == 4
    data = b''.join(b'\0'+row.tobytes() for row in pixels)
    header = struct.pack('>IIBBBBB',w,h,8,6,0,0,0)
    result = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR',header)+chunk(b'IDAT',zlib.compress(data,9))+chunk(b'IEND',b'')
    part = path.with_suffix('.png.tmp')
    part.write_bytes(result)
    part.replace(path)


def neighbours(mask, diagonal=False):
    pad = np.pad(mask.astype(np.uint8),1)
    count = pad[1:-1,2:] + pad[1:-1,:-2] + pad[2:,1:-1] + pad[:-2,1:-1]
    if diagonal:
        count += pad[2:,2:]+pad[:-2,2:]+pad[2:,:-2]+pad[:-2,:-2]
    return count


def mark(slot, light):
    g = np.where(light<.20,97,np.where(light>.70,222,159))
    return np.stack([np.full_like(g,24+30*slot),g,np.full_like(g,253)],axis=-1)


def srgb(rgb):
    return np.clip(np.where(rgb<.0031308,12.92*rgb,1.055*np.maximum(rgb,0)**(1/2.4)-.055),0,1)


def colour(ids, albedo, n, names):
    result = np.zeros(ids.shape+(4,),np.uint8)
    nx, ny, nz = n.transpose(2,0,1)
    light = nx*.31 + ny*.69 + nz*.46
    rgb = srgb(albedo[:,:,:3])
    value = rgb @ np.array([.30,.58,.12])
    for idx in np.unique(ids):
        if not idx:
            continue
        area = ids==idx
        if idx in names:
            name = names[idx]
            slot = BODY[name]
            if slot is None:
                original = rgb[area]
                if name in ('面','肌'):
                    # Warm half-tone and rose bounce under the brim/sleeves.
                    t = light[area,None]
                    skin = np.where(t < .13, [.865,.61,.615], [1,.87,.81])
                    skin = np.where(t > .44, [1.015,.989,.957], skin)
                    original = original * skin
                elif name == '目':
                    # 1–3 visible iris samples. Keep the red glint independent
                    # of the outfit and retain the dark upper lash.
                    original = np.where(original[:,0:1] < .42, original*[1.85,1,1],
                                        original*[1.1,.72,.61])
                result[area,:3] = (np.clip(original,0,1)*255).round()
            else:
                # Texture detail (e.g. woven cuffs) survives tone quantisation.
                centre = (.14,.35,.35,.24,.48,.39)[slot]
                contrast = (2.6,1.9,4.8,2.2,1.1,1.3)[slot]
                shade = light[area]*.92 + .155 + (value[area]-centre)*contrast
                if name == '鞋袜':
                    shade = .68*light[area] + .38*value[area] + .035
                if name == '发':
                    shade -= .09
                result[area,:3] = mark(slot,shade)
        else:
            _, slot, bias = MATERIALS[idx]
            if isinstance(slot,str):
                result[area,:3] = list(bytes.fromhex(slot[1:]))
            else:
                result[area,:3] = mark(slot,light[area]*.86+.16+bias)
        result[area,3] = 255
    return result


def shifted(image,dy):
    if not dy:
        return image
    result = np.zeros_like(image)
    if dy>0:
        result[dy:] = image[:-dy]
    else:
        result[:dy] = image[-dy:]
    return result


def write_frame(directory, tag, passes, names, markers, foot, offset=0, covered=None):
    directory.mkdir(parents=True,exist_ok=True)
    if 'Hero' in passes:
        sole_id = next(i for i,v in names.items() if v=='鞋袜')
        sole = passes['Hero'][1] == sole_id
        offset = int(foot-2-np.where(sole)[0].max())
        if abs(offset)>3:
            raise ValueError(f'{tag}: sole correction too large ({offset})')
        covered = passes['Hero'][1] != 0
        # Use the cleaned matte for both full and equipment-only renders.
        # Otherwise a discarded single-texel fleck can mask an outline.
        covered &= neighbours(covered,True)>0
    if covered is None:
        raise ValueError('Missing body matte for '+tag)
    for point in markers.values():
        point[1] = round(point[1]+offset,3)
    for layer, (rgba, ids, normals) in passes.items():
        # A double-sided PMX card can supply a backward normal.
        normals = np.where(normals[:,:,2:]<0, -normals, normals)
        length = np.linalg.norm(normals,axis=2,keepdims=True)
        normals = normals / np.maximum(length,1e-6)
        planes = [('player',ids>0)] if layer=='Hero' else [('weapon_homa',(ids>=31)&(ids<40))]
        if 'parasol' in markers and layer=='Arms':
            planes.append(('weapon_parasol',ids>=41))
        for name,mask in planes:
            mask &= neighbours(mask,True)>0
            if not np.any(mask):
                raise ValueError('Empty '+name+' in '+tag)
            border = (neighbours(mask)>0) & ~mask
            if layer=='Arms':
                # Never draw a dark rim over the fingers concealing the shaft.
                border &= (ids==0) & ~covered
            paint = colour(np.where(mask,ids,0),rgba,normals,names)
            paint[border] = INK
            normal = np.zeros_like(paint)
            normal[:,:,:3] = (128,128,255)
            normal[mask,:3] = np.rint((normals[mask]*.5+.5)*255)
            normal[:,:,3] = paint[:,:,3]
            paint = shifted(paint,offset)
            y, x = np.nonzero(paint[:,:,3])
            if x.min()==0 or y.min()==0 or x.max()==ids.shape[1]-1 or y.max()==ids.shape[0]-1:
                raise ValueError(f'{tag}: {name} clipped on canvas')
            if name=='player' and y.max()+1!=foot:
                raise ValueError(f'{tag}: foot contact lost')
            png(directory/f'{name}_{tag}.png',paint)
            png(directory/f'{name}_{tag}_n.png',shifted(normal,offset))
    return offset
