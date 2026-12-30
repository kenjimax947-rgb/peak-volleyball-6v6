extends Node3D
## Rendering skin shared by lineup, active athletes and replay.
## Joints are in model space so animation, contact tests and IK agree.
const SHADER = preload("res://fabric.gdshader")
const COMPLEXION = preload("res://assets/complexion.png")
const LABELS = ["Pelvis", "Spine", "Head", "UpperArm.L", "Forearm.L", "Hand.L",
    "UpperArm.R", "Forearm.R", "Hand.R", "Thigh.L", "Shin.L", "Foot.L", "Thigh.R", "Shin.R", "Foot.R"]
const WIDTH = [1.01, 1.024, .977, 1.012, 1.042, .995, 1.01, .964, 1.058, 1.012, 1.042, .995, .967, .967,
    .986, .958, 1.041, 1.026, 1.056, .982, 1.034, .975, 1.047, .987, 1.065, 1.021]
const REFLECT = Transform3D(Vector3.LEFT,Vector3.UP,Vector3.BACK,Vector3.ZERO)
const MIRROR_BONES = [0,1,2,6,7,8,3,4,5,12,13,14,9,10,11]
const BUILD = [1.0, .982, 1.053, 1.015, 1.026, 1., .99, 1., 1.04, .986, 1.014, 1.026, .97, .98]
static var models := {}
static var skins := {}
static var hand_table:ImageTexture
static var hand_rows:PackedByteArray

static func _load_grips()->void:
    # Each pair of rows in the atlas holds displacements and normal changes.
    # Keep the old grip for earlier meshes or an incomplete optional table.
    if hand_table:return
    var path:="res://assets/grip.vbr"
    if not FileAccess.file_exists(path):return
    var f:=FileAccess.open(path,FileAccess.READ)
    if not f or f.get_length()<16:return
    var signature:=f.get_buffer(4).get_string_from_ascii()
    if signature!="HND1":return
    var width:=f.get_32()
    var height:=f.get_32()
    var count:=f.get_32()
    if width!=1446 or height!=56 or count!=WIDTH.size():return
    if f.get_length()!=16+count+width*height*8:return
    var rows:=f.get_buffer(count)
    if rows.size()!=count:return
    for row in rows:
        if row%14!=0 or row+14>height:return
    var data:=f.get_buffer(width*height*8)
    f.close()
    if data.size()!=width*height*8:return
    var img:=Image.create_from_data(width,height,false,Image.FORMAT_RGBAH,data)
    if not img or img.is_empty():return
    hand_table=ImageTexture.create_from_image(img)
    if hand_table:
        hand_rows=rows
        print_verbose("Blender grip atlas loaded: %d x %d, %d athletes"%[width,height,count])

var grip:=.0
static var animation := {}
var rig: Skeleton3D
var uniform := ShaderMaterial.new()
var player_mesh: MeshInstance3D
var id := -1
var fp := false
var joints: Array[Transform3D] = []
var focus_target: Node3D
var preview_target: Node3D
var gaze_mm:=Vector2.ZERO
var last_pose_time:=-1.

static func _mesh(index: int) -> ArrayMesh:
    if models.has(index):
        return models[index]
    var f := FileAccess.open("res://assets/player%02d.vbr" % index, FileAccess.READ)
    var signature:=f.get_buffer(4).get_string_from_ascii()
    assert(signature in ["VBR5","VBR6"])
    var n := f.get_32()
    var num_indices := f.get_32()
    var matrices:=f.get_buffer(15*12*4).to_vector3_array()
    var skin:=Skin.new()
    for j in 15:
        var q:=j*4
        var rest_inv:=Transform3D(Basis(matrices[q],matrices[q+1],matrices[q+2]),matrices[q+3])
        skin.add_bind(j,rest_inv)
    skins[index]=skin
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = f.get_buffer(n*12).to_vector3_array()
    data[Mesh.ARRAY_NORMAL] = f.get_buffer(n*12).to_vector3_array()
    data[Mesh.ARRAY_COLOR] = f.get_buffer(n*16).to_color_array()
    data[Mesh.ARRAY_TEX_UV] = f.get_buffer(n*8).to_vector2_array()
    data[Mesh.ARRAY_TEX_UV2] = f.get_buffer(n*8).to_vector2_array()
    data[Mesh.ARRAY_BONES] = f.get_buffer(n*16).to_int32_array()
    data[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n*16).to_float32_array()
    data[Mesh.ARRAY_INDEX] = f.get_buffer(num_indices*4).to_int32_array()
    var flags:=0
    if signature=="VBR6":
        data[Mesh.ARRAY_CUSTOM0]=f.get_buffer(n*8)
        flags=Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
    assert(f.get_position()==f.get_length())
    f.close()
    var res := ArrayMesh.new()
    res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
    res.custom_aabb = AABB(Vector3(-1.18,-.17,-1.66),Vector3(2.36,3.28,3.21))
    models[index] = res
    return res

