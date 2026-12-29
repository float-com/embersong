"""Discrete combat keys for the 4.2 mmd_tools rig. Distances in metres, angles in degrees.

L is the flower/camera side. A foot key is (forward reach, lift, toe pitch).
An arm key is (upper, forearm, opening), angles from hanging toward forward.
Near and far hands can lead independently of the hip turn.
"""
from dataclasses import dataclass
from math import acos, atan2, cos, degrees, pi, radians, sin, sqrt

import bpy
from mathutils import Matrix, Quaternion, Vector

# Frame counts follow the game. Stateful attacks opt into the physics phase
# clock. FPS still describes ordinary playback in a sprite viewer.
ACTIONS = {
    "idle": (6, 5, True), "run": (8, 14, True), "jump": (4, 12, False),
    "fall": (4, 12, False), "wall_slide": (4, 8, True), "glide": (4, 7, True),
    "dash": (5, 30, False), "attack_1": (7, 23, False), "attack_2": (8, 22, False),
    "attack_3": (8, 16, False), "dive_slam": (6, 14, False), "parry": (6, 16, False),
    "skill_e": (6, 28, False), "ult_q": (8, 26, False), "hurt": (4, 18, False),
}


@dataclass(frozen=True)
class Key:
    # hip height above the ankle, torso lean/yaw and independent eye-line
    hips: float
    lean: float
    turn: float
    gaze: float
    left: tuple
    right: tuple
    near: tuple
    far: tuple
    # projected spear elevation, distance grip->tip, air drag in the locks
    blade: float
    grip: float
    wind: float
    tilt: float = 0
    shift: float = 0
    # a short axis in depth sells a spinning shaft without shortening its mesh
    depth: float = 0
    umbrella: tuple = ()


