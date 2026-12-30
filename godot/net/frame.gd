extends RefCounted
## One compact, self-contained picture of the authoritative court. No object
## deserialization. A lost picture never prevents later pictures being applied.
const SIGN:=0x92
const VERSION:=1
const HEADER:=72
const STRIDE:=42
const TOTAL:=16+2*(HEADER+12*STRIDE)
const PHASES=["ready","toss","live","dead","end"]
const MOVES=["","serve","dig","dive","set","spike","tip","block","body"]
const STYLES=["","power","cut","float","tip","alt","main"]
const NO:=Vector3(0,-20,0)

static func code(table:Array,v:String)->int:
    return maxi(0,table.find(v))

static func _put(out:PackedByteArray,at:int,values:Array)->void:
    var cursor:=16+2*at
    for value in values:
        out.encode_half(cursor,clampf(float(value),-2000.,2000.) if is_finite(float(value)) else .0)
        cursor+=2

static func _vec(out:PackedByteArray,at:int,v:Vector3)->void:
    if not v.is_finite():v=NO
    _put(out,at,[v.x,v.y,v.z])

static func pack(c)->PackedByteArray:
    var out:=PackedByteArray()
    out.resize(TOTAL)
    out[0]=SIGN
    out[1]=VERSION
    out.encode_u16(2,c.round_no)
    out.encode_u32(4,c.local_tick)
    out.encode_float(8,c.clock)
    out.encode_u16(12,c.rally_no)
    out.encode_u16(14,c.ball.flight_id&65535)
    var cpu=c.cpu
    var b=c.ball
    var t=c.tactics
    _put(out,0,[code(PHASES,c.phase),c.phase_time,c.score[0],c.score[1],c.serving_side,c.server,c.countdown,c.charge,
        code(STYLES,c.serve_tech),c.last_touch,code(MOVES,c.last_kind),c.clock-c.last_touch_time,c.touches,c.winner,c.pace_scale,c.touch_total,
        cpu.receiver,code(MOVES,cpu.duty),cpu.arrival-c.clock,cpu.wall_at-c.clock])
    for j in 3:
        var id:int=cpu.wall[j] if j<cpu.wall.size() else -1
        _put(out,20+j,[id])
        _vec(out,23+3*j,cpu.assignments.get(id,Vector3.ZERO))
    _vec(out,32,cpu.stance)
    _vec(out,35,cpu.predicted)
    _vec(out,38,cpu.floor_hit)
    _vec(out,41,c.last_floor)
    _vec(out,44,b.position)
    _vec(out,47,b.linear_velocity)
    _vec(out,50,b.angular_velocity)
    var q:Quaternion=b.quaternion
    _put(out,53,[q.x,q.y,q.z,q.w,b.age,c.last_speed,t.route,t.setter,t.hitter,t.decoy,
        int(t.waiting(c))|int(t.delivery==b.flight_id)<<1|int(c.last_was_net)<<2|int(cpu.prepares_attack)<<3])
    _vec(out,64,t.target)
    _put(out,67,[t.duration,c.asking[0],c.asking[1],t.team,int(c.holding)])
    for p in c.athletes:
        var base:int=HEADER+p.uid*STRIDE
        _vec(out,base,p.position)
        _vec(out,base+3,p.velocity)
        var flags:=int(p.airborne)|int(p.blocking)<<1|int(p.serve_hold)<<2|int(p.serve_jump)<<3|int(p.contact_used)<<4|int(p.swung_this_jump)<<5|int(p.mirror_dive)<<6|int(p.sprinting)<<7
        _put(out,base+6,[p.rotation.y,p.member_id,p.zone,flags,code(MOVES,p.action),code(STYLES,p.move_style),
            p.swing,p.windup,p.prep,p.jump_clock,p.jump_v,p.landing])
        _vec(out,base+18,p.reach)
        _vec(out,base+21,p.set_follow)
        _put(out,base+24,[p.attack._rhythm,p.attack._load_side,p.attack._load_depth,int(p.attack.backswing=="round"),
            p.head_pitch,p.plant_time,p.plant_weight,c.stamina.value(p.member_id)])
        var u=c.owners.get(p.uid)
        if u==null:continue
        var mark:=Vector3.INF
        if c.phase=="live":
            if cpu.receiver==p.uid and cpu.duty=="spike" and cpu.arrival>c.clock-.075:mark=cpu.stance
            elif cpu.prepares_attack and cpu.receiver>=0 and cpu.receiver!=p.uid and c.athletes[cpu.receiver].team==p.team and cpu.routes.feet.has(p.uid):
                mark=cpu.support[p.uid] if t.waiting(c) and t.hitter!=p.uid and cpu.support.has(p.uid) else cpu.routes.spot(p,false)
        var style:String=u.help.strike if u.help.strike!="" else u.help.run_style
        _put(out,base+32,[wrapf(u.yaw-(PI if p.team==1 else .0),-PI,PI),u.pitch,u.help.style,code(STYLES,style),u.route,c.suggested(p.uid),
            mark.x if mark.is_finite() else -100.,mark.z if mark.is_finite() else -100.])
        out.encode_u16(16+2*(base+40),u.peer)
        out.encode_u16(16+2*(base+41),u.aim_revision&65535)
    return out

static func _index(x:float,top:int,low:int=0)->bool:
    return x>=low and x<=top and x==floorf(x)

static func unpack(buf:PackedByteArray,number:int,tick:int)->PackedFloat32Array:
    var empty:=PackedFloat32Array()
    if buf.size()!=TOTAL or buf[0]!=SIGN or buf[1]!=VERSION or buf.decode_u16(2)!=number or buf.decode_u32(4)<=tick:return empty
    var clock:=buf.decode_float(8)
    if not is_finite(clock) or clock<0 or clock>200000 or buf.decode_u16(12)<1:return empty
    var d:=PackedFloat32Array()
    d.resize(HEADER+12*STRIDE)
    for i in d.size():
        if i>=HEADER and (i-HEADER)%STRIDE>=40:
            d[i]=buf.decode_u16(16+i*2)
            continue
        var x:=buf.decode_half(16+2*i)
        if not is_finite(x) or absf(x)>2000.:return empty
        d[i]=x
    if not _index(d[0],4) or not _index(d[4],1) or not _index(d[8],6) or not _index(d[10],8) or not _index(d[17],8):return empty
    if not _index(d[5],11) or not _index(d[13],1,-1) or not _index(d[59],5) or not _index(d[70],1):return empty
    for at in [9,16,20,21,22,60,61,62,68,69]:
        if not _index(d[at],11,-1):return empty
    if d[14]<.2 or d[14]>1.01 or Quaternion(d[53],d[54],d[55],d[56]).length_squared()<.8:return empty
    var peers:={}
    for i in 12:
        var a:=HEADER+i*STRIDE
        if not _index(d[a+7],13) or not _index(d[a+8],6,1) or not _index(d[a+10],7) or not _index(d[a+11],6):return empty
        if not _index(d[a+34],2) or not _index(d[a+35],6) or not _index(d[a+36],5) or not _index(d[a+37],11,-1):return empty
        var peer:=int(d[a+40])
        if peer:
            if peers.has(peer):return empty
            peers[peer]=true
    return d
