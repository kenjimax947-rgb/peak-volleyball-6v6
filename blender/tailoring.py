"""Fit the existing jersey and join the captured arm rings, in metres.

Retain the point/loop ordering: export uses the source UV and part indices.
No rig, head parts, action curves or jersey decals are regenerated here.
"""
from mathutils import Vector
from math import cos, sin, pi
import bpy


def tailor(data, local, rest):
    ids = data['bones']
    blends = {}
    joins = []
    for i, p in enumerate(local):
        if ids[i] == 1 and data['tex'][i] == 0 and .587 < p.y < .74:
            # The collar remains flared, narrowing above the collarbones.
            color = data['color'][3*i:3*i+3]
            if color[0] > color[2] * 1.25:
                p.x *= .935 if p.y < .71 else .97
                p.z *= .956

    for bone, side in [(3, -1), (6, 1)]:
        upper = [i for i, k in enumerate(ids) if k == bone]
        lower = [i for i, k in enumerate(ids) if k == bone+1]
        assert len(upper) == 541 and len(lower) >= 130
        # Meet the end of the humerus in the plane bisecting the rest bend.
        # The duplicate boundaries have exactly the same weights as well as
        # positions, so neither elbow opens when the arm rotates or stretches.
        u, f = rest[bone], rest[bone+1]
        elbow = f.translation
        q = u.to_quaternion().slerp(f.to_quaternion(), .5)
        for j in range(13):
            theta = j*pi/6
            co = elbow + q @ Vector((-.0425*cos(theta), 0, .0425*sin(theta)+.001))
            a, b = upper[j], lower[117+j]
            local[a] = u.inverted() @ co
            local[b] = f.inverted() @ co
            blends[a] = (bone+1, .50)
            blends[b] = (bone, .50)
            joins.append((a, b))
            for k, w in [(1, .205), (2, .055)]:
                i = upper[j+13*k]
                blends[i] = (bone+1, w)
                local[i].y += .009 if k == 1 else .005
                i = lower[117+j-13*k]
                blends[i] = (bone, w)
                local[i].y -= .016 if k == 1 else .004
        # Retain the old auxiliary joint cap as an internal knuckle.
        center = Vector((0, -.313, 0))
        for i in upper[130:196]:
            local[i] = center + (local[i]-center)*.50
            blends[i] = (bone+1, .50)

        # Ease the cap of the sleeve into the shoulder. A small amount of
        # upper-chest influence keeps the fabric from bulging during a block.
        for i in upper[196:485]:
            p = local[i]
            p.x *= .957
            p.z *= .964
            if p.y > .0:
                p.y *= .93
                blends[i] = (1, min(.23, p.y*3.8))

        # The old piping had two hexagonal tubes per stripe. Lay the original
        # 7x2 strips flat along the sleeve, following its changing radius.
        # The last row of each upper strip meets the first of the lower one.
        def border(row, z):
            index = 0 if side == -1 else 8
            step = -side if z > 0 else side
            a = local[upper[196+17*row+index]]
            b = local[upper[196+17*row+(index+step)%16]]
            return a.lerp(b, (z-a.z)/(b.z-a.z))

        for stripe in [0, 1]:
            for half in [0, 1]:
                for j in range(7):
                    row = 9.0 - .5*(j+6*half)
                    for edge in range(2):
                        i = upper[485+stripe*28+half*14+2*j+edge]
                        z = (.012 if stripe else -.012) - side*(edge-.5)*.010
                        p = border(int(row),z).lerp(border(int(row)+1,z), row%1)
                        p.x += side*.00135
                        local[i] = p
                        if p.y > 0:
                            blends[i] = (1, min(.23, p.y*3.8))
    return blends, joins


def render_seams(obj, joins):
    """Weld only post-deformation elbow boundaries for Cycles.

    This is non-destructive. The source vertices and exported weights stay
    independent, with shared rest-space normals on the coincident loops.
    """
    flag = obj.data.attributes.new('ElbowLink', 'BOOLEAN', 'POINT')
    for a, b in joins:
        flag.data[a].value = flag.data[b].value = True
    name = 'Elbow • Shading continuity'
    tree = bpy.data.node_groups.get(name)
    if not tree:
        tree = bpy.data.node_groups.new(name, 'GeometryNodeTree')
        tree.interface.new_socket(name='Geometry', in_out='INPUT', socket_type='NodeSocketGeometry')
        tree.interface.new_socket(name='Geometry', in_out='OUTPUT', socket_type='NodeSocketGeometry')
        nodes = tree.nodes
        source = nodes.new('NodeGroupInput')
        source.location = (-500,150)
        mask = nodes.new('GeometryNodeInputNamedAttribute')
        mask.location = (-500,-80)
        mask.data_type = 'BOOLEAN'
        mask.inputs['Name'].default_value = 'ElbowLink'
        join = nodes.new('GeometryNodeMergeByDistance')
        join.location = (-240,150)
        join.inputs['Distance'].default_value = .000003
        result = nodes.new('NodeGroupOutput')
        result.location = (20,150)
        tree.links.new(source.outputs['Geometry'], join.inputs['Geometry'])
        tree.links.new(mask.outputs['Attribute'], join.inputs['Selection'])
        tree.links.new(join.outputs['Geometry'], result.inputs['Geometry'])
    obj.modifiers.new('Elbow continuity', 'NODES').node_group = tree