static func _load_motion() -> void:
    if not animation.is_empty():
        return
    var f := FileAccess.open("res://assets/motion.vbr",FileAccess.READ)
    var signature:=f.get_buffer(4).get_string_from_ascii()
    assert(signature=="VBM4")
    var blocks := f.get_32()
    for _i in blocks:
        var key := f.get_buffer(8).get_string_from_ascii().strip_edges()
        var frames := []
        var count := f.get_32()
        for _n in count:
            var frame: Array[Transform3D] = []
            var v := f.get_buffer(15*12*4).to_vector3_array()
            for b in 15:
                frame.append(Transform3D(Basis(v[4*b],v[4*b+1],v[4*b+2]),v[4*b+3]))
            var curl := f.get_float()
            frames.append([frame,curl])
        animation[key] = frames
    f.close()

func build(index: int, draw: bool) -> void:
    _load_motion()
    joints.assign(animation.rest[0][0])
    if draw:
        # A lineup, a replay and the standalone rig test share this avatar.
        # Only a live court supplies a ball. Its position never drives a bone.
        var court:=get_parent().get_parent() if get_parent() else null
        if court:focus_target=court.get("ball") as Node3D
        rig=Skeleton3D.new()
        add_child(rig)
        for j in 15:rig.add_bone(LABELS[j])
        player_mesh=MeshInstance3D.new()
        rig.add_child(player_mesh)
        player_mesh.skeleton=NodePath("..")
        uniform.shader=SHADER
        uniform.set_shader_parameter("complexion",COMPLEXION)
        _load_grips()
        if hand_table:uniform.set_shader_parameter("grip_keys",hand_table)
        player_mesh.material_override=uniform
        player_mesh.custom_aabb=AABB(Vector3(-1.3,-.35,-1.8),Vector3(2.6,3.64,3.48))
    select_model(index)

func select_model(index: int) -> void:
    if id==index: return
    id=index
    last_pose_time=-1.
    gaze_mm=Vector2.ZERO
    scale=Vector3(WIDTH[id],1.,1.)
    if player_mesh:
        player_mesh.mesh=_mesh(id)
        player_mesh.skin=skins[id]
        uniform.set_shader_parameter("kit",load("res://assets/kit%02d.png"%id))
        uniform.set_shader_parameter("grip_row",int(hand_rows[id]) if id<hand_rows.size() else -1)

func contact_frame(clip:String)->Array:
    return animation[clip][26][0]

func sample(clip: String, seconds: float, strength: float=1.,mirror:bool=false) -> void:
    grip=sample_into(joints,grip,clip,seconds,strength,mirror)

static func sample_into(pose:Array,curl:float,clip:String,seconds:float,strength:float=1.,mirror:bool=false)->float:
    var frames: Array=animation[clip]
    var t:=clampf(seconds*30.+26.,0.,frames.size()-1.)
    var a:=floori(t)
    var b:=mini(a+1,frames.size()-1)
    var w:=t-a
    var first: Array=frames[a][0]
    var second: Array=frames[b][0]
    for j in 15:
        var k:int=MIRROR_BONES[j] if mirror else j
        var tr: Transform3D=first[k].interpolate_with(second[k],w) if a!=b else first[k]
        if mirror:tr=REFLECT*tr*REFLECT
        pose[j]=pose[j].interpolate_with(tr,strength) if strength<.999 else tr
    return lerpf(curl,lerpf(frames[a][1],frames[b][1],w),strength)

