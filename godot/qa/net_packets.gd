extends SceneTree
const Wire=preload("res://net/protocol.gd")
const Frame=preload("res://net/frame.gd")
var failures:=0

func verify(ok:bool,label:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",label)

func _initialize()->void:
    var input:={"k":"in","uid":9,"act":"route","r":2,"rally":1,"arg":5,"aim":0,"seq":1,
        "x":-1,"z":0,"yaw":.11,"pitch":-.129,"sprint":true}
    var decoded:=Wire.decode(Wire.encode(input))
    var ack:=Wire.command(decoded,2)
    verify(not ack.is_empty() and ack.arg==5,"normal input")
    verify(Wire.command(decoded,1).is_empty(),"stale round")
    for item in [["act","end"],["act",42],["arg",6],["uid",12],["uid",-1],["x",INF],["pitch",NAN],["sprint",1],["seq",.3],["aim",-3],["r","2"]]:
        var bad:=decoded.duplicate()
        bad[item[0]]=item[1]
        verify(Wire.command(bad,2).is_empty(),"refuse "+str(item))
    verify(Wire.decode("[]".to_utf8_buffer()).is_empty(),"bad type")
    var lobby:={"k":"room","v":Wire.PROTOCOL,"list":[[1,3,"主队",true,0],[2,9,"客队",true,12]],
        "goal":5,"levels":[37,99999],"locked":true,"r":1,"page":"play","score":[2,3],"rev":2}
    verify(Wire.roster(Wire.decode(Wire.encode(lobby)),2).size()==2,"numeric JSON roundtrip")
    verify(Wire.roster(lobby,4).is_empty(),"must include receiver")
    for item in [["levels",[-1,100]],["levels",[0,100000]],["goal",1],["v","2702"],["list",[[1,3,"甲",true,1],[2,3,"乙",true,1]]]]:
        var bad:=lobby.duplicate(true)
        bad[item[0]]=item[1]
        verify(Wire.roster(bad,2).is_empty(),"bad roster "+str(item))
    verify(Wire.pin_ok("") and Wire.pin_ok("0816") and not Wire.pin_ok("-913") and not Wire.pin_ok("１３３３"),"four digits")
    var buf:=PackedByteArray()
    buf.resize(Frame.TOTAL)
    buf[0]=Frame.SIGN
    buf[1]=Frame.VERSION
    buf.encode_u16(2,1)
    buf.encode_u32(4,1)
    buf.encode_u16(12,1)
    buf.encode_half(16+14*2,1.)
    buf.encode_half(16+56*2,1.)
    for i in 12:
        var at:=16+2*(Frame.HEADER+i*Frame.STRIDE)
        buf.encode_half(at+7*2,float(i))
        buf.encode_half(at+8*2,1.)
        buf.encode_u16(at+40*2,i+1)
    verify(not Frame.unpack(buf,1,0).is_empty(),"valid frame")
    verify(Frame.unpack(buf,2,0).is_empty() and Frame.unpack(buf,1,1).is_empty(),"old packet")
    verify(Frame.unpack(buf.slice(0,Frame.TOTAL-2),1,0).is_empty(),"truncated")
    for item in [[0,8.],[5,12.],[16,-2.],[59,6.],[44,NAN],[Frame.HEADER+8,0.],[Frame.HEADER+10,8.]]:
        var bad:=buf.duplicate()
        bad.encode_half(16+2*item[0],item[1])
        verify(Frame.unpack(bad,1,0).is_empty(),"frame value "+str(item))
    buf.encode_u16(16+2*(Frame.HEADER+40),2)
    verify(Frame.unpack(buf,1,0).is_empty(),"duplicate owner")
    print("Input, frame and roster checks. Failures: ",failures)
    quit(1 if failures else 0)
