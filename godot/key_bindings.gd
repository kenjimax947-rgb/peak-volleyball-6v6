extends RefCounted
## Logical keys for discrete actions. Movement and menu shortcuts are reserved.
const DEFAULTS={"block":KEY_R,"dive":KEY_F,"power":KEY_E,"cut":KEY_Q,"call":KEY_C,"view":KEY_F5,"replay":KEY_F6,"switch":KEY_X}
const LABELS={"block":"起跳拦网","dive":"鱼跃救球","power":"大力扣球","cut":"侧旋扣球 / 发球","call":"向二传要球","view":"切换视角","replay":"回放上一球","switch":"切换操控"}
const FIXED=[KEY_W,KEY_A,KEY_S,KEY_D,KEY_H,KEY_G,KEY_T,KEY_J,KEY_M,KEY_N]
var codes:=DEFAULTS.duplicate()
var pending:=""
var note:=""
const MOVEMENT={
    KEY_A:Vector3.LEFT,KEY_LEFT:Vector3.LEFT,KEY_D:Vector3.RIGHT,KEY_RIGHT:Vector3.RIGHT,
    KEY_W:Vector3.FORWARD,KEY_UP:Vector3.FORWARD,KEY_S:Vector3.BACK,KEY_DOWN:Vector3.BACK
}
var move_order:Array=MOVEMENT.keys()

# When a player rolls from one key to its opposite, the new direction wins
# during the overlap. Poll held keys so losing focus cannot leave a key stuck.
func note_movement(k:Key)->void:
    if not MOVEMENT.has(k):return
    move_order.erase(k)
    move_order.append(k)

func movement()->Vector3:
    var dir:=Vector3.ZERO
    for k in move_order:
        if not Input.is_physical_key_pressed(k):continue
        var axis:Vector3=MOVEMENT[k]
        if axis.x!=0.:dir.x=axis.x
        else:dir.z=axis.z
    return dir.normalized()

func label(action:String)->String:
    return OS.get_keycode_string(codes[action]) if codes.has(action) else action

func valid(k:int)->bool:
    return (k>=KEY_A and k<=KEY_Z and k not in FIXED) or (k>=KEY_0 and k<=KEY_9) or (k>=KEY_F5 and k<=KEY_F10) or k==KEY_F12

func cancel()->void:
    pending=""
    note=""

func reset()->void:
    codes=DEFAULTS.duplicate()
    cancel()
    note="已恢复默认按键"

func capture(k:Key)->bool:
    if pending=="":return false
    if k==KEY_ESCAPE:
        cancel()
        return false
    if not valid(k):
        note="该键不可用，请换一个键"
        return false
    var other=codes.find_key(k)
    if other!=null and other!=pending:
        note="%s 已用于%s，请换一个键"%[OS.get_keycode_string(k),LABELS[other]]
        return false
    codes[pending]=k
    note="%s 已设为 %s"%[LABELS[pending],label(pending)]
    pending=""
    return true

func save_into(config:ConfigFile)->void:
    for action in codes:config.set_value("keys",action,codes[action])

func restore(config:ConfigFile)->void:
    # Validate the entire layout so freed keys can be re-used in any order.
    var next:={}
    for action in DEFAULTS:
        var k=config.get_value("keys",action,DEFAULTS[action])
        # A pre-2.5 layout can legitimately use X for another action.
        if action=="switch" and not config.has_section_key("keys",action) and k in next.values():
            for spare in [KEY_Z,KEY_Y,KEY_U,KEY_P,KEY_O,KEY_I,KEY_F7,KEY_F8]:
                if spare not in next.values():
                    k=spare
                    break
        if typeof(k)!=TYPE_INT or not valid(k) or next.values().has(k):return
        next[action]=k
    codes=next
    cancel()