def pose(action, i):
    t = 2 * pi * i / ACTIONS[action][0]
    s, c = sin(t), cos(t)
    idle_l, idle_r = (-.235, 0, 0), (.19, 0, 0)
    if action == "idle":
        return Key(.753 + .006*s, 3 + s, 37, 46, idle_l, idle_r,
                   (-38, 28, 27), (19, 68 + 4*s, 20), -151 + 2*s, 1.29,
                   14 + 3*c, -2 + .5*s)
    if action == "run":
        # Contact, weight, passing, toe-off, opposing leg leads by half a cycle.
        feet = [(.42, 0, -9), (.20, 0, 0), (-.12, 0, 4), (-.45, 0, 28),
                (-.55, .13, 53), (-.36, .28, 62), (.02, .31, 46), (.34, .16, 16)]
        arm = [(47, 131, 16), (33, 122, 16), (-2, 100, 18), (-44, 63, 21),
               (-76, 7, 26), (-66, 14, 24), (-22, 68, 19), (23, 115, 16)]
        return Key([.648, .611, .668, .690][i%4], 20 + 2*sin(2*t), 5 - 13*c, 17 + 2*c,
                   feet[i], feet[(i+4)%8], arm[i], (-46 - 17*c, -12 - 18*c, 25),
                   -162 + 4*sin(2*t), .99, 57 + 8*cos(2*t), 5)
    if action == "jump":
        return [
            Key(.61, 24, 12, 18, (.29, 0, 12), (-.43, .08, 43), (32, 114, 17), (-52, -8, 20), -153, 1.02, 32, -5),
            Key(.72, 14, 8, 12, (.29, .30, 28), (-.32, 0, 44), (61, 145, 24), (-58, -16, 20), -147, 1.08, 16, -9),
            Key(.69, 8, 4, 22, (.22, .37, 34), (-.34, 0, 53), (45, 137, 19), (-72, -6, 27), -151, 1.07, 9, -5),
            Key(.68, 6, 9, 23, (.25, .27, 33), (-.42, 0, 44), (15, 111, 23), (-43, 20, 26), -165, 1.09, 27),
        ][i]
    if action == "fall":
        return Key(.69, 2 - 2*i, 17 + i*3, 20, (.19, .22 - .06*i, 27-i*4),
                   (-.32 + .055*i, 0, 37-i*5), (-28-i*9, 57 - 14*i, 32+i*7),
                   (36+i*11, 97+i*5, 24), 35 - 13*i, .88, 48 + 12*i, 11)
    if action == "wall_slide":
        return Key(.56 + .02*s, -5 + 1.5*s, 11, 20, (.28, .20, -51), (-.30, 0, 38),
                   (77, 99 + 4*s, 16), (-55, -31 + 8*s, 22), -155 + 3*s, .93,
                   39 + 4*s, 7, -.145)
    if action == "glide":
        return Key(.61 + .02*s, -7 + s, 18, 23, (.22, .13 + .04*c, 28),
                   (-.36, 0, 43), (105, 157 + 3*s, 14), (-59, -15 + 8*s, 21),
                   -151 + 3*c, 1.04, 42 + 5*c, 7, 0, 0, (99+2*s, .97, .49))
    if action == "dash":
        stretch = sin(i*pi/4)
        return Key(.55 - .135*stretch, 36 + 23*stretch, 8 - 18*stretch, 12,
                   (.13 + .12*stretch, 0, 15), (-.54 - .09*stretch, .10, 57),
                   (-63 - 25*stretch, -36 - 40*stretch, 22), (18, 42 - 15*stretch, 23),
                   -169 - 11*stretch, 1.22, 61 + 20*stretch, 12+5*stretch, -.08)
    if action == "attack_1":
        return [
            Key(.70, 13, -5, 21, (.22, 0, 0), (-.26, 0, 0), (39, 85, 14), (-28, 61, 23), -143, 1.13, 23, 3, -.05, -.32),
            Key(.632, 21, -27, 14, (.31, 0, 0), (-.29, 0, 9), (64, 88, 19), (-70, 27, 22), -24, 1.20, 22, 4, -.10),
            Key(.595, 26, 4, 12, (.38, 0, 0), (-.39, 0, 12), (4, 40, 38), (-14, 65, 21), -8, 1.01, 38, 6, -.04),
            Key(.54, 33, 39, 11, (.31, 0, 0), (-.53, 0, 18), (-80, -62, 19), (62, 85, 9), -3, .645, 70, 7, .035),
            Key(.528, 32, 42, 12, (.30, 0, 0), (-.54, 0, 19), (-86, -67, 14), (62, 88, 9), -2, .64, 74, 7, .04),
            Key(.602, 24, 28, 16, (.32, 0, 0), (-.44, 0, 12), (-54, 12, 24), (31, 73, 15), -10, .86, 55, 3),
            Key(.694, 13, 18, 23, (.24, 0, 0), (-.31, 0, 4), (-30, 39, 20), (12, 61, 21), -25, .972, 31),
        ][i]
    if action == "attack_2":
        return [
            Key(.675, 18, 10, 16, (.28, 0, 0), (-.28, 0, 6), (-18, 57, 25), (6, 65, 21), -28, 1.06, 23),
            Key(.535, 34, -19, 16, (.39, 0, 0), (-.39, 0, 10), (39, 118, 18), (-52, 5, 29), -30, 1.15, 35, 10, -.075),
            Key(.477, 43, -7, 12, (.39, 0, 0), (-.47, 0, 13), (-15, 100, 23), (-12, 23, 21), -23, 1.07, 47, 10),
            Key(.554, 29, 32, 8, (.32, 0, 0), (-.53, 0, 20), (-76, -35, 24), (43, 71, 10), -12, .78, 62, 3),
            Key(.665, 4, 48, 17, (.23, 0, 0), (-.41, 0, 22), (-71, -40, 34), (78, 103, 13), 36, .83, 63, -15),
            Key(.745, -8, 50, 26, (.14, 0, 0), (-.25, 0, 30), (-35, 5, 31), (94, 133, 14), 65, .546, 48, -12, 0, .38),
            Key(.70, -1, 39, 28, (.24, 0, 0), (-.28, 0, 10), (-30, 29, 23), (73, 121, 23), 92, .58, 31, -8),
            Key(.69, 8, 23, 24, (.24, 0, 0), (-.28, 0, 8), (-12, 49, 17), (36, 86, 19), 70, .84, 18, -3),
        ][i]
    if action == "attack_3":
        return [
            Key(.675, 12, 24, 20, (.23, 0, 0), (-.32, 0, 10), (6, 95, 18), (43, 109, 21), 77, .75, 19, -3, -.04),
            Key(.57, 28, -43, -23, (.34, 0, 0), (-.32, 0, 10), (71, 128, 23), (-74, -53, 27), 166, .93, 42, 8, -.09, .20),
            Key(.474, 41, -61, -10, (.415, 0, 0), (-.36, 0, 10), (58, 109, 20), (-62, 25, 35), -18, 1.21, 57, 11, -.12, .50),
            Key(.404, 50, 48, 12, (.33, 0, 0), (-.66, 0, 28), (-92, -75, 21), (72, 86, 7), 1, .55, 76, 12, .035),
            Key(.393, 51, 55, 14, (.32, 0, 0), (-.665, 0, 31), (-102, -80, 15), (76, 88, 6), 2, .555, 82, 12, .04),
            Key(.418, 47, 53, 10, (.35, 0, 0), (-.635, 0, 24), (-95, -69, 18), (64, 82, 8), 1, .605, 79, 11, .03),
            Key(.551, 27, 38, 14, (.33, 0, 0), (-.51, 0, 13), (-62, -15, 28), (27, 61, 17), -11, .84, 59, 7),
            Key(.662, 14, 25, 23, (.25, 0, 0), (-.39, 0, 12), (-26, 33, 18), (7, 52, 24), -40, 1, 30, 1, 0, -.41),
        ][i]
    if action == "dive_slam":
        return [
            Key(.581, 9, 30, 22, (.22, .25, 23), (-.33, 0, 42), (30, 127, 21), (60, 127, 12), 60, .72, 31, -7),
            Key(.53, 19, 34, 19, (.18, .29, 31), (-.31, 0, 50), (80, 105, 24), (34, 80, 14), -35, 1.03, 43, 16),
            Key(.621, 13, 21, 17, (.16, .30, 49), (-.28, 0, 48), (69, 117, 20), (26, 48, 14), -89, .743, 99, 21),
            Key(.365, 45, 32, 14, (.33, 0, 0), (-.55, 0, 30), (-72, -41, 21), (41, 71, 12), -90, .530, 108, 18, -.055),
            Key(.389, 40, 30, 15, (.32, 0, 0), (-.54, 0, 30), (-61, -16, 21), (43, 71, 12), -90, .569, 81, 15, -.035),
            Key(.596, 24, 23, 20, (.25, 0, 0), (-.43, 0, 21), (-28, 11, 21), (12, 59, 14), -61, .78, 39, 6),
        ][i]
    if action == "parry":
        open_amount = [.47, .87, 1, 1, .92, .58][i]
        brace = [0, .6, 1, .9, .57, .17][i]
        return Key(.675 - .10*brace, 9 - 8*brace, -9*brace, 14, (.34, 0, 0),
                   (-.343, 0, 5), (20 + 39*brace, 99 - 6*brace, 14), (-57, -7 + 10*brace, 25),
                   -151 + 6*brace, 1.0, 27 + brace*23, 3, -.05, 0, (15 - 12*brace, open_amount, .52))
    if action == "skill_e":
        return [
            Key(.64, 18, 1, 17, idle_l, idle_r, (-12, 128, 22), (-38, 8, 28), -154, 1.04, 21, 14),
            Key(.625, 23, 4, 24, idle_l, idle_r, (3, 149, 16), (-22, 53, 26), -66, .72, 35, 11),
            Key(.692, 4, 28, 31, idle_l, idle_r, (35, 142, 25), (22, 84, 17), -14, .88, 57, -6),
            Key(.77, -10, 41, 32, idle_l, idle_r, (58, 130, 24), (46, 112, 15), 64, .68, 79, -13),
            Key(.76, -6, 29, 29, idle_l, idle_r, (43, 135, 19), (23, 95, 25), 145, 1.03, 71, -6),
            Key(.727, 3, 23, 26, idle_l, idle_r, (-5, 125, 18), (12, 53, 25), 196, 1.26, 43),
        ][i]
    if action == "ult_q":
        return [
            Key(.67, 18, 3, 27, idle_l, idle_r, (14, 117, 21), (7, 47, 23), -149, 1.18, 22),
            Key(.61, 24, -36, -19, (.17, 0, 0), (-.31, 0, 12), (50, 121, 25), (-61, -39, 22), -177, .95, 48, 9),
            Key(.59, 18, -94, -97, (.22, 0, 0), (-.33, 0, 13), (-24, 100, 39), (-6, 20, 34), 132, .94, 63, 4, 0, -.46),
            Key(.63, 14, -158, -163, (.28, 0, 0), (-.29, 0, 15), (-61, 14, 33), (32, 66, 32), 18, 1.24, 66, 5, 0, -.42),
            Key(.658, 4, 125, 83, (.24, 0, 0), (-.31, 0, 18), (27, 85, 32), (43, 96, 34), -11, .90, 71),
            Key(.61, 16, 44, 29, (.29, 0, 0), (-.42, 0, 16), (78, 119, 22), (-45, 14, 24), -143, 1.11, 78, -5),
            Key(.60, 23, -6, 18, (.33, 0, 0), (-.42, 0, 13), (80, 95, 23), (-73, -39, 26), -167, .92, 69, -2),
            Key(.698, 12, 11, 23, (.28, 0, 0), (-.31, 0, 8), (42, 77, 25), (-39, 21, 21), -152, 1.11, 43),
        ][i]
    if action == "hurt":
        push = [1, .84, .45, .15][i]
        return Key(.67-.075*push, -31*push, 18 - 29*push, 25, (-.31, 0, 9),
                   (.32, .145*push, 13), (13 + 30*push, 129, 22), (-28, 38, 28),
                   -149 - 51*push, 1.03, 8-11*push, -20*push, -.065*push)
    raise KeyError(action)


