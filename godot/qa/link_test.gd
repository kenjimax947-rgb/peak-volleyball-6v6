extends SceneTree
## Loopback only; no external discovery traffic or profile writes.
const Link=preload("res://net/link.gd")
var failures:=0

func check(condition:bool,msg:String)->void:
    if not condition:
        failures+=1
        print("FAIL ",msg)

func _initialize()->void:
    var host=Link.new()
    var clients:=[]
    var port:=37163
    var result:=host.start_host(port,true)
    if result!=OK:
        print("test bind failed ",result)
        quit(2)
        return
    var assigned:={}
    for i in 11:
        var c=Link.new()
        clients.append(c)
        check(c.join_host("127.0.0.1:"+str(port),27860)==OK,"join "+str(i))
    var frame:=PackedByteArray()
    frame.resize(Link.MAX_FRAME)
    frame.fill(41)
    var ready:={}
    var received:={}
    var welcome:={}
    var limit:=Time.get_ticks_msec()+3000
    while Time.get_ticks_msec()<limit:
        for ev in host.poll():
            if ev.type=="connect":
                assigned[ev.id]=true
                host.send(ev.id,PackedByteArray([5,7,1]))
            elif ev.type=="packet":
                check(ev.data.size()==Link.MAX_INPUT and ev.data[0]==ev.id,"client data")
                ready[ev.id]=true
                host.send(ev.id,frame,false)
        for c in clients:
            for ev in c.poll():
                check(ev.id==1,"server traffic only")
                if ev.type=="connect":
                    check(c.own_id>=2,"membership assigned")
                    var msg:=PackedByteArray()
                    msg.resize(Link.MAX_INPUT)
                    msg.fill(c.own_id)
                    c.send(1,msg)
                    msg.append(0)
                    c.send(1,msg)
                elif ev.type=="packet":
                    if ev.data.size()==3:welcome[c.own_id]=true
                    elif ev.data==frame:received[c.own_id]=true
                    else:check(false,"unexpected frame")
        if received.size()==11:break
        OS.delay_msec(1)
    print("Connections ",assigned.size()," ordered ",welcome.size()," commands ",ready.size()," snapshots ",received.size())
    check(assigned.size()==11 and welcome.size()==11 and ready.size()==11 and received.size()==11,"11 guests and loopback traffic")
    if received.size()==11:
        print("Ping ",host.ping(clients[0].own_id)," ",clients[0].ping(1))
        var last=clients.pop_back()
        var target:int=last.own_id
        host.send(target,PackedByteArray([99]))
        host.kick(target)
        var rejected:=false
        var disconnected:=false
        limit=Time.get_ticks_msec()+1800
        while Time.get_ticks_msec()<limit and not disconnected:
            host.poll()
            for ev in last.poll():
                if ev.type=="packet":rejected=ev.data==PackedByteArray([99])
                if ev.type=="disconnect":disconnected=true
            OS.delay_msec(1)
        check(disconnected and rejected,"kick message and disconnect")
        check(last.join_host("127.0.0.1",port)==OK,"retry")
        limit=Time.get_ticks_msec()+1800
        while Time.get_ticks_msec()<limit and last.own_id==0:
            host.poll()
            last.poll()
            OS.delay_msec(1)
        check(last.own_id>target,"new peer identity")
        var replacement:int=last.own_id
        last.close()
        var gone:=false
        limit=Time.get_ticks_msec()+1600
        while Time.get_ticks_msec()<limit and not gone:
            for ev in host.poll():
                if ev.type=="disconnect" and ev.id==replacement:gone=true
            OS.delay_msec(1)
        check(gone,"host detects departing guest")
        host.send(0,PackedByteArray([91]))
        var seen:={}
        limit=Time.get_ticks_msec()+1300
        while Time.get_ticks_msec()<limit and seen.size()<clients.size():
            host.poll()
            for c in clients:
                for ev in c.poll():
                    if ev.type=="packet" and ev.data==PackedByteArray([91]):seen[c.own_id]=true
            OS.delay_msec(1)
        check(seen.size()==clients.size(),"broadcast to all remaining clients")
        host.close()
        var drops:=0
        limit=Time.get_ticks_msec()+1500
        while Time.get_ticks_msec()<limit and drops<clients.size():
            for c in clients:
                for ev in c.poll():
                    if ev.type=="disconnect":drops+=1
            OS.delay_msec(1)
        check(drops==clients.size(),"all clients detect host exit")
    for c in clients:c.close()
    host.close()
    host.close()
    check(host.start_host(port,true)==OK,"release bind")
    var parser=Link.new()
    var beacon:=host._beacon("农林测试场",7,false,true)
    parser._receive_beacon("127.0.0.1",beacon,0)
    parser._receive_beacon("127.0.0.1",host._beacon("农林测试场",8,true,false),200)
    check(parser.rooms.size()==1 and parser.rooms[0].count==8 and parser.rooms[0].playing and not parser.rooms[0].locked and parser.rooms[0].port==port,"dedup + state")
    parser._rx=PacketPeerUDP.new()
    check(parser._rx.bind(0,"127.0.0.1")==OK,"discovery test endpoint")
    parser._listen(7000)
    check(parser.rooms.is_empty(),"stale rooms expire")
    parser._discover=true
    host._tx=PacketPeerUDP.new()
    check(host._tx.bind(0,"127.0.0.1")==OK,"beacon loopback")
    check(host._tx.set_dest_address("127.0.0.1",parser._rx.get_local_port())==OK,"discovery target")
    host.advertise("农林测试场",2,false,true)
    limit=Time.get_ticks_msec()+500
    while Time.get_ticks_msec()<limit and parser.rooms.is_empty():
        parser.poll()
        OS.delay_msec(1)
    check(parser.rooms.size()==1 and parser.rooms[0].address=="127.0.0.1" and parser.rooms[0].label=="农林测试场" and parser.rooms[0].locked,"UDP discovery, no external traffic")
    parser.set_discovery(false)
    check(parser.rooms.is_empty() and parser._rx==null,"discovery stopped")
    check(parser.join_host("255.255.255.255",port)==ERR_INVALID_PARAMETER and parser.join_host("localhost:0",port)==ERR_INVALID_PARAMETER,"reject invalid addresses")
    host.close()
    check(parser.join_host("127.0.0.1",port)==OK,"join offline host")
    parser._deadline=Time.get_ticks_msec()
    var timeout:=parser.poll()
    check(timeout.size()==1 and timeout[0].type=="failed" and parser.own_id==0 and parser._net==null,"timeout cleanup")
    parser.close()
    print("Link failures: ",failures)
    quit(1 if failures else 0)
