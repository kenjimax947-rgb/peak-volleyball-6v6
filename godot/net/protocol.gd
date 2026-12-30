extends RefCounted
## Small, explicit allowlists for text messages. No Variant/object decoding or
## remote method calls. Input is intent only, with no position or score fields.
const Court=preload("res://net/court.gd")
const Frame=preload("res://net/frame.gd")
const PROTOCOL:=2702
const MAX_LEVEL:=99999
const GOALS:=[5,11,25]

static func number(v:Variant,a:float,b:float)->bool:
    return (v is float or v is int) and is_finite(float(v)) and v>=a and v<=b

static func integer(v:Variant,a:int,b:int)->bool:
    return number(v,a,b) and float(v)==floorf(float(v))

static func clean(v:Variant,max_chars:=10)->String:
    if not v is String:return ""
    var result:=""
    for ch in v:
        var code:int=ch.unicode_at(0)
        if code<32 or (code>126 and code<160) or code in [0x2028,0x2029,0xfeff] or (code>=0x200b and code<=0x200f) or (code>=0x202a and code<=0x202e) or (code>=0x2066 and code<=0x2069):continue
        result+=ch
        if result.length()>=max_chars:break
    return result.strip_edges()

static func pin_ok(s:Variant)->bool:
    if not s is String:return false
    if s.is_empty():return true
    if s.length()!=4:return false
    for ch in s:
        if not ch in "0123456789":return false
    return true

static func decode(blob:PackedByteArray)->Dictionary:
    if blob.size()<8 or blob.size()>4608 or blob[0]!=123 or blob[-1]!=125:return {}
    var s:=blob.get_string_from_utf8()
    if s.to_utf8_buffer()!=blob:return {}
    var p:=JSON.new()
    if p.parse(s)!=OK or not p.data is Dictionary or not p.data.get("k") is String:return {}
    return p.data

static func encode(body:Dictionary)->PackedByteArray:
    return JSON.stringify(body,"",false).to_utf8_buffer()

static func command(v:Dictionary,number_id:int)->Dictionary:
    if not integer(v.get("uid"),0,11) or not integer(v.get("r"),number_id,number_id) or not integer(v.get("seq"),1,2000000000) or not integer(v.get("rally"),1,65535):return {}
    if not integer(v.get("aim"),0,2000000000) or not integer(v.get("arg"),0,11) or not v.get("sprint") is bool:return {}
    if not v.get("act") is String or (v.act!="" and v.act not in Court.ACTIONS):return {}
    if (v.act=="route" and v.arg>5) or (v.act=="assist" and v.arg>2):return {}
    if not number(v.get("x"),-1.,1.) or not number(v.get("z"),-1.,1.):return {}
    if not number(v.get("pitch"),-.581,.391) or not number(v.get("yaw"),-3.142,3.142):return {}
    return {"uid":int(v.uid),"seq":int(v.seq),"rally":int(v.rally),"aim":int(v.aim),"arg":int(v.arg),"act":v.act,"sprint":v.sprint,
        "x":float(v.x),"z":float(v.z),"pitch":float(v.pitch),"yaw":float(v.yaw)}

static func room(n)->Dictionary:
    var rows:=[]
    for id in n.members:
        var m:Dictionary=n.members[id]
        rows.append([id,m.slot,m.name,m.ready,m.ping])
    return {"k":"room","v":PROTOCOL,"list":rows,"goal":n.goal,"levels":n.levels,"locked":n.locked,
        "r":n.round_id,"page":n.page,"score":n.score,"rev":n.revision}

