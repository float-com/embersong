"""Low-poly equipment. Local +X runs from butt towards the point, +Z across the blade.

The two meshes are staged in their own view layer, behind a body holdout.
The grip follows the MMD wrist dummy, so the motion library is weapon-agnostic.
"""
from math import cos, sin, sqrt, radians, tau

import bpy
from mathutils import Matrix, Vector

# Pass indices are disjoint from the 21 original material IDs.
# (identifier, palette slot or fixed colour, lightness bias)
MATERIALS = {
    22: ('Gilt.RaisedTrim', 4, .23), 23: ('Vermilion.Knot', 5, .14),
    24: ('Plum.Enamel', 1, .16), 25: ('Seal.Ink', '#261724', 0),
    26: ('Placket.Shadow', 5, -.40), 27: ('Placket.Silk', 3, -.43),
    31: ('Homa.Lacquer', '#57222e', 0), 32: ('Homa.Bronze', 4, -.20),
    33: ('Homa.Fillet', 4, .35), 34: ('Homa.Ember', 6, -.18),
    35: ('Homa.Flame', 6, .32), 36: ('Homa.Silk', 7, .02),
    37: ('Homa.Glass', '#fff6c4', 0), 38: ('Homa.Braid', 6, -.52),
    41: ('Parasol.Vermilion', 1, .02), 42: ('Parasol.Crimson', 1, -.32),
    43: ('Parasol.Gilt', 4, .39), 44: ('Parasol.Bamboo', 4, -.35),
    45: ('Parasol.Paper', 1, .36),
}
LENGTH = 1.58
UP = Vector((0, 0, 1))


class Builder:
    def __init__(self):
        self.points, self.polys, self.material = [], [], []

    def face(self, code, *vertices):
        size = len(self.points)
        self.points.extend(vertices)
        self.polys.append(list(range(size, size + len(vertices))))
        self.material.append(code)

    def rod(self, a, b, radius, material, end_radius=None, sides=8):
        a, b = Vector(a), Vector(b)
        n = (b-a).normalized()
        u = n.orthogonal().normalized()
        v = n.cross(u)
        end_radius = end_radius if end_radius is not None else radius
        rim = [u*cos(tau*k/sides) + v*sin(tau*k/sides) for k in range(sides)]
        for i, j in zip(rim, rim[1:]+rim[:1]):
            self.face(material, a+i*radius, a+j*radius, b+j*end_radius, b+i*end_radius)

    def jewel(self, ring, height, paints, *, y=0):
        # Raised centre ridge, hand-picked facets catch the key and rim lights.
        x0 = sum(x for x, z in ring)/len(ring)
        z0 = sum(z for x, z in ring)/len(ring)
        for n, ((x, z), (u, v)) in enumerate(zip(ring, ring[1:]+ring[:1])):
            a, b = (x, y, z), (u, y, v)
            self.face(paints[n%len(paints)], a, b, (x0, y+height, z0))
            self.face(paints[n%len(paints)], b, a, (x0, y-height, z0))

    def object(self, name, collection, rig, bone, materials):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.polys)
        slots = sorted(set(self.material))
        for code in slots:
            mesh.materials.append(materials[code])
        for poly, code in zip(mesh.polygons, self.material):
            poly.material_index = slots.index(code)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        obj.parent = rig.arm
        obj.parent_type = 'BONE'
        obj.parent_bone = bone
        return obj


def spear():
    g = Builder()
    g.rod((-LENGTH,0,0), (-.31,0,0), .0215, 31, .024)
    # Gilt ferrules, alternating lacquer wrap, and a faceted butt cap.
    for x in [-1.54, -1.48, -1.27, -1.23, -.67, -.637, -.516, -.465, -.41]:
        g.rod((x-.017,0,0), (x+.012,0,0), .031, 33 if x > -.55 or x < -1.47 else 32)
    for i in range(8):
        x = -.91 + i*.068
        g.rod((x,0,0), (x+.028,0,0), .025, 38)
    g.jewel([(-1.58,0),(-1.51,-.046),(-1.45,0),(-1.51,.046)], .045, [33,32,34,33])
    # A central lance with a split hot edge. Curled outer blades leave two
    # negative spaces between the wings and the carmine diamond.
    g.jewel([(-.415,0),(-.29,-.064),(-.175,-.046),(0,0),(-.16,.053),(-.27,.069)],
            .046, [32,34,33,35,34,32])
    for side in (-1, 1):
        z = lambda value: side*value
        g.jewel([(-.414,0),(-.382,z(.078)),(-.292,z(.122)),(-.305,z(.075)),
                 (-.248,z(.041)),(-.30,z(.017))], .042, [33,32,34,33,32,31])
        g.jewel([(-.326,z(.077)),(-.32,z(.139)),(-.245,z(.159)),(-.111,z(.103)),
                 (-.229,z(.118))], .025, [32,33,35,34,31])
        g.rod((-.332,.029,z(.094)),(-.25,.029,z(.146)),.013,33)
        g.rod((-.25,.029,z(.146)),(-.115,.014,z(.105)),.018,35,.001)
    g.jewel([(-.367,0),(-.276,-.09),(-.167,0),(-.276,.09)], .042, [32,33,33,32], y=.046)
    g.jewel([(-.329,0),(-.273,-.053),(-.202,0),(-.273,.052)], .027, [34,35,37,35], y=.087)
    g.rod((-.199,.049,0),(0,.002,0), .017, 35, .011)
    g.rod((-.116,.040,.017),(-.005,.006,.002), .012, 37, .010)
    return g


