extends "res://qa/net_rooms.gd"
## Exercise all 12 seats in one complete ENet match. Each guest decides from
## received frames and can only send its own input. No world-state injection.
var sequences:={}
var flights:={}
var ended:={}
var recorded:={}
var team_hits:=[{},{}]
var traffic:={}
var first:={}
var last:={}

func transmit(link,uid:int,rally:int,act:String)->void:
    if link==null:
        n.action(act)
        return
    var id:int=link.own_id
    var seq:int=sequences.get(id,0)+1
    sequences[id]=seq
    link.send(1,Code.encode({"k":"in","uid":uid,"act":act,"r":1,"rally":rally,"arg":0,"aim":0,"seq":seq,
        "x":0,"z":0,"yaw":0,"pitch":-.129,"sprint":false}))

func respond(link,d:PackedFloat32Array,rally:int,flight:int)->void:
    if d.is_empty() or d[6]>.0:return
    var peer:int=1 if link==null else link.own_id
    var uid:int=first[peer]
    if d[0]==0 and d[5]==uid and d[1]>.48:
        var key:=-1-rally
        if flights.get(peer)==key:return
        flights[peer]=key
        transmit(link,uid,rally,"alt")
        return
    if d[0]!=2 or d[11]<.08 or flights.get(peer)==flight:return
    # One side takes a deliberate receive risk late in a tied match.
    if d[2]>=5 and d[3]>=5 and uid>=6 and d[10]==1:return
    if d[16]==uid:
        var task:String=Frame.MOVES[int(d[17])]
        var move:String={"dig":"main","dive":"dive","set":"alt","spike":"power"}.get(task,"")
        if move=="" or d[18]<-.11:return
        transmit(link,uid,rally,move)
        if move=="main":transmit(link,uid,rally,"release")
        flights[peer]=flight
    elif uid in [int(d[20]),int(d[21]),int(d[22])] and d[19]>.0:
        transmit(link,uid,rally,"block")
        flights[peer]=flight
    elif int(d[63])&1 and d[61]==uid:
        transmit(link,uid,rally,"power")
        flights[peer]=flight

func run()->void:
    await setup()
    tap(KEY_N)
    n=g.online
    n.port=37481
    n.pin="1234"
    n.choose("host")
    for i in 11:add_guest(n.pin)
    await pump(35)
    check(n.members.size()==12 and accepted.size()==11,"all clients joined")
    if n.members.size()!=12:
        n.disconnect_all()
        await done()
        return
    for id in n.members:first[id]=n.members[id].slot
    for link in peers:link.send(1,Code.encode({"k":"ready","on":true,"rev":n.revision}))
    await pump(13)
    n.choose("start")
    check(n.page=="play" and n.owners.size()==12,"match started at capacity")
    var before:=0
    for iteration in 12100:
        await process_frame
        if n.page=="play" and n.mirror.tick>0:
            if n.mirror.tick!=before:
                before=n.mirror.tick
                respond(null,n.mirror.target,n.mirror.rally,g.ball.flight_id)
        for j in peers.size():
            var link=peers[j]
            var id:int=link.own_id
            for ev in link.poll():
                if ev.type!="packet":continue
                var raw:PackedByteArray=ev.data
                if raw[0]==Frame.SIGN:
                    var d:=Frame.unpack(raw,1,last.get(id,-1))
                    if d.is_empty():continue
                    last[id]=raw.decode_u32(4)
                    traffic[id]=int(traffic.get(id,0))+1
                    respond(link,d,raw.decode_u16(12),raw.decode_u16(14))
                else:
                    var info:=Code.decode(raw)
                    if info.get("k")=="room" and info.page=="end":ended[id]=[int(info.score[0]),int(info.score[1])]
                    if info.get("k")=="cue" and info.tag=="touch":
                        recorded[id]=int(recorded.get(id,0))+1
                        if j==0:
                            var team:=int(info.id>=6)
                            team_hits[team][info.move]=int(team_hits[team].get(info.move,0))+1
        if ended.size()==11:break
    check(n.page=="end" and ended.size()==11,"all 11 finish")
    check(maxi(n.score[0],n.score[1])>=5 and absi(n.score[0]-n.score[1])>=2,"proper victory")
    for link in peers:
        var id:int=link.own_id
        check(ended.get(id,[])==n.score and recorded.get(id,0)==n.contacts,"same result and hit events "+str(id))
        check(traffic.get(id,0)>200,"continuous snapshots "+str(id))
        link.close()
    print("FULL ready ",accepted.size()+1," guest results ",ended.size()," score ",n.score," hits ",team_hits," packets ",traffic)
    n.disconnect_all()
    await done()
