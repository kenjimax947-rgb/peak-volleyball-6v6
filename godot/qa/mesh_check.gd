extends SceneTree
const Avatar=preload("res://avatar.gd")
func _initialize() -> void:
    for i in 26:
        var a=Avatar.new()
        root.add_child(a)
        a.build(i,true)
        a.sample("spike",.0)
        a.sync_mesh(.0)
        var mesh=a.player_mesh.mesh
        var v=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        print(i," mesh ",v.size()," bones ",a.rig.get_bone_count()," wrist ",a.joints[8].origin)
        assert(v.size()>38000 and v.size()<42500 and a.joints[8].origin.y>1.95)
        var data=mesh.surface_get_arrays(0)
        var coverage:PackedByteArray=data[Mesh.ARRAY_CUSTOM0]
        assert(coverage.size()==v.size()*8)
        var textured:=0
        var parts=data[Mesh.ARRAY_TEX_UV2]
        var weights=data[Mesh.ARRAY_WEIGHTS]
        var hands:=[0,0]
        var last_key:=0
        assert(Avatar.hand_rows.size()==26 and Avatar.hand_table.get_size()==Vector2(1446,56))
        assert(a.uniform.get_shader_parameter("grip_row")==Avatar.hand_rows[i])
        var weighted:=0
        var face:=0
        var shoes:=0
        var pads:=0
        var sleeve_balance:=0.
        var pigments=data[Mesh.ARRAY_COLOR]
        for j in v.size():
            if absf(parts[j].x-2.)<.1:sleeve_balance+=pigments[j].b-pigments[j].r
            if absf(parts[j].x+1.)<.1:
                face+=1
                if coverage.decode_half(j*8+4)>.7:textured+=1
            if absf(parts[j].x-4.)<.1:shoes+=1
            if absf(parts[j].x-5.)<.1:pads+=1
            if parts[j].y in [5.,8.]:
                last_key+=1
                assert(coverage.decode_half(j*8+6)==last_key)
            if is_equal_approx(parts[j].y,5.):hands[0]+=1
            if is_equal_approx(parts[j].y,8.):hands[1]+=1
            if weights[j*4+1]>.001:weighted+=1
            var total:float=weights[j*4]+weights[j*4+1]+weights[j*4+2]+weights[j*4+3]
            assert(v[j].is_finite() and absf(total-1.)<.001)
        assert(last_key==1446 and hands.min()>=700 and weighted>2000 and a.rig.get_bone_count()==15)
        assert(face>=11000 and textured>500 and shoes>=1400 and pads>=1400)
        if i not in [12,13]:
            assert(sleeve_balance>100. if i<6 or i in range(14,20) else sleeve_balance< -100.)
        a.free()
    quit()
