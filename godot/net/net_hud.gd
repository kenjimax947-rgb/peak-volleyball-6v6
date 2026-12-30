extends RefCounted
## The two team indices never change, even on the red side's rotated court.
const Assist=preload("res://assistance.gd")
const SetBook=preload("res://setter_book.gd")
const TEAM=["农林","浙大"]
const ACCENT=[Color("59e8ff"),Color("ff9096")]
const STRIP=[Color("195fcd"),Color("be2945")]
const DARK=Color("05172ef2")
const EDGE=Color("365775")
const WHITE=Color("f7fbff")
const HINT=Color("b8cde5")
const GOLD=Color("ffdb39")
const GREEN=Color("7ef7b4")

func _score(s,n)->void:
    var g=s.g
    var l=s.lobby
    for team in 2:
        var y:=23.+team*54.
        l.panel(33,y,340,52,DARK,9)
        l.panel(33,y,126,52,STRIP[team],9)
        s._txt(TEAM[team],53,y+25,26,WHITE,l.headline)
        if g.serving_side==team:
            s.draw_circle(Vector2(132,y+26),8,GOLD)
        var level:int=n.levels[team]
        s._txt("基础" if level==0 else "%d 级"%level,220,y+25,21,HINT,s.bold,1)
        l.panel(280,y,93,52,Color("0b2849"),9)
        l._value(str(g.score[team]),326,y+25,68,37,WHITE,l.italic)
    l.panel(374,23,100,106,DARK,9)
    s._txt("%d 分"%n.goal,424,53,23,GOLD,s.bold,1)
    s._txt("胜两分",424,97,19,HINT,s.bold,1)
    var good:Color=GREEN if n.ping<=80 else GOLD if n.ping<=150 else ACCENT[1]
    var status:="房主" if n.hosting else "%d ms"%n.ping if n.ping>=0 else "连接中"
    l.panel(1210,23,357,54,DARK,9)
    s.draw_circle(Vector2(1234,50),5,good)
    s._txt(status,1251,49,21,good,s.bold)
    s._txt("%d 人在线"%n.members.size(),1391,49,20,WHITE,s.bold,1)
    s._txt("Start  菜单" if g.pad.active else "Esc  菜单",1546,49,20,HINT,s.bold,2)

func _instruction(s,n)->Array:
    var g=s.g
    var p=g.human
    var cpu=g.cpu
    if g.phase in ["ready","toss"]:
        if g.server==g.active:
            if g.phase=="toss":return ["发球蓄力   %d%%"%roundi(g.charge*100.),"鼠标瞄准    松开左键锁定力度"]
            return ["按住左键蓄力发球","左右移动选位置    右键飘球"]
        var server:String=g.athletes[g.server].title() if g.server>=0 and g.server<12 else ""
        return ["我方发球" if g.serving_side==p.team else "准备接发",TEAM[g.serving_side]+"  "+server]
    if p.blocking:return ["封住扣球路线","双手过网，注意对方轻吊"]
    if g.active in cpu.wall and cpu.wall_at>g.clock-.06:
        return [s._key("block")+"  起跳拦网","跟住对方攻手，正对球网"]
    if g.focus or (cpu.receiver==g.active and cpu.duty=="spike" and p.airborne):
        return ["鼠标瞄准   × %.2f"%n.pace,"左键扣球    右键轻吊    %s 大力    %s 侧旋"%[s._key("power"),s._key("cut")]]
    if cpu.receiver==g.active and cpu.arrival>g.clock-.12:
        match cpu.duty:
            "dive":return [s._key("dive")+"  鱼跃救球","朝来球方向扑救"]
            "dig":return ["左键垫球","迎向来球    低球按 %s 鱼跃"%s._key("dive")]
            "set":return ["右键托球    "+SetBook.NAMES[n.route],"滚轮切换线路    0 自动    1–5 指定战术"]
            "spike":
                if n.help_mode==Assist.Style.AUTO:return ["左键一键扣球","自动助跑起跳    鼠标控制落点"]
                return ["空格起跳    左键扣球","跟蓝圈助跑    鼠标控制落点"]
    if cpu.receiver==g.tactics.setter and cpu.duty=="set" and g.tactics.hitter>=0 and g.tactics.hitter<12 and g.athletes[g.tactics.hitter].team==p.team:
        var target:String=g.athletes[g.tactics.hitter].title()
        return [SetBook.NAMES[g.tactics.route]+"    "+target,"准备助跑扣球" if g.active==g.tactics.hitter else "掩护队友，准备保护"]
    if p.shirt_id in [1,7]:return ["二传    "+SetBook.NAMES[n.route],"滚轮切换线路    右键托球"]
    return ["已向二传要球" if n.asked else "随球移动","WASD 移动    Shift 冲刺    %s 要球"%s._key("call")]

