extends RefCounted
## Local authenticated IPC only. The standalone helper owns the public QUIC
## endpoint. Match authority, membership and packet validation stay in Godot.
const CODE_ALPHABET:="23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const MAX_SIZE:=4608
const LIMIT:=524288
const STAGES:={"retry":"当前线路未响应，正在重试…","server":"正在选择公网中继…","publish":"正在登记房间号…","resolve":"正在查找房间…","dial":"正在连接房主…"}
const ERRORS:={
    "missing":"找不到这个房间，请核对房间号或请房主重新分享。",
    "directory":"无法访问房间目录，请检查网络后重试。",
    "offline":"连接中断，请确认房主在线，并检查双方网络。",
    "timeout":"网络连接超时，请确认房间仍开放，或稍后重试。",
    "version":"版本不一致，请和好友使用同一版联机包。",
    "bridge":"联机组件无法启动，请完整解压游戏压缩包后重试。",
    "busy":"本地联机组件连接失败，请重试。",
}
var own_id:=0
var rooms:Array=[]
var _listener:=TCPServer.new()
var _socket:StreamPeerTCP
var _nonce:=""
var _create:=false
var _target:=""
var _pid:=-1
var _authed:=false
var _running:=false
var _rx:=PackedByteArray()
var _tx:=PackedByteArray()
var _latency:={}
var _direct:={}
var _auth_time:=0
var _fail:=""

static func normalize(value:String)->String:
    var clean:=value.strip_edges().to_upper().replace(" ","").replace("-","")
    if clean.length()!=12:return ""
    for c in clean:
        if not c in CODE_ALPHABET:return ""
    return clean.substr(0,4)+"-"+clean.substr(4,4)+"-"+clean.substr(8,4)

static func _arch()->String:
    return Engine.get_architecture_name()

static func _folder()->String:
    if OS.get_name()=="macOS":
        var resources:=OS.get_executable_path().get_base_dir().path_join("../Resources/network").simplify_path()
        return resources.path_join(_arch())
    if OS.has_feature("editor"):
        return ProjectSettings.globalize_path("res://").path_join("../Windows/network").simplify_path()
    return OS.get_executable_path().get_base_dir().path_join("network")

static func installed()->bool:
    var folder:=_folder()
    var required:=["bridge.py","invitation.py"]
    if OS.get_name()=="macOS":
        required.append_array(["python/bin/python3.13","iroh/libiroh_ffi.dylib","certifi/cacert.pem"])
    else:
        required.append_array(["pythonw.exe","python313.zip","iroh/iroh_ffi.dll"])
    for item in required:
        if not FileAccess.file_exists(folder.path_join(item)):return false
    return true

func start(create:bool,target:String)->String:
    close()
    if not installed():
        if OS.get_name()=="macOS":return "本机缺少匹配的联机组件。仍可使用局域网或直连。"
        return ERRORS.bridge
    if _listener.listen(0,"127.0.0.1")!=OK:return ERRORS.busy
    _create=create
    _target=target
    _nonce=Crypto.new().generate_random_bytes(16).hex_encode()
    var folder:=_folder()
    var args:=PackedStringArray(["-I","-B",folder.path_join("bridge.py"),str(_listener.get_local_port()),_nonce])
    var helper:="python/bin/python3.13" if OS.get_name()=="macOS" else "pythonw.exe"
    _pid=OS.create_process(folder.path_join(helper),args,false)
    if _pid<=0:
        close()
        return ERRORS.bridge
    _running=true
    _auth_time=Time.get_ticks_msec()+10000
    return ""

func _write(op:int,id:int,body:PackedByteArray)->void:
    if not _running or not _authed or body.size()>MAX_SIZE:return
    if _tx.size()>LIMIT:
        _fail=ERRORS.busy
        return
    var pos:=_tx.size()
    _tx.resize(pos+7)
    _tx.encode_u32(pos,body.size()+3)
    _tx[pos+4]=op
    _tx.encode_u16(pos+5,id)
    _tx.append_array(body)

func _flush()->void:
    if _socket==null or _tx.is_empty() or _socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED:return
    var result:=_socket.put_partial_data(_tx)
    if result[0]!=OK:
        _fail=ERRORS.offline
    elif result[1]>0:
        _tx=_tx.slice(result[1])

func send(id:int,data:PackedByteArray,reliable:=true)->void:
    if own_id==0 or data.is_empty() or (not _create and (id!=1 or data.size()>1024)):return
    if not reliable and _tx.size()>65536:return
    _write(77 if reliable else 70,id,data) # M / F
    _flush()

