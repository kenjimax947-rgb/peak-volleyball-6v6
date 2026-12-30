extends RefCounted
## Manual ENet polling. Peers never route packets directly to one another.
## Channel 0 is ordered/reliable, channel 1 carries replaceable game frames.
const GAME_PORT:=27860
const DISCOVERY_PORT:=27859
const MAX_FRAME:=24*1024
const MAX_INPUT:=1024
const MAX_GUESTS:=11
# One extra handshake lets a full room reply instead of timing out. It never has a seat.
const HANDSHAKES:=MAX_GUESTS+1
const PROTOCOL:=0x27564c59
const WAIT_MS:=6500
const EXPIRE_MS:=4300
const MAX_ROOMS:=32

var own_id:=0
var rooms:Array=[]
var _net:ENetConnection
var _hosting:=false
var _members:={}
var _next_id:=2
var _port:=GAME_PORT
var _deadline:=0
var _discover:=false
var _rx:PacketPeerUDP
var _tx:PacketPeerUDP
var _seen:={}
var _retry_at:=0
var _next_beacon:=0

func start_host(port:int=GAME_PORT,local_only:bool=false)->Error:
    if port<1 or port>65535 or port==DISCOVERY_PORT:return ERR_INVALID_PARAMETER
    close()
    var socket:=ENetConnection.new()
    var result:=socket.create_host_bound("127.0.0.1" if local_only else "0.0.0.0",port,HANDSHAKES,2)
    if result!=OK:return result
    _net=socket
    _hosting=true
    _port=port
    _next_id=2
    own_id=1
    return OK

func join_host(address:String,port:int=GAME_PORT)->Error:
    address=address.strip_edges()
    if address.count(":")==1:
        var suffix:=address.get_slice(":",1)
        if not suffix.is_valid_int() or suffix.length()>5:return ERR_INVALID_PARAMETER
        port=suffix.to_int()
        address=address.get_slice(":",0)
    if address.to_lower()=="localhost":address="127.0.0.1"
    if not _ipv4(address) or port<1 or port>65535 or port==DISCOVERY_PORT:return ERR_INVALID_PARAMETER
    close()
    var socket:=ENetConnection.new()
    var result:=socket.create_host(1,2)
    if result!=OK:return result
    var server:=socket.connect_to_host(address,port,2,PROTOCOL)
    if server==null:
        socket.destroy()
        return ERR_CANT_CONNECT
    _net=socket
    _deadline=Time.get_ticks_msec()+WAIT_MS
    _members[1]=server
    return OK

func close()->void:
    set_discovery(false)
    if _tx!=null:
        _tx.close()
        _tx=null
    _next_beacon=0
    if _net!=null:
        for peer:ENetPacketPeer in _members.values():
            if peer.is_active():peer.peer_disconnect_now()
        _net.destroy()
        _net=null
    _members.clear()
    _hosting=false
    _deadline=0
    own_id=0

func send(id:int,data:PackedByteArray,reliable:bool=true)->void:
    if own_id==0 or data.is_empty() or data.size()>(MAX_FRAME if _hosting else MAX_INPUT):return
    var channel:=0 if reliable else 1
    var flags:=ENetPacketPeer.FLAG_RELIABLE if reliable else ENetPacketPeer.FLAG_UNRELIABLE_FRAGMENT
    if id==0 and _hosting:
        for peer:ENetPacketPeer in _members.values():
            if peer.get_state()==ENetPacketPeer.STATE_CONNECTED:peer.send(channel,data,flags)
    elif _members.has(id):
        var peer:ENetPacketPeer=_members[id]
        if peer.get_state()==ENetPacketPeer.STATE_CONNECTED:peer.send(channel,data,flags)

func kick(id:int)->void:
    if not _hosting or not _members.has(id):return
    var peer:ENetPacketPeer=_members[id]
    _members.erase(id)
    # Let a preceding rejection message arrive before disconnecting.
    if peer.is_active():peer.peer_disconnect_later()

func ping(id:int)->int:
    if own_id==0 or not _members.has(id):return 0
    var peer:ENetPacketPeer=_members[id]
    if not peer.is_active():return 0
    return int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func _end(events:Array[Dictionary],kind:String)->void:
    close()
    events.append({"type":kind,"id":1})

func poll()->Array[Dictionary]:
    var events:Array[Dictionary]=[]
    var now:=Time.get_ticks_msec()
    if _discover:_listen(now)
    if _net==null:return events
    if _deadline>0 and now>=_deadline:
        _end(events,"failed")
        return events
    for i in 128:
        var item:=_net.service(0)
        if item[0]==ENetConnection.EVENT_NONE:break
        if item[0]==ENetConnection.EVENT_ERROR:
            _end(events,"failed")
            break
        var peer:ENetPacketPeer=item[1]
        if item[0]==ENetConnection.EVENT_CONNECT:
            peer.set_timeout(16,2200,6500)
            peer.ping_interval(400)
            if not _hosting:continue
            if item[2]!=PROTOCOL or peer.get_channels()<2 or _members.size()>=HANDSHAKES:
                peer.peer_disconnect_now()
                continue
            var number:=_next_id
            _next_id+=1
            _members[number]=peer
            var welcome:=PackedByteArray()
            welcome.resize(8)
            welcome.encode_u32(0,PROTOCOL)
            welcome.encode_u32(4,number)
            peer.send(0,welcome,ENetPacketPeer.FLAG_RELIABLE)
            events.append({"type":"connect","id":number})
            continue
        var number:int=_members.find_key(peer) if peer in _members.values() else 0
        if item[0]==ENetConnection.EVENT_DISCONNECT:
            if not _hosting:
                _end(events,"failed" if own_id==0 else "disconnect")
                break
            if number:
                _members.erase(number)
                events.append({"type":"disconnect","id":number})
        elif item[0]==ENetConnection.EVENT_RECEIVE:
            var bytes:=peer.get_packet()
            if not number or bytes.is_empty():continue
            if bytes.size()>(MAX_INPUT if _hosting else MAX_FRAME):continue
            if own_id==0:
                # Unreliable frames may race the ordered ID assignment.
                if item[3]!=0:continue
                if bytes.size()!=8 or bytes.decode_u32(0)!=PROTOCOL or bytes.decode_u32(4)<2:
                    _end(events,"failed")
                    break
                own_id=bytes.decode_u32(4)
                _deadline=0
                events.append({"type":"connect","id":1})
            else:
                events.append({"type":"packet","id":number,"data":bytes})
    return events

