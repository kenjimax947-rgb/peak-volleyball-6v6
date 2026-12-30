extends RefCounted
## The help shortcut and the settings page share one controller legend.
const ROWS = [
    ["左摇杆", "移动，向前推靠近球网", "右摇杆", "转向 / 瞄准落点"],
    ["main", "蓄力发球 / 垫球 / 扣球", "alt", "飘球 / 二传 / 轻吊"],
    ["dive", "鱼跃救球", "block", "起跳拦网"],
    ["jump", "起跳", "cut", "侧旋发球 / 切扣"],
    ["sprint", "按住冲刺", "power", "大力扣球"],
    ["call", "按下左摇杆要球", "view", "按下右摇杆切视角"],
    ["assist", "切换操控模式", "look", "切换自动跟球"],
    ["replay", "回放上一球 / 退出回放", "pause", "暂停比赛"]
]
const COLORS = {"main":Color("74eca3"),"alt":Color("ff9187"),"dive":Color("77c9ff"),"block":Color("ffda52")}

func render(o,settings:bool)->void:
    var pad=o.g.pad
    var connected:bool=pad.connected()
    o._rect(250,49,1100,802,Color("071b3bfc"),6,Color("456782"))
    o.lobby.panel(250,49,1100,5,o.CYAN,2)
    o._txt("手柄设置" if settings else "手柄操作",309,115,37,o.WHITE,o.lobby.headline)
    o.draw_circle(Vector2(525,118),6,o.CYAN if connected else o.MUTED)
    o._txt("已连接" if connected else "未连接，接入后按任意键启用",543,116,21,o.CYAN if connected else o.MUTED,o.bold)
    if connected:
        var id:int=pad.device if pad.device in Input.get_connected_joypads() else Input.get_connected_joypads()[0]
        var name:=Input.get_joy_name(id)
        if name.length()>27:name=name.left(25)+"…"
        if o.text_font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<359.:
            o._txt(name,635,116,19,o.MUTED)
        for i in 2:
            var center:=Vector2(1022+i*57,116)
            var pos:Vector2=pad.movement() if i==0 else pad._stick(pad.right)
            o.draw_circle(center,21.,Color("19375c"))
            o.draw_arc(center,21.,0.,TAU,32,Color("5c7e9f"),2.,true)
            o.draw_circle(center+pos*14.,6.,o.CYAN if pos!=Vector2.ZERO else o.MUTED)
    o._button("settings" if settings else "dismiss","B   返回" if pad.active else "返回",1135,89,155,53)
    var tip:String=[
        "一键击球　按住 A 接球。进攻按住 A，空中早松平打、高点重扣、晚松轻打。B 改吊。",
        "辅助跑位　松开左摇杆跟跑。LB 起跳，A 扣球或 RT 重扣，试试抢拍、追高或等球下坠。",
        "手动操作　左摇杆跑位，LB 起跳，A 扣球或 RT 重扣。按住 A 蓄力发球，松开锁定力度。"
    ][o.g.assist.style]
    o._txt(tip,310,170,21,o.CYAN,o.bold)
    o._txt("十字键左右选线，B 二传或喂球。比赛按 %s 切到推荐队友，或按 Start 暂停选人。"%pad.label("switch"),310,203,19,o.WHITE,o.bold)
    for i in ROWS.size():
        var y:=245.+i*48.
        for j in 2:
            var x:=310.+j*507.
            var action:String=ROWS[i][j*2]
            var key:String=action if i==0 else pad.label(action)
            var face:Color=COLORS.get(action,o.YELLOW)
            if action in COLORS:
                o.draw_circle(Vector2(x+60,y),19,face)
                o._txt(key,x+60,y,23,o.INK,o.digits,1)
            else:
                o._rect(x,y-19,120,38,Color("20436b"),6)
                o._txt(key,x+60,y,21,face,o.bold,1)
            o._txt(ROWS[i][j*2+1],x+145,y,22,o.WHITE)
    o._line(Vector2(310,625),Vector2(1290,625),Color("335270"),2)
    if not settings:
        o._txt("大厅",310,673,22,o.YELLOW,o.bold)
        o._txt("十字键或左摇杆选择，A 确认，B 返回，LB / RB 换球员，Start 开局。",441,673,21,o.WHITE)
        o._txt("教程",310,732,22,o.YELLOW,o.bold)
        o._txt("Back 重练本节，Y 跳过，Start 暂停。通过后按 A 继续。",441,732,21,o.WHITE)
        o._txt("落点",310,791,22,o.YELLOW,o.bold)
        o._txt("十字键左右选进攻方向或防扣站位。右摇杆微调，红圈提示下网或出界。",441,791,21,o.WHITE)
        return
    for i in 2:
        var y:=655.+i*66.
        o._txt("右摇杆灵敏度" if i==0 else "摇杆死区",310,y+25,22,o.WHITE,o.bold)
        for j in 3:
            var code:=("pad_sens" if i==0 else "pad_zone")+str(j)
            var label:String=[["低","中","高"],["小","标准","大"]][i][j]
            o._button(code,label,504+j*160,y,145,50,j==(pad.sensitivity if i==0 else pad.deadzone))
    o._button("pad_vibe","振动已开" if pad.vibration else "振动已关",1058,655,232,50,pad.vibration)
    o._txt("需手柄支持振动",1174,745,19,o.MUTED,o.text_font,1)
    o._txt("摇杆松开后仍有移动或转向时，可调大死区。按键名称采用 Xbox 布局。",310,805,19,o.MUTED)
