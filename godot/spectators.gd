extends RefCounted
## A compact library of seated figures. One indexed mesh per pose, shared
## by all four stands. Local +Z faces the court. Units are metres.
const COUNT = 6
const SHIRTS = [
    Color("cedeeb"),Color("3d678d"),Color("77b5b6"),Color("394566"),
    Color("b85b55"),Color("cec5b0"),Color("2f669f"),Color("5999bc"),
    Color("264164"),Color("899cb5"),Color("7692a9"),Color("ac825c")]
const SKIN = [Color("cd9273"),Color("e5b998"),Color("b67e63"),Color("d6a487"),Color("956151"),Color("d69672")]
const HAIR = [Color("28202a"),Color("472f2b"),Color("22212c"),Color("68504b"),Color("2e2529"),Color("262637")]
const JEANS = Color("283750")
const TEE = Color.WHITE

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _ids := PackedInt32Array()
var _shoulders := PackedFloat32Array()
var _elbows := PackedFloat32Array()
var _wrists := PackedFloat32Array()

static func material() -> ShaderMaterial:
    var program := Shader.new()
    program.code = """
shader_type spatial;
render_mode specular_disabled;
uniform float reaction_time = 10.;
uniform float reaction_power = 0.;
uniform float team = 0.;

// Shortest arc between two unit directions. Rotate the sleeve with the
// humerus and the palm with the forearm, including the lighting normals.
vec3 swing(vec3 v, vec3 a, vec3 b) {
    vec3 axis = cross(a,b);
    return v + cross(axis, v + cross(axis,v)/max(.001,1.+dot(a,b)));
}

void vertex() {
    float phase = float(INSTANCE_ID)*2.39996 + INSTANCE_CUSTOM.b*7.0;
    float pulse = 0.;
    // The last channel is the seat light level. Table officials use 1.
    if (reaction_power > .0 && reaction_time < 2.4 && INSTANCE_CUSTOM.a < .95) {
        vec3 seat = MODEL_MATRIX[3].xyz;
        float seed = dot(seat, vec3(11.91,31.62,17.67)) + phase;
        vec3 pick = fract(sin(seed*vec3(.71,1.41,2.33))*4375.31);
        float point = step(.65, reaction_power);
        // Bays at both ends follow the order on their own scoreboard.
        float section = step(0.,seat.x*(seat.z>16.8 ? -1. : 1.));
        float local = 1.-abs(team-section);
        float delay = .04 + (.18+.19*point)*pick.x;
        float stop = mix(1.15,2.4,point) - (.16+.37*point)*pick.y;
        float amount = smoothstep(delay,delay+.23+.14*pick.y,reaction_time)
                     * (1.-smoothstep(stop-.29-.17*point,stop,reaction_time));
        pulse = amount*reaction_power;
        if (pick.z < .27+.32*local+point*(.40-.04*local) && amount > .0) {
            float beat = (reaction_time-delay)*(13.+8.*pick.x) + seed;
            if (abs(UV.y)>.5) {
                float side = sign(UV.y);
                bool forearm = abs(UV.y)>1.5;
                vec3 shoulder = CUSTOM0.xyz;
                vec3 elbow = CUSTOM1.xyz;
                vec3 wrist = CUSTOM2.xyz;
                vec3 arm = elbow-shoulder;
                vec3 lower = wrist-elbow;
                // Some fans applaud at chest height, others pump a fist
                // or reach overhead with a slight side-to-side wave.
                bool salute = pick.z < (.08+.13*local)+(.13+.35*local)*point;
                float lift = amount;
                if (salute && pick.y < .32 && side*sign(pick.x-.5)<0.) lift *= .23;
                float arc = 4.*lift*(1.-lift);
                float wave = sin(.57*beat+side*.47);
                vec3 goal = salute ? vec3(side*.24,.86+.13*wave,.41+.24*wave)
                                   : vec3(side*.09,-.45,.89);
                vec3 up = normalize(mix(normalize(arm),normalize(goal),lift)
                                    + arc*vec3(.12*side,0.,.52));
                vec3 joint = shoulder + length(arm)*up;
                vec3 axis = normalize(arm);
                vec3 pivot = shoulder;
                vec3 target = shoulder;
                vec3 dir = up;
                if (forearm) {
                    // Aim the tips of both palms at the same centre line,
                    // accounting for different forearm lengths in each pose.
                    float spread = .023 + .076*(1.+cos(beat));
                    float dx = clamp((side*spread-joint.x)/(length(lower)+.084),-.92,.92);
                    vec3 clap = vec3(dx,normalize(vec2(.88,.47))*sqrt(1.-dx*dx));
                    vec3 reach = vec3(.24*wave-.12*side,1.,.08+.18*pick.x);
                    axis = normalize(lower);
                    dir = normalize(mix(axis,normalize(salute ? reach : clap),lift)
                                    + arc*vec3(.27*side,0.,.49));
                    pivot = elbow;
                    target = joint;
                }
                VERTEX = target + swing(VERTEX-pivot,axis,dir);
                NORMAL = swing(NORMAL,axis,dir);
            }
            float torso = abs(UV.y)>.5 ? 1. : smoothstep(.10,.50,VERTEX.y);
            VERTEX.y += amount*torso*(.028+.025*point+.017*sin(.65*beat));
            VERTEX.z -= amount*torso*.035;
        }
    }
    float f = sin(phase + TIME*(1.32 + 0.37*INSTANCE_CUSTOM.r));
    float upper = smoothstep(0.20,0.69,VERTEX.y);
    VERTEX.y += f*0.004*upper;
    VERTEX.z += sin(TIME*0.74+phase)*0.014*upper;
    VERTEX.x += sin(TIME*1.01+phase*4.0)*0.012*upper*upper;
    vec3 jersey = INSTANCE_CUSTOM.rgb;
    float light = INSTANCE_CUSTOM.a;
    // Preserve the skin and shirt contrast on GL drivers which do not
    // pass the extra instance data through to the vertex stage.
    if (light < .1) {
        jersey = mix(vec3(.17,.32,.49),vec3(.85,.79,.73),.5+.5*cos(phase));
        light = clamp(.83-.11*MODEL_MATRIX[3].y,.4,.73);
    }
    // Surround the players with a much quieter value range. The front rows
    // catch more spill from the court; aisles break up the pools of light.
    vec3 pos = MODEL_MATRIX[3].xyz;
    float aisle = abs(pos.x)-13.4 > abs(pos.z)-16.8 ? pos.z : pos.x;
    float pool = .5+.5*cos(aisle*1.1968);
    float seat_light = light*(.70+.17*pool+.082*sin(phase));
    float shadow = .61+.39*smoothstep(-.12,.52,VERTEX.y);
    float value = dot(jersey,vec3(.299,.587,.114));
    vec3 fabric = mix(jersey,vec3(value),.23);
    vec3 pigment = COLOR.rgb*mix(vec3(1.),fabric,UV.x);
    float staff = step(.95,light);
    COLOR.rgb = mix(vec3(.049,.099,.167),pigment,
                    mix(seat_light*shadow,.80,staff));
    vec3 bounce = mix(vec3(.032,.091,.17),vec3(.17,.051,.036),team);
    COLOR.rgb += bounce*pulse*max(.1,NORMAL.z)*shadow;
}
void fragment() {
    ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
    ROUGHNESS = .94;
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = program
    return mat

# Ring profiles use (height, half width, depth, front offset). Vertex
# normals include the tapered slope so shoulders catch the roof lighting.
func _loft(t:Transform3D, rings:Array, sides:int, paint:Color, cloth:bool=false, caps:bool=true) -> void:
    var first := _v.size()
    for j in rings.size():
        var p:Vector4 = rings[j]
        var d:Vector4 = rings[mini(j+1,rings.size()-1)]-rings[maxi(j-1,0)]
        for k in sides:
            var a := TAU*k/sides
            var x := sin(a)
            var z := cos(a)
            var normal := Vector3(x/p.y,0.,z/p.z)
            normal.y = -(normal.x*x*d.y+normal.z*(z*d.z+d.w))/maxf(.0001,d.x)
            _v.append(t*Vector3(p.y*x,p.x,p.w+p.z*z))
            _n.append(t.basis*normal.normalized())
            var shade := .76+.24*smoothstep(0.,.63,float(j)/(rings.size()-1))
            var col := paint*shade
            col.a=1.
            _c.append(col)
            _uv.append(Vector2(1. if cloth else 0.,0.))
            if j==0:continue
            var u := first+(j-1)*sides+k
            var b := first+(j-1)*sides+((k+1)%sides)
            _ids.append_array(PackedInt32Array([u,u+sides,b,b,u+sides,b+sides]))
    if not caps:return
    var top:=first+(rings.size()-1)*sides
    for k in range(1,sides-1):
        _ids.append_array(PackedInt32Array([first,first+k,first+k+1,top,top+k+1,top+k]))

func _limb(a:Vector3,b:Vector3,r:float,end:float,col:Color,cloth:bool=false, caps:bool=true) -> void:
    var v:=b-a
    var basis:=Basis(Quaternion(Vector3.UP,v.normalized()))
    # Keep the rounded shoulder profile. Narrower forms are under two
    # pixels across at match distance and only need a single tapered span.
    var rings:=[Vector4(-.38*r,r,r,0),Vector4(v.length()+.18*end,end,end,0)]
    if cloth:
        rings.push_front(Vector4(-.7*r,.52*r,.52*r,0))
    _loft(Transform3D(basis,a),rings,3 if r<.025 else 5,col,cloth,caps)

func _portrait(head:Transform3D,idx:int) -> void:
    var skin:Color=SKIN[idx]
    var hair:Color=HAIR[idx]
    _loft(head,[
        Vector4(-.119,.034,.041,.035),Vector4(-.081,.064,.078,.016),
        Vector4(-.022,.081,.101,.004),Vector4(.043,.083,.103,0),
        Vector4(.089,.071,.077,0)],8,skin,false,false)
    var extra:float=[.0,.012,.023,.004,.0,.014][idx]
    _loft(head,[
        Vector4(.034,.086,.105,-.004),Vector4(.075,.096,.118,-.014),
        Vector4(.110+extra,.073,.085,-.021),Vector4(.126+extra,.037,.045,-.022)],8,hair)
    var long_hair:=idx in [1,3]
    _loft(head,[
        Vector4(-.249 if long_hair else -.079,.09 if long_hair else .062,.055,-.07),
        Vector4(.019,.092,.073,-.05),Vector4(.069,.092,.08,-.042)],6,hair)
    # Distant eyes and nose read as a shadow under the brow, not bright dots.
    for side:float in [-1.,1.]:
        _limb(head*Vector3(side*.081,-.043,0),head*Vector3(side*.081,.001,.008),.015,.016,skin)
        _limb(head*Vector3(side*.017,.005,.104),head*Vector3(side*.052,.011,.088),.009,.006,skin.darkened(.76))
    _limb(head*Vector3(0,-.039,.106),head*Vector3(0,.011,.093),.014,.008,skin.lightened(.06))
    _limb(head*Vector3(-.018,-.067,.097),head*Vector3(.018,-.067,.097),.004,.004,skin.darkened(.33))
    if idx==5:
        _loft(head,[Vector4(.038,.097,.114,-.009),Vector4(.09,.094,.113,-.012),
            Vector4(.126,.075,.093,-.016),Vector4(.148,.034,.044,-.02)],8,Color("234769"))
        _loft(head,[Vector4(.036,.092,.074,.088),Vector4(.047,.088,.074,.086)],8,Color("6591ab"))
    elif idx in [1,3]:
        var sign_x:=1. if idx==1 else -1.
        _limb(head*Vector3(-sign_x*.047,.083,.058),head*Vector3(sign_x*.069,.031,.062),.034,.023,hair)
        _limb(head*Vector3(sign_x*.077,.044,.012),head*Vector3(sign_x*.092,-.144,.034),.033,.019,hair)

func build(idx:int) -> ArrayMesh:
    var skin:Color=SKIN[idx]
    var forward:float=[.058,.013,.123,.074,.01,.142][idx]
    var tilt:float=[-.052,.041,.021,.048,-.024,-.029][idx]
    var chest:=Transform3D(Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,forward*1.85),Vector3(0,.04,.024))
    _loft(chest,[
        Vector4(.008,.163,.118,.018),Vector4(.106,.181,.121,.008),
        Vector4(.242,.159,.114,.0),Vector4(.405,.191,.131,.007),
        Vector4(.463,.196,.108,-.003),Vector4(.510,.160,.085,.0),
        Vector4(.552,.078,.077,0)],8,TEE,true,false)
    _loft(chest,[Vector4(.538,.097,.082,0),Vector4(.556,.073,.072,0)],6,Color("36435c"),false,false)
    if idx in [0,2,5]:
        for side:float in [-1.,1.]:
            _limb(chest*Vector3(side*.116,.446,.098),chest*Vector3(0,.383,.144),.014,.014,Color("edf5fb"))
    var neck:=chest*Vector3(0,.56,.008)
    var center:=neck+Vector3(0,.158,.049)
    _limb(neck-Vector3.UP*.027,center,.065,.055,skin.darkened(.18),false,false)
    var yaw:float=[.16,-.17,.055,-.31,.31,-.08][idx]
    _portrait(Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,forward-.036),center),idx)
    for s:float in [-1.,1.]:
        var knee:=Vector3(s*(.125+.008*idx),.087,.396)
        var ankle:=Vector3(s*.136,-.338,.368)
        _limb(Vector3(s*.089,.087,0),knee,.094,.074,JEANS,false,false)
        _limb(knee,ankle,.076,.048,JEANS,false,false)
        _limb(ankle+Vector3(0,-.021,-.033),ankle+Vector3(.025*s,-.04,.125),.055,.046,Color("8190a4"))
        var shoulder:=chest*Vector3(s*.183,.467,0)
        var elbow:=chest*Vector3(s*.224,.19,.091)
        var hand:=knee+Vector3(-s*.035,.099,.008)
        if idx in [0,4]:
            elbow=chest*Vector3(s*.198,.223,.185)
            hand=chest*Vector3(s*.041,.437,.297)
        elif idx==1:
            hand=chest*Vector3(-s*.081,.264+s*.035,.165)
        elif idx==2:
            hand=chest*Vector3(s*.151,.35,.31)
        elif idx==3:
            hand=chest*Vector3(s*.046,.146,.291)
        elif idx==5 and s>0.:
            elbow=chest*Vector3(s*.165,.221,.22)
            hand=center+Vector3(.04,-.102,.082)
        var start := _v.size()
        _limb(shoulder,elbow,.068,.048,skin,false,false)
        _limb(shoulder,shoulder.lerp(elbow,.61),.077,.067,TEE,true)
        var hinge := _v.size()
        _limb(elbow,hand,.049,.032,skin,false,false)
        var axis_hand:=(hand-elbow).normalized()
        _limb(hand,hand+axis_hand*.087,.043,.034,skin)
        _limb(hand+axis_hand*.027,hand+axis_hand*.066+Vector3(-s*.03,.008,.012),.023,.018,skin)
        if idx==2:
            # One pose carries inflatable cheering sticks. They follow the
            # same elbow pivot as the hand without another draw call.
            _limb(hand+axis_hand*.071,hand+axis_hand*.283,.031,.038,TEE,true)
            _limb(hand+axis_hand*.235,hand+axis_hand*.258,.039,.039,Color("f7f3d2"))
            _limb(hand+axis_hand*.095,hand+axis_hand*.118,.036,.036,Color("f7f3d2"))
        # Bind data is shared by every instance of this pose. UV.y marks
        # the side and joint, leaving UV.x for shirt colour as before.
        _shoulders.resize(3*_v.size())
        _elbows.resize(3*_v.size())
        _wrists.resize(3*_v.size())
        for i in range(start,_v.size()):
            _uv[i].y = s if i<hinge else 2.*s
            for axis in 3:
                _shoulders[i*3+axis] = shoulder[axis]
                _elbows[i*3+axis] = elbow[axis]
                _wrists[i*3+axis] = hand[axis]
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=_v
    arrays[Mesh.ARRAY_NORMAL]=_n
    arrays[Mesh.ARRAY_TEX_UV]=_uv
    arrays[Mesh.ARRAY_COLOR]=_c
    arrays[Mesh.ARRAY_INDEX]=_ids
    var mesh:=ArrayMesh.new()
    arrays[Mesh.ARRAY_CUSTOM0] = _shoulders
    arrays[Mesh.ARRAY_CUSTOM1] = _elbows
    arrays[Mesh.ARRAY_CUSTOM2] = _wrists
    var flags := 0
    for shift in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT,Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT,Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT]:
        flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << shift
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
    mesh.custom_aabb = mesh.get_aabb().expand(Vector3(-.48,1.42,.72)).expand(Vector3(.48,1.42,.72))
    return mesh