def rot(axis, angle):
    return Quaternion(axis, radians(angle))


def rx(a):
    return rot((1, 0, 0), a)


def ry(a):
    return rot((0, 1, 0), a)


def rz(a):
    return rot((0, 0, 1), a)


class Rig:
    """Apply armature-space rotations to the PMX rest frames, including D bones."""

    def __init__(self, arm, body):
        self.arm = arm
        self.body = body
        self.bones = arm.pose.bones
        self.rest = {b.name: b.bone.matrix_local.to_quaternion() for b in self.bones}
        self._eye_detail()
        self.shapes = body.data.shape_keys.key_blocks
        # The imported IK constraints and MMD transfer helpers would otherwise
        # overwrite authored FK in headless renders. Nothing is saved to .blend.
        for bone in self.bones:
            bone.rotation_mode = 'QUATERNION'
            for c in bone.constraints:
                c.mute = True
        self.soles = list({i for face in body.data.polygons
                           if body.data.materials[face.material_index].name == '鞋袜'
                           for i in face.vertices if body.data.vertices[i].co.z < .053})
        if len(self.soles) < 10 or len(self.bones) != 294:
            raise RuntimeError('Unexpected base model or missing soles')

    def _eye_detail(self):
        """Keep the PMX iris and one warm catchlight legible at a 1–3 texel width."""
        mesh = self.body.data
        # The original star is parked behind the eyeball. Bring just the
        # camera-side star to its surface on open, three-quarter eye poses.
        # Shape keys preserve the original UVs, eye weights and fixed colours.
        for name, scale in [('目', 1.31), ('目星', .60)]:
            key = self.body.shape_key_add(name='Pixel.'+name, from_mix=False)
            vertices = {i for f in mesh.polygons if mesh.materials[f.material_index].name == name
                        for i in f.vertices}
            for side in ([1] if name == '目星' else [1, -1]):
                group = sorted(i for i in vertices if mesh.vertices[i].co.x*side > 0)
                center = sum((mesh.vertices[i].co for i in group), Vector()) / len(group)
                offset = Vector((.0045,-.025,.004)) if name == '目星' else Vector((0,-.00093,0))
                for i in group:
                    key.data[i].co = center + (mesh.vertices[i].co-center)*scale + offset

    def _drive(self, name, delta):
        """delta rotates original bone directions, not local +Y axes."""
        parent = self.bones[name].parent
        while parent and parent.name not in self.absolute:
            parent = parent.parent
        local = self.absolute[parent.name].inverted() @ delta if parent else delta
        rest = self.rest[name]
        self.bones[name].rotation_quaternion = rest.inverted() @ local @ rest
        self.absolute[name] = delta

    def _leg(self, side, foot, height, yaw):
        fore, lift, pitch = foot
        # Solve the planar two-link chain analytically. The rear toe is the
        # pivot on push-off. The final sole lock uses evaluated mesh vertices.
        down = height - lift - max(0, .14*sin(radians(pitch)))
        a, b = .387, .406
        d = max(.09, min(.792, sqrt(fore*fore + down*down)))
        line = atan2(fore, down)
        hip = degrees(line + acos((a*a+d*d-b*b)/(2*a*d)))
        shin = degrees(line - acos((b*b+d*d-a*a)/(2*b*d)))
        for part, angle in (('足', -hip-.6), ('ひざ', -shin-6.3), ('足首', pitch)):
            delta = rz(yaw) @ rx(angle)
            for suffix in ('', 'D'):
                self._drive(part+suffix+'.'+side, delta)

    def _arm(self, side, arm, yaw, grasp, gesture):
        upper, fore, spread = arm
        sign = 1 if side == 'L' else -1
        shoulder = rz(yaw) @ rx(-max(0, upper-76)*.38)
        self._drive('肩.'+side, shoulder)
        # The arm already slopes 39 degrees down from the horizontal at rest.
        self._drive('腕.'+side, rz(yaw) @ rx(-upper) @ ry(sign*(51.2-spread)))
        self._drive('ひじ.'+side, rz(yaw) @ rx(-fore) @ ry(sign*(51.2-spread*.43)))
        self._drive('手首.'+side, rz(yaw) @ rx(-fore - (13 if gesture else 0)) @ ry(sign*47))
        for finger in ('人指','中指','薬指','小指'):
            for joint, curl in zip('１２３', (54, 72, 43)):
                keep = gesture and finger in ('人指','中指')
                angle = 0 if keep else curl * (1 if grasp else .21)
                bone = finger+joint+'.'+side
                self.bones[bone].rotation_quaternion = self.rest[bone].inverted() @ ry(sign*angle) @ self.rest[bone]

    def _cloth(self, side, key, phase, spin):
        sign = 1 if side == 'L' else -1
        wind = key.wind
        # Quarter-cycle lag along each lock. Keep negative space between the
        # locks, expose the far red tip when viewed at a shallow side angle.
        for j in range(15):
            u = j / 14
            wave = sin(phase - 4*u + sign*.8)
            lift = wind*(.65 + .49*sin(u*2.7)) + 5*wave + sign*(10 + 3*cos(phase)) - 15*u**3
            if side == 'R':
                lift += max(0, min(22, (60-wind)*.57)) * (.73+u*.42)
                lift -= max(0, min(10, (wind-55)*.55))
            twist = key.gaze*(1-u)*.12 + sign*(17 + 4*u) + spin*17
            self._drive(f'后发3_{j}_1.{side}', rz(twist) @ rx(lift) @ ry(sign*(-12+12*u)))
        for j in range(6):
            sway = sin(phase - j*.77 + sign)
            self._drive(f'帽带_{j}_1.{side}', rz(11*sign+spin*25) @ rx(10 + .66*wind + 11*sway))
            self._drive(f'侧发2_{j}_1.{side}', rz(key.gaze*.80) @ rx(key.lean + .26*wind + 4*sway))
        for j in range(7):
            lift = wind*(.47 + .37*j/6) + sin(phase-j*.65+sign)*6 - 7*(j/6)**3
            for strip in range(3):
                self._drive(f'后摆_{j}_{strip}.{side}', rz(sign*6+spin*32) @ rx(lift+sign*5))
        for j in range(5):
            self._drive(f'带_{j}_1.{side}', rz(key.turn*.58+sign*9) @ rx(-19 - wind*.29 + 7*sin(phase-j)))

    def apply(self, action, index):
        k = pose(action, index)
        self.absolute = {}
        phase = 2*pi*index/ACTIONS[action][0]
        # One global origin for steps. The hip vertical translation is later
        # solved by grounding the lowest of the two articulated shoes.
        root = self.bones['センター']
        root.location = self.rest[root.name].inverted() @ Vector((0, .035-k.shift, 0))
        spin = (1 if action == 'ult_q' and 1 <= index <= 5 else 0)
        yaw = k.turn * (.59 if spin else .18)
        self._drive('腰', rz(yaw))
        self._drive('下半身', rz(yaw))
        for name, fraction in [('上半身',.58), ('上半身3',.82), ('上半身2',1)]:
            self._drive(name, rx(k.lean*fraction) @ rz(yaw + (k.turn-yaw)*fraction))
        self._drive('首', rx(k.lean*.32 + k.tilt*.68) @ rz(k.gaze))
        self._drive('頭', rx(k.tilt) @ rz(k.gaze) @ ry(2.5*sin(phase)))
        # Preserve the hat seal and two readable eyes at native resolution.
        self.bones['頭'].scale = (1.32, 1.32, 1.32)
        for side in ('L','R'):
            near = side == 'L'
            self._leg(side, k.left if near else k.right, k.hips, yaw*.28)
            self._arm(side, k.near if near else k.far, k.turn*(.85 if spin else .34),
                      not near or bool(k.umbrella), near and action == 'skill_e')
            self._cloth(side, k, phase, spin)
        closed = action == 'hurt' and index < 3
        wink = action == 'ult_q' and index in (5,6)
        self.shapes['まばたき'].value = 1.0 if closed else 0.
        self.shapes['Pixel.目'].value = 0. if closed or wink else 1.
        self.shapes['Pixel.目星'].value = 1. if k.gaze >= 26 and not (closed or wink) else 0.
        self.shapes['にやり'].value = .90 if action in ('idle', 'skill_e', 'ult_q') else .1
        self.shapes['ウィンク'].value = .92 if wink else 0
        self.shapes['あ'].value = .59 if action == 'idle' or (action.startswith('attack') and index in (3,4)) else 0
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        evaluated = self.body.evaluated_get(deps)
        bottom = min(evaluated.data.vertices[v].co.z for v in self.soles)
        return k, bottom

    def palm(self, side):
        # MMD's dummy head is on the proximal palm, 40 mm past the wrist.
        return self.arm.matrix_world @ self.bones['ダミー.'+side].head

    def wrist(self, side):
        return self.arm.matrix_world @ self.bones['手首.'+side].head