func _controls(s,n)->void:
    var g=s.g
    var l=s.lobby
    var p=g.human
    l.panel(33,787,340,87,DARK,13)
    l.panel(33,787,88,87,STRIP[p.team],13)
    s._txt(TEAM[p.team],77,814,24,WHITE,l.headline,1)
    s._txt("我方",77,848,19,WHITE,s.bold,1)
    s._txt(p.title(),141,812,28,WHITE,s.bold)
    s._txt(("↑  " if g.pad.active else "H  ")+Assist.LABELS[n.help_mode],141,849,20,ACCENT[p.team],s.bold)
    l.panel(1227,787,340,87,DARK,13)
    if n.suggested>=0 and n.suggested<12:
        l._value(s._key("switch")+("    切换球员" if g.pad.active else " / 中键    切换球员"),1397,812,295,24,GOLD,s.bold)
        s._txt(g.athletes[n.suggested].title(),1397,849,22,WHITE,s.bold,1)
    else:
        l._value(s._key("view")+"   切换视角",1397,812,290,24,WHITE,s.bold)
        s._txt(("Start" if g.pad.active else "Esc")+"   查看同队球员",1397,849,20,HINT,s.bold,1)
    if n.message!="":
        l.panel(470,708,660,49,DARK,9)
        l._value(n.message,800,732,620,23,GOLD,s.bold)
    if g.phase=="dead" or n.countdown>0.:return
    var tip:=_instruction(s,n)
    l.panel(475,778,650,96,DARK,14)
    l._value(s._hint(tip[0]),800,806,600,30,GOLD,l.headline)
    l._value(s._hint(tip[1]),800,848,602,22,WHITE,s.bold)
    if g.phase=="toss" and g.active==g.server:
        s._rect(502,870,596*clampf(g.charge,0.,1.),5,GOLD,2)

func _center(s,n)->void:
    var g=s.g
    var l=s.lobby
    if n.countdown>0.:
        l.panel(562,301,476,164,DARK,23)
        s._txt("准备开赛",800,339,28,WHITE,l.headline,1)
        s._txt(str(ceili(n.countdown)),800,405,70,GOLD,l.italic,1)
    elif g.phase=="dead" and g.winner in [0,1]:
        l.panel(588,43,424,113,DARK,16)
        l.panel(588,43,424,6,ACCENT[g.winner],3)
        s._txt(TEAM[g.winner]+"得分",800,83,33,ACCENT[g.winner],l.headline,1)
        l._value(g.outcome,800,127,382,22,WHITE,s.bold)

func _menu(s,n)->void:
    var g=s.g
    var l=s.lobby
    var edge:Vector2=s.origin/s.unit
    s._rect(-edge.x,-edge.y,1600.+2.*edge.x,900.+2.*edge.y,Color("020d1cb2"),0)
    var exit_label:="解散房间" if n.hosting else "离开房间"
    if n.confirm_leave:
        l.panel(449,290,702,320,Color("081c34"),24,EDGE)
        s._txt("确定"+exit_label+"？",800,353,38,WHITE,l.headline,1)
        s._txt("所有玩家都会返回联机大厅" if n.hosting else "你将返回联机大厅，电脑会接管你的球员",800,425,24,HINT,s.bold,1)
        s._button("cancel_leave","取消",516,490,270,70,false,true,26)
        s._button("confirm_leave",exit_label,814,490,270,70,false,false,26)
        return
    l.panel(350,162,900,576,Color("071b33"),29,EDGE)
    l.panel(350,162,900,6,ACCENT[g.human.team],3)
    s._txt(TEAM[g.human.team]+"  /  切换操控球员",407,221,34,WHITE,l.headline)
    s._txt("联机比赛仍在继续",1193,221,23,GOLD,s.bold,2)
    for i in 6:
        var uid:int=g.human.team*6+i
        var x:=407.+268.*(i%3)
        var y:=272.+112.*floori(i/3.)
        var mine:bool=g.active==uid
        var taken:bool=mine or n.owners.has(uid)
        var key:="slot_"+str(uid)
        var hovered:bool=not taken and s.selected==key
        var tint:Color=ACCENT[g.human.team] if mine else HINT if taken else WHITE
        l.panel(x,y,250,98,Color("184271") if mine or hovered else Color("122c47"),11,tint if mine or hovered else EDGE)
        s._txt(g.athletes[uid].title(),x+125,y+29,25,tint,s.bold,1)
        if not taken:s.hitboxes[key]=Rect2(x,y,250,98)
        var status:="当前操控" if mine else "电脑  ·  点击接管"
        if taken and not mine:status="队友  ·  "+str(n.members.get(n.owners.get(uid,-1),{}).get("name","在线")).left(8)
        l._value(status,x+125,y+68,218,20,tint if taken else GREEN,s.bold)
    s._button("view","视角    "+("全场" if g.third_person else "第一人称"),407,514,384,63)
    s._button("assist","辅助    "+Assist.LABELS[n.help_mode],809,514,384,63)
    s._button("leave",exit_label,407,615,280,74)
    s._button("resume","继续比赛    Start" if g.pad.active else "继续比赛    Esc",705,615,488,74,false,true,27)

func draw(s,n)->void:
    var g=s.g
    if not g.human:return
    s._speed_lines()
    if n.countdown<=0. and g.phase in ["ready","toss","live"]:
        s._track_ball()
        s._aim()
    _score(s,n)
    _controls(s,n)
    _center(s,n)
    if g.phase in ["live","dead"]:g.spike_meter.draw(s)
    if n.menu:_menu(s,n)