def tassel():
    g = Builder()
    g.rod((0,0,0), (0,0,-.078), .012, 33)
    g.jewel([(0,-.02),(-.035,-.078),(0,-.116),(.035,-.078)], .026, [34,36,34,33])
    for i in range(-1,2):
        g.rod((0,0,-.086),(.033*i,0,-.218+.022*i),.012,38 if i else 36,.021)
    return g


def parasol():
    g = Builder()
    # Local apex at zero. Twelve rib pairs and scalloped sections. Two rings
    # across the paper dome break up the shading at a shallow viewing angle.
    g.rod((-.69,0,0),(.039,0,0),.018,44)
    g.rod((-.024,0,0),(.053,0,0),.046,43,.011)
    g.rod((-.61,0,0),(-.68,0,0),.034,43,.026)
    def point(i, radius, x):
        a = i*tau/24
        return (x, radius*cos(a), radius*sin(a))
    for i in range(24):
        coat = [41,42,41,45,41,41][(i//2)%6]
        def strip(x, r, y, s, code, edge=False):
            a, b = y, y
            if edge:
                a += .028*(i%2)
                b += .028*((i+1)%2)
            g.face(code, point(i,r,x),point(i+1,r,x),point(i+1,s,b),point(i,s,a))
        strip(.004,.012,-.045,.268,coat)
        strip(-.045,.268,-.151,.521,coat)
        strip(-.151,.521,-.169,.563,43)
        strip(-.169,.563,-.211,.62,42,True)
        g.rod(point(i,.62,-.211+.028*(i%2)),point(i+1,.62,-.211+.028*((i+1)%2)),.013,43)
        if not i%2:
            g.rod((0,0,0),point(i,.268,-.045),.009,43)
            g.rod(point(i,.268,-.045),point(i,.62,-.211),.011,44)
            g.rod((-.305,0,0),point(i,.42,-.124),.009,44)
    return g


class Equipment:
    def __init__(self, group, rig, mats, forward, toward):
        self.rig, self.forward, self.toward = rig, forward, toward
        self.homa = spear().object('Homa',group,rig,'ダミー.R',mats)
        self.fringe = tassel().object('Homa.Fringe',group,rig,'ダミー.R',mats)
        self.paper = parasol().object('Parasol',group,rig,'ダミー.L',mats)
        bpy.context.view_layer.update()

    def _frame(self, hand, angle, distance, depth=0, opening=1):
        ax = radians(angle)
        x = (self.forward*cos(ax) + UP*sin(ax))*sqrt(1-depth*depth) + self.toward*depth
        z = UP*cos(ax) - self.forward*sin(ax)
        y = z.cross(x)
        basis = Matrix((x,y*opening,z*opening)).transposed().to_4x4()
        basis.translation = self.rig.palm(hand) + x*distance
        return basis

    def apply(self, key, phase):
        placement = self._frame('R',key.blade,key.grip,key.depth)
        self.homa.matrix_world = placement
        fringe = self._frame('R',-9 - 16*sin(phase) - key.wind*.36,0)
        fringe.translation = placement @ Vector((-LENGTH+.092,0,0))
        self.fringe.matrix_world = fringe
        self.paper.hide_render = not key.umbrella
        if key.umbrella:
            angle, opening, distance = key.umbrella
            self.paper.matrix_world = self._frame('L',angle,distance,.21,opening)
        bpy.context.view_layer.update()