func set_eyes(on: bool) -> void:
    if on==fp: return
    fp=on
    if player_mesh: uniform.set_shader_parameter("visor",on)

func _expression(time:float,exertion:float)->void:
    var skull:=joints[2].orthonormalized()
    var player=get_parent()
    var rest:float=player.relaxed if player is CharacterBody3D and "relaxed" in player else 0.
    var shoulder:=maxf(joints[3].origin.y,joints[6].origin.y)
    var lift:=smoothstep(-.14,.42,maxf(joints[5].origin.y,joints[8].origin.y)-shoulder)
    var load:=clampf(.53*exertion+.54*lift+.16*(1.-rest),.0,1.)
    var t:=time+1.927*id+.43
    var phase:=fposmod(t,3.22+.39*(id%4))
    var blink:=smoothstep(.0,.062,phase)*(1.-smoothstep(.074,.165,phase))
    # Subtle fixations between blinks. Use the ball in skull coordinates,
    # with a bounded excursion and a fade as it passes behind the player.
    var aim:=Vector2(.26*sin(1.44*t)+.24*tanh(6.*sin(2.21*t)),.16*cos(t*2.22)+.07)
    var target:=focus_target
    if is_instance_valid(preview_target) and preview_target.is_visible_in_tree():target=preview_target
    if is_instance_valid(target) and target.is_visible_in_tree() and rest<.99:
        var eye:=Vector3(0,.029,-.088)
        var ray:Vector3=(skull.affine_inverse()*to_local(target.global_position)-eye).normalized()
        var tracking:=Vector2(ray.x*5.8,ray.y*4.25).limit_length(2.46)
        tracking.y=clampf(tracking.y,-1.31,1.63)
        aim=aim.lerp(tracking,smoothstep(-.13,.32,-ray.z)*(1.-rest))
    var dt:=time-last_pose_time
    if last_pose_time<0. or dt<0. or dt>.25:gaze_mm=aim
    else:gaze_mm=gaze_mm.lerp(aim,1.-exp(-24.*dt))
    last_pose_time=time
    var exhale:=.5+.5*sin(3.18*time+id*1.37)
    var smile:=rest*(.65+.20*sin(t*1.45)+.12*cos(id*1.83))*(1.-load)
    uniform.set_shader_parameter("skull",skull.basis)
    uniform.set_shader_parameter("pivot",skull.origin)
    uniform.set_shader_parameter("look_mm",gaze_mm)
    uniform.set_shader_parameter("expression",Vector3(smile,load,(.05+.21*exhale+.46*lift)*load))
    uniform.set_shader_parameter("blink",blink*(1.-smoothstep(.46,.97,lift)))

func sync_mesh(time: float, exertion: float=0.) -> void:
    if not rig or not visible: return
    for j in 15: rig.set_bone_pose(j,joints[j])
    uniform.set_shader_parameter("flex",grip)
    # The elbow relative to its own shoulder is independent of jumping,
    # model height, and the player's camera-space orientation.
    var pull:=Vector2(smoothstep(-.266,.172,joints[4].origin.y-joints[3].origin.y),
        smoothstep(-.266,.172,joints[7].origin.y-joints[6].origin.y))
    uniform.set_shader_parameter("sleeve_load",pull)
    # In a right-handed attack the guide fingers gather into a loose fist
    # as the left elbow pulls down. Neither hand changes on a two-hand play.
    var overhead:=smoothstep(.25,.51,joints[8].origin.y-joints[6].origin.y)
    var tucked:=smoothstep(.16,.45,joints[8].origin.y-joints[5].origin.y)
    uniform.set_shader_parameter("guide",maxf(grip,.64*overhead*tucked))
    uniform.set_shader_parameter("wrist_l",joints[5].basis)
    uniform.set_shader_parameter("wrist_r",joints[8].basis)
    if not fp:_expression(time,exertion)
    uniform.set_shader_parameter("breath",.38*sin(2.78*time+float(id)))
    uniform.set_shader_parameter("ruffle",exertion*sin(17.*time+float(id)))