static func roster(d:Dictionary,me:int)->Dictionary:
    if not integer(d.get("v"),PROTOCOL,PROTOCOL) or not d.get("list") is Array or d.list.size()>12:return {}
    if not integer(d.get("r"),0,65535) or not integer(d.get("rev"),0,2000000000) or d.get("page") not in ["room","play","end"]:return {}
    if not d.get("locked") is bool or not integer(d.get("goal"),5,25) or int(d.goal) not in GOALS:return {}
    if not d.get("levels") is Array or d.levels.size()!=2 or not d.get("score") is Array or d.score.size()!=2:return {}
    for i in 2:
        if not integer(d.levels[i],0,MAX_LEVEL) or not integer(d.score[i],0,65535):return {}
    var out:={}
    var slots:={}
    for row in d.list:
        if not row is Array or row.size()!=5 or not integer(row[0],1,65535) or not integer(row[1],0,11):return {}
        if not row[3] is bool or not integer(row[4],-1,60000) or out.has(int(row[0])) or slots.has(int(row[1])):return {}
        var name:=clean(row[2])
        if name.is_empty():return {}
        slots[int(row[1])]=true
        out[int(row[0])]={"name":name,"slot":int(row[1]),"ready":row[3],"ping":int(row[4])}
    return out if out.has(me) and out.has(1) else {}

static func triple(v:Vector3)->Array:
    return [snappedf(v.x,.001),snappedf(v.y,.001),snappedf(v.z,.001)] if v.is_finite() else [0,0,0]

static func vec_ok(a:Variant)->bool:
    return a is Array and a.size()==3 and number(a[0],-250,250) and number(a[1],-250,250) and number(a[2],-250,250)

static func vec(a:Array,side:float)->Vector3:
    return Vector3(a[0]*side,a[1],a[2]*side)

static func cue(c,e:Dictionary)->Dictionary:
    var d:={"k":"cue","r":c.round_no,"rally":c.rally_no,"tag":e.tag}
    match e.tag:
        "touch":
            d.merge({"id":e.id,"move":e.move,"at":triple(e.at),"v":triple(e.v),"in":triple(e.incoming),
                "q":e.q,"lift":e.get("lift",.0),"take":e.get("take",""),"timing":e.get("timing",""),"stroke":c.athletes[e.id].stroke_result})
        "point":
            d.merge({"winner":c.winner,"reason":c.outcome,"speed":triple(c.floor_incoming)})
        "play_call":d.merge({"route":e.route,"setter":e.setter})
        "net","bounce":pass
        _:return {}
    return d

static func apply_cue(g,n,d:Dictionary)->void:
    if not integer(d.get("r"),n.round_id,n.round_id) or not integer(d.get("rally"),n.mirror.rally,n.mirror.rally) or not d.get("tag") is String:return
    var side:float=n.mirror.side
    var event:={"tag":d.tag}
    match d.tag:
        "touch":
            if not integer(d.get("id"),0,11) or d.get("move") not in Frame.MOVES or d.move=="":return
            if not vec_ok(d.get("at")) or not vec_ok(d.get("v")) or not vec_ok(d.get("in")):return
            if not number(d.get("q"),-2,3) or not number(d.get("lift"),0,35):return
            var id:=int(d.id)
            event.merge({"id":id,"move":d.move,"at":vec(d.at,side),"v":vec(d.v,side),"incoming":vec(d["in"],side),
                "q":float(d.q),"lift":float(d.lift),"take":clean(d.get("take")),"timing":clean(d.get("timing"),20)})
            g.athletes[id].stroke_result=clean(d.get("stroke"),20)
            g._controlled_at_contact=g.active
            n.contacts+=1
            if id==g.active:n.mine+=1
        "point":
            if not integer(d.get("winner"),0,1) or not vec_ok(d.get("speed")):return
            g.outcome=clean(d.get("reason"),20)
            event.winner=int(d.winner)
            g.floor_incoming=vec(d.speed,side)
        "play_call":
            if not integer(d.get("route"),1,5) or not integer(d.get("setter"),0,11):return
            if g.sound_on and g.athletes[int(d.setter)].team==g.human.team:g.calls.call_route(int(d.route))
            return
        "net","bounce":pass
        _:return
    # Never pass a remotely supplied "end" to solo rewards or campaign saves.
    g.events.append(event)
    g._consume()
