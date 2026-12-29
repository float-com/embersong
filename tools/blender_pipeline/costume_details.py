"""A few raised fittings survive a one-sample render of the original embroidered cloth.

These fittings have their own material pass IDs. The original PMX texture,
mesh, 21 material IDs and their semantic assignment are left intact.
"""
from math import cos, sin, tau
from mathutils import Matrix, Vector
import bpy

from .weapon_meshes import Builder


def dress(group, rig, materials):
    details = []
    def attach(geometry, bone):
        details.append(geometry.object('Fitting.'+bone,group,rig,bone,materials))

    # Pentagonal gilt plaque and stamped seal on the front of the crown.
    hat = Builder()
    face = [(-.042,-.132,1.531), (0,-.139,1.564), (.043,-.132,1.531),
            (.030,-.132,1.462), (-.031,-.132,1.462)]
    for a,b in zip(face,face[1:]+face[:1]):
        hat.face(22,a,b,(0,-.148,1.505))
    hat.rod((.002,-.149,1.481),(.005,-.149,1.531),.009,25)
    hat.rod((-.024,-.148,1.514),(.001,-.149,1.500),.008,25)
    # Petals read at three to five pixels. Tiny gold stamens catch the key.
    for pos,r in [((.149,-.023,1.502),.033), ((.126,-.083,1.472),.037),
                  ((.153,-.065,1.439),.030)]:
        p = Vector(pos)
        for i in range(5):
            a = tau*i/5
            at = p+Vector((.014,.45*r*cos(a),.45*r*sin(a)))
            hat.rod(at,at+Vector((.011,0,0)),r*.49,24,r*.29,6)
        hat.rod(p+Vector((.024,0,0)),p+Vector((.042,0,0)),.011,22,.009)
    attach(hat,'頭')

    chest = Builder()
    chest.rod((0,-.033,1.185),(0,-.031,1.246),.084,23,.070,12)
    for side in (-1,1):
        chest.rod((0,-.145,1.150),(.045*side,-.129,1.132),.010,22)
        chest.rod((0,-.154,1.154),(.056*side,-.117,1.187),.026,23,.038)
    chest.rod((0,-.142,1.15),(0,-.162,1.143),.023,22)
    attach(chest,'上半身2')

    for side, sign in [('L',1),('R',-1)]:
        cuff = Builder()
        cuff.rod((.362*sign,.008,.97),(.375*sign,.008,.96),.080,22,.082,12)
        attach(cuff,'ひじ.'+side)
        band = Builder()
        band.rod((.056*sign,-.006,.251),(.056*sign,-.006,.277),.048,23,.049,12)
        for i in range(5):
            a=tau*i/5
            v=Vector((.097*sign,.023*cos(a),.266+.023*sin(a)))
            band.rod(v, v+Vector((.012*sign,0,0)), .018,24,.015)
        band.rod((.101*sign,0,.266),(.116*sign,0,.266),.012,22)
        attach(band,'ひざD.'+side)
        buckle = Builder()
        buckle.rod((.053*sign,-.075,.055),(.053*sign,-.059,.061),.035,22,.034)
        attach(buckle,'足首D.'+side)

    # Gilt piping along the outside seam of each coattail. Bind each piece to
    # the same strip of cloth as the tassel so it lags behind extended poses.
    seam=[(.144,-.030,.906),(.174,.007,.826),(.204,.041,.743),
          (.232,.071,.661),(.253,.109,.577),(.276,.142,.493),(.292,.167,.406)]
    for side, sign in [('L',1),('R',-1)]:
        for j in range(6):
            edge=Builder()
            a, b = Vector(seam[j]), Vector(seam[j+1])
            a.x *= sign
            b.x *= sign
            inner=Vector((-.008*sign,.021,0))
            edge.rod(a,b,.012,26,.012)
            if j in (1,4):
                edge.rod(a*.28+b*.72,a*.06+b*.94,.013,22,.010)
            fold=Vector((-.007*sign,.054,.016))
            edge.face(27,a+inner,b+inner,b+fold,a+fold)
            if j in (3,4):
                edge.rod(a+fold,b+fold,.009,23,.012)
            else:
                edge.rod(a+fold,b+fold,.009,27,.010)
            if j==5:
                edge.rod(b+Vector((0,.034,.04)),b,.024,22,.016)
            attach(edge,f'后摆_{j}_2.{side}')
        fringe=Builder()
        fringe.rod((.284*sign,.166,.417),(.270*sign,.177,.314),.014,23,.025)
        fringe.rod((.280*sign,.173,.398),(.271*sign,.175,.375),.018,22,.023)
        attach(fringe,'后摆_6_2.'+side)
        hip=Builder()
        hip.rod((.016*sign,-.142,.946),(.104*sign,-.094,.889),.009,22)
        hip.rod((.108*sign,-.094,.891),(.133*sign,-.069,.914),.010,22)
        hip.rod((.115*sign,-.082,.892),(.141*sign,-.080,.898),.023,24,.016)
        attach(hip,'下半身')
    clasp=Builder()
    clasp.rod((0,-.143,1.148),(0,-.175,1.148),.019,22,.027)
    for sign in (-1,1):
        clasp.rod((0,-.172,1.147),(.039*sign,-.150,1.097),.010,22,.007)
    attach(clasp,'上半身2')

    # Store the rest offset relative to the MMD bone. Each articulation then
    # moves exactly with the same bone used in the character's skin weights.
    bpy.context.view_layer.update()
    for obj in details:
        obj.matrix_world = Matrix.Identity(4)
    bpy.context.view_layer.update()