func kick(id:int)->void:
    if _create and id>1:
        _write(75,id,PackedByteArray())
        _flush()

func ping(id:int)->int:
    return _latency.get(id,0)

func route_text(members:Dictionary)->String:
    if not _create:
        if not _direct.has(1):return "检测线路中"
        return ("直连" if _direct[1] else "中继")+" · %d ms"%ping(1)
    var total:=members.size()-1
    if total<=0:return "等待好友"
    var count:=0
    for id in members:
        if id!=1 and _direct.get(id,false):count+=1
    if count==total:return "全部直连"
    if count==0:return "公网中继"
    return "%d 直连 · %d 中继"%[count,total-count]

func _frame(op:int,uid:int,body:PackedByteArray,events:Array[Dictionary])->void:
    if not _authed:
        if op!=65 or body!=_nonce.to_ascii_buffer():
            _fail=ERRORS.busy
            return
        _authed=true
        _nonce=""
        _listener.stop()
        _write(72 if _create else 74,0,_target.to_ascii_buffer()) # H / J
        return
    match op:
        83: # S
            events.append({"type":"stage","line":STAGES.get(body.get_string_from_ascii(),"正在连接…")})
        82: # R
            var code:=normalize(body.get_string_from_ascii())
            if not _create or code=="" or own_id!=0:
                _fail=ERRORS.bridge
                return
            own_id=1
            events.append({"type":"hosted","code":code})
        67: # C
            if uid<2:return
            if not _create:own_id=uid
            events.append({"type":"connect","id":uid if _create else 1})
        68: # D
            _latency.erase(uid)
            _direct.erase(uid)
            events.append({"type":"disconnect","id":uid})
        77,70: # M, F
            if own_id>0 and not body.is_empty() and ((_create and uid>1 and body.size()<=1024) or (not _create and uid==1)):
                events.append({"type":"packet","id":uid,"data":body,"fast":op==70})
        80: # P
            if body.size()==3:
                _latency[uid]=body.decode_u16(0)
                _direct[uid]=body[2]==1
        69: # E
            _fail=ERRORS.get(body.get_string_from_ascii(),ERRORS.offline)
        87: # W
            events.append({"type":"directory","state":body.get_string_from_ascii()})
        _:_fail=ERRORS.bridge

func _read(events:Array[Dictionary])->void:
    var ready:=_socket.get_available_bytes()
    if ready>0:
        var block:=_socket.get_partial_data(mini(ready,131072))
        if block[0]!=OK or _rx.size()+block[1].size()>LIMIT:
            _fail=ERRORS.busy
            return
        _rx.append_array(block[1])
    var pos:=0
    var count:=0
    while _rx.size()-pos>=7 and count<512 and _fail=="":
        var length:=_rx.decode_u32(pos)
        if length<3 or length>MAX_SIZE+3:
            _fail=ERRORS.bridge
            break
        if _rx.size()-pos<length+4:break
        _frame(_rx[pos+4],_rx.decode_u16(pos+5),_rx.slice(pos+7,pos+length+4),events)
        pos+=length+4
        count+=1
    if pos>0:_rx=_rx.slice(pos)

func poll()->Array[Dictionary]:
    var events:Array[Dictionary]=[]
    if not _running:return events
    if _socket==null and _listener.is_connection_available():
        _socket=_listener.take_connection()
        _socket.set_no_delay(true)
    if _socket!=null:
        _socket.poll()
        _read(events)
        _flush()
        if _socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED and _fail=="":
            _fail=ERRORS.offline if _authed else ERRORS.bridge
    if not _authed and (Time.get_ticks_msec()>_auth_time or not OS.is_process_running(_pid)):
        _fail=ERRORS.bridge
    if _fail!="":
        events.append({"type":"failed","id":1,"line":_fail})
        close()
    return events

func close()->void:
    if _socket!=null:
        if _running and _authed and _socket.get_status()==StreamPeerTCP.STATUS_CONNECTED:
            _write(81,0,PackedByteArray()) # Q
            _flush()
        # The helper also exits on EOF or parent process termination.
        _socket.disconnect_from_host()
        _socket=null
    if _listener.is_listening():_listener.stop()
    _running=false
    _authed=false
    _pid=-1
    _nonce=""
    _target=""
    _fail=""
    _rx.clear()
    _tx.clear()
    _latency.clear()
    _direct.clear()
    own_id=0