static func _ipv4(s:String)->bool:
    if s.length()>15 or not s.is_valid_ip_address() or s.contains(":"):return false
    var first:=s.get_slice(".",0).to_int()
    return first>0 and first<224 and s.get_slice(".",3)!="255"

func local_addresses()->PackedStringArray:
    var lan:=PackedStringArray()
    var other:=PackedStringArray()
    for address in IP.get_local_addresses():
        if not _ipv4(address) or address.begins_with("127.") or address.begins_with("169.254."):continue
        if address in lan or address in other:continue
        if address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and address.get_slice(".",1).to_int() in range(16,32)):
            lan.append(address)
        else:other.append(address)
    lan.append_array(other)
    if lan.is_empty():lan.append("127.0.0.1")
    return lan

func set_discovery(on:bool)->void:
    _discover=on and _net==null
    if _discover:
        _listen(Time.get_ticks_msec())
        return
    rooms.clear()
    _seen.clear()
    _retry_at=0
    if _rx!=null:
        _rx.close()
        _rx=null

func _listen(now:int)->void:
    if _rx==null and now>=_retry_at:
        var sock:=PacketPeerUDP.new()
        if sock.bind(DISCOVERY_PORT,"0.0.0.0",32768)==OK:_rx=sock
        else:_retry_at=now+4000
    for i in range(rooms.size()-1,-1,-1):
        var key:String=rooms[i].address+":"+str(rooms[i].port)
        if now-_seen[key]>EXPIRE_MS:
            _seen.erase(key)
            rooms.remove_at(i)
    if _rx==null:return
    for i in 24:
        if _rx.get_available_packet_count()==0:break
        var bytes:=_rx.get_packet()
        _receive_beacon(_rx.get_packet_ip(),bytes,now)

# Discovery is a small, fixed-layout notification. Ignore any address
# claimed by its payload: the datagram source is the only join target.
func _receive_beacon(ip:String,bytes:PackedByteArray,now:int)->void:
    if not _ipv4(ip) or bytes.size()<12 or bytes.size()>104 or bytes.size()%4!=0:return
    if bytes.decode_u32(0)!=PROTOCOL or bytes[6]<1 or bytes[6]>12 or bytes[7]>3:return
    var port:=bytes.decode_u16(4)
    if port==0 or port==DISCOVERY_PORT:return
    var label:=""
    for i in range(8,bytes.size(),4):
        var c:=bytes.decode_u32(i)
        if c<32 or c>0x10ffff or (c>=0xd800 and c<=0xdfff) or (c>=0x7f and c<0xa0) or (c>=0x2028 and c<=0x202e):return
        label+=String.chr(c)
    if label.strip_edges().is_empty():return
    var key:=ip+":"+str(port)
    var room:={"address":ip,"port":port,"count":int(bytes[6]),"playing":bool(bytes[7]&1),"locked":bool(bytes[7]&2),"label":label}
    if _seen.has(key):
        for i in rooms.size():
            if rooms[i].address==ip and rooms[i].port==port:
                rooms[i]=room
                break
    elif rooms.size()<MAX_ROOMS:rooms.append(room)
    else:return
    _seen[key]=now

func _beacon(label:String,count:int,playing:bool,locked:bool)->PackedByteArray:
    label=label.strip_edges().left(24)
    if label.is_empty():label="排球友谊赛"
    var packet:=PackedByteArray()
    packet.resize(8+4*label.length())
    packet.encode_u32(0,PROTOCOL)
    packet.encode_u16(4,_port)
    packet[6]=clampi(count,1,12)
    packet[7]=int(playing)+2*int(locked)
    for i in label.length():packet.encode_u32(8+4*i,label.unicode_at(i))
    return packet

func advertise(label:String,count:int,playing:bool,locked:bool)->void:
    var now:=Time.get_ticks_msec()
    if not _hosting or now<_next_beacon:return
    _next_beacon=now+750
    if _tx==null:
        var sender:=PacketPeerUDP.new()
        if sender.bind(0,"0.0.0.0")!=OK:return
        sender.set_broadcast_enabled(true)
        if sender.set_dest_address("255.255.255.255",DISCOVERY_PORT)!=OK:
            sender.close()
            return
        _tx=sender
    _tx.put_packet(_beacon(label,count,playing,locked))
