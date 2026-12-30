extends RefCounted
## All room actions use overlay-space hit boxes. The session handles text
## entry, connection state and slot ownership, including the final checks.
const Roster=preload("res://roster.gd")
const AWAY=preload("res://ui/wings.svg")
const PAGE=4
const GOLD=Color("deff44")
const ICE=Color("68e5ff")
const WHITE=Color("f8fbff")
const HINT=Color("acc5df")
const INK=Color("071626")
const EDGE=Color("3f658e")
const GREEN=Color("75f4bc")
const RED=Color("ff8b91")

func _hot(s,n,key:String,area:Rect2)->bool:
    s.hitboxes[key]=area
    return s.selected==key or n.focus==key

func _fit(s,label:String,width:float,px:int)->String:
    # Player names and LAN labels come from other machines. Clip by font
    # metrics to leave the team badges and ready status at full size.
    var text:=label.replace("\n"," ").replace("\r"," ").replace("\t"," ").left(64)
    if s.bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:return text
    while text.length()>0 and s.bold.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
        text=text.left(text.length()-1)
    return text+"…"

func _button(s,n,key:String,label:String,x:float,y:float,w:float,h:float,primary:bool=false,enabled:bool=true)->void:
    var hot:bool=enabled and _hot(s,n,key,Rect2(x,y,w,h))
    var bg:=Color("285982") if hot else Color("143558")
    var edge:=WHITE if hot else EDGE
    var ink:=WHITE
    if primary:
        bg=Color("fff18e") if hot else GOLD
        ink=INK
        edge=Color.TRANSPARENT
    if not enabled:
        bg=Color("122b49")
        ink=HINT
        edge=Color("25486c")
    var cut:=minf(15.,h*.17)
    var accent:=enabled and primary and w>=274.
    if primary and enabled:s.lobby.panel(x,y+4,w,h,Color("7a9526"),cut)
    s.lobby.panel(x,y,w,h,bg,cut,edge)
    if accent:
        for i in 3:s.lobby.panel(x+w-79.+i*19.,y,29,h,Color("b7d73a"),cut)
        s.lobby.icon(8,x+w-50.,y+h*.5,34,INK)
    s.lobby._value(label,x+w*.5-(24. if accent else 0.),y+h*.5-1,w-(110. if accent else 24.),31 if primary else 23,ink,s.lobby.headline if primary else s.bold)

func _field(s,n,key:String,label:String,value:String,placeholder:String,x:float,y:float,w:float)->void:
    var active:bool=n.focus==key
    var hot:=_hot(s,n,key,Rect2(x,y,w,69))
    s._txt(label,x+4,y-27,22,ICE if active else HINT,s.bold)
    s.lobby.panel(x,y,w,69,Color("102f54") if hot else Color("05172f"),8,ICE if active else WHITE if hot else EDGE)
    var tail:=value.right(64)
    var px:=35 if key=="code" else 26
    if value.is_empty():
        s._txt(placeholder,x+24,y+34,22,Color("92adce"))
    else:
        # The end of a long pasted address remains visible while editing.
        while tail.length()>0 and s.bold.get_string_size(tail,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w-55.:
            tail=tail.substr(1)
        s._txt(tail,x+24,y+33,px,WHITE,s.bold)
    if active:
        s._rect(x+1,y+66,w-10,3,ICE,0)
        if Time.get_ticks_msec()%1000<620:
            var caret:=x+21.
            if not value.is_empty():caret+=s.bold.get_string_size(tail,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+6.
            s._rect(caret,y+18,3,33,ICE,0)

func _bars(s,x:float,y:float,lit:int,c:Color)->void:
    for i in 4:
        var h:float=6.+5.*i
        s._rect(x+8.*i,y-h,5,h,c if i<lit else EDGE,1)

func _browse(s,n)->void:
    var edge:Vector2=s.origin/s.unit
    var l=s.lobby
    s._rect(-edge.x,94,674.+edge.x,739,Color("061424f7"),0)
    s._rect(672,94,2,739,EDGE,0)
    s._txt("好友约战",52,153,46,WHITE,l.headline)
    l.panel(291,132,189,43,Color("11416a"),8)
    s._txt("最多 12 人",385,153,22,ICE,s.bold,1)
    for i in 2:
        var x:=52.+289.*i
        var on:bool=n.internet==(i==0)
        var hot:=_hot(s,n,"wan" if i==0 else "lan",Rect2(x,205,276,64))
        l.panel(x,205,276,64,Color("156385") if on else INK,9,WHITE if hot else ICE if on else EDGE)
        if on:l.panel(x,264,267,5,ICE,2)
        s._txt("房间号联机" if i==0 else "局域网 / 直连",x+138,236,25,ICE if on else WHITE,s.bold,1)
    _field(s,n,"nickname","我的昵称",n.nickname,"输入昵称",52,330,330)
    _field(s,n,"pin","房间口令",n.pin,"可选 4 位数字",402,330,215)
    if n.internet:
        s._line(Vector2(54,451),Vector2(616,451),EDGE)
        s._txt("我要开房",54,519,34,WHITE,l.headline)
        s._txt("创建后复制房间号，发给好友。",55,582,24,HINT)
        s._txt("房主可设置赛制和双方等级，空位由电脑补齐。",55,626,22,HINT)
        _button(s,n,"host","创建房间",52,682,565,80,true)
        s._txt("使用公共中继，直连时对方可见 IP。建议设置口令。",54,798,21,HINT)
        l.panel(732,311,809,480,Color("061424f5"),18,EDGE)
        l.panel(741,311,235,5,ICE,2)
        _bars(s,780,394,4,ICE)
        s._txt("加入好友房间",831,380,36,WHITE,l.headline)
        s._txt("有口令的房间，请先在左侧填写口令。",780,443,23,HINT)
        _field(s,n,"code","房间号",n.code,"输入好友分享的 12 位房间号",778,554,565)
        _button(s,n,"paste_code","粘贴",1358,554,137,69)
        _button(s,n,"join","加入房间",778,682,717,80,true)
        return
    _button(s,n,"host","创建房间",52,430,565,75,true)
    s._line(Vector2(54,534),Vector2(616,534),EDGE)
    _field(s,n,"address","房主地址",n.address,"例如  192.168.1.12:27860",52,591,565)
    _button(s,n,"join","加入房间",52,680,565,70)
    s._txt("跨网络直连需要能访问房主的地址和端口。",56,792,21,HINT)
    l.panel(732,239,809,552,Color("051732ed"),18,EDGE)
    l.panel(741,239,235,5,ICE,2)
    _bars(s,773,311,4,ICE)
    s._txt("同网房间",821,297,34,WHITE,l.headline)
    s._txt("自动刷新",1510,301,20,HINT,s.bold,2)
    s._line(Vector2(771,346),Vector2(1502,346),EDGE)
    if n.rooms.is_empty():
        var pulse:=float(Time.get_ticks_msec()%1900)/1900.
        var center:=Vector2(1136,466)
        for i in 3:
            var phase:=fmod(pulse+i/3.,1.)
            s.draw_arc(center,37.+46.*phase,.0,TAU,72,Color(ICE,.6*(1.-phase)),2.5,true)
        l.icon(15,center.x,center.y,54,ICE)
        s._txt("正在寻找同一局域网中的房主",1136,582,27,WHITE,s.bold,1)
        s._txt("也可以在左侧粘贴好友的地址，直接加入。",1136,637,21,HINT,s.text_font,1)
    else:
        var first:=clampi(n.offset,0,n.rooms.size()-1)
        for i in range(first,mini(first+PAGE,n.rooms.size())):
            var room:Dictionary=n.rooms[i]
            var y:float=360.+86.*(i-first)
            var enabled:bool=not room.playing and room.count<12
            var hot:bool=enabled and _hot(s,n,"lan_"+str(i),Rect2(765,y,741,77))
            l.panel(765,y,741,77,Color("1a4d82") if hot else Color("102c50"),10,WHITE if hot else Color.TRANSPARENT)
            if room.locked:l.icon(0,801,y+38,28,GOLD)
            else:l.icon(15,801,y+38,28,ICE)
            s._txt(_fit(s,room.label,345,23),833,y+22,23,WHITE,s.bold)
            s._txt("%s:%d"%[room.address,room.port],833,y+54,19,HINT,s.digits)
            s._txt("%d / 12"%room.count,1264,y+39,24,WHITE,s.digits,1)
            var status:="比赛中" if room.playing else "已满" if not enabled else "加入"
            s._txt(status,1401,y+38,23,ICE if enabled else HINT,s.bold,1)
            if enabled:l.icon(8,1463,y+39,24,ICE)
        if n.rooms.size()>PAGE:
            _button(s,n,"prev","上一页",769,716,132,54,false,first>0)
            _button(s,n,"next","下一页",1371,716,132,54,false,first+PAGE<n.rooms.size())
            s._txt("%d – %d  /  %d"%[first+1,mini(n.rooms.size(),first+PAGE),n.rooms.size()],1136,743,22,WHITE,s.digits,1)
        else:s._txt("有锁标志的房间需要先在左侧填写口令。",777,744,20,HINT)

func _connecting(s,n)->void:
    s.lobby.panel(411,265,778,369,Color("061834fa"),23,EDGE)
    var theta:=float(Time.get_ticks_msec()%1350)*TAU/1350.
    s.draw_arc(Vector2(800,346),35,theta,theta+4.7,48,ICE,4,true)
    s.lobby.icon(15,800,346,43,WHITE)
    s._txt("正在创建房间" if n.opening else "正在连接房主",800,430,35,WHITE,s.lobby.headline,1)
    s.lobby._value(n.stage if n.internet else n.address,800,483,640,23,HINT,s.bold)
    _button(s,n,"cancel","取消连接",660,536,280,65)

func _seat(s,n,x:float,y:float,slot:int,id:int)->void:
    var l=s.lobby
    var blue:=slot<6
    var tint:=ICE if blue else RED
    var mine:bool=id>0 and id==n.me
    var hot:bool=id==0 and _hot(s,n,"slot_"+str(slot),Rect2(x,y,727,64))
    var bg:=Color("174983") if blue else Color("75243e")
    var row:=Color("122d50f4") if blue else Color("2a213af4")
    var edge:=GOLD if mine else WHITE if hot else Color.TRANSPARENT
    l.panel(x,y,727,64,bg if hot or id>0 else row,8,edge)
    var cy:=y+32
    if mine:l.panel(x,y,15,64,GOLD,8)
    s.draw_texture_rect(l.SHIRT if blue else l.LIBERO,Rect2(x+18,y+6,52,52),false,WHITE if blue else Color("ff4148"))
    s._txt(str(Roster.number(slot)),x+44,cy+1,22,WHITE,l.jersey_font,1)
    s._txt(Roster.job(slot),x+84,cy,21,tint,s.bold)
    s._txt(Roster.player_name(slot),x+148,cy,23,WHITE,s.bold)
    s._line(Vector2(x+249,y+16),Vector2(x+249,y+48),Color("7ca2cc65"))
    if id==0:
        s._txt("电脑",x+273,cy,22,HINT,s.bold)
        s._txt("选择位置",x+651,cy,21,WHITE if hot else tint,s.bold,1)
        return
    var m:Dictionary=n.members[id]
    if mine:
        s._rect(x+271,y+17,43,30,GOLD,4)
        s._txt("我",x+292,cy,19,INK,s.bold,1)
    s._txt(_fit(s,m.name,168 if mine else 214,22),x+(325 if mine else 273),cy,22,WHITE,s.bold)
    var delay:int=m.ping
    if id!=1 and delay>=0:
        var quality:=GREEN if delay<=80 else GOLD if delay<=150 else RED
        _bars(s,x+501,cy+9,4 if delay<=45 else 3 if delay<=80 else 2 if delay<=150 else 1,quality)
        s._txt("%d ms"%mini(999,delay),x+542,cy,18,quality,s.digits)
    var status:="房主" if id==1 else "已准备" if m.ready else "未准备"
    s._txt(status,x+659,cy,21,GOLD if id==1 else GREEN if m.ready else HINT,s.bold,1)

func _team(s,n,team:int,seats:Dictionary)->void:
    var x:=48.+777.*team
    var l=s.lobby
    var tint:=ICE if team==0 else RED
    var dark:=Color("0a3898") if team==0 else Color("911a3c")
    var mid:=Color("1769ec") if team==0 else Color("d32b42")
    l.panel(x-6,196,739,82,dark,16)
    l.panel(x+4,196,302,82,mid,16)
    for i in 3:l.panel(x+207+i*25,196,56-i*6,82,Color(WHITE,.1),38-i*4)
    l.panel(x+10,196,723,4,tint,1)
    s.draw_texture_rect(l.HOME if team==0 else AWAY,Rect2(x+23,201,72,72),false)
    s._txt("农林" if team==0 else "浙大",x+111,236,37,WHITE,l.headline)
    var count:=0
    for row in 6:
        var slot:int=Roster.ORDER[row]+6*team
        var id:int=seats.get(slot,0)
        if id>0:count+=1
        _seat(s,n,x,286.+row*70.,slot,id)
    s._txt("%d / 6 人"%count,x+215,237,21,WHITE,s.bold)
    if n.page=="end":
        var won:bool=n.score[team]>n.score[1-team]
        s._txt("%02d"%n.score[team],x+345,235,47,GOLD if won else WHITE,l.italic,1)
        s._txt("胜利" if won else "落败",x+409,236,22,GOLD if won else WHITE,s.bold,1)
    var key:="level_"+str(team)
    var editing:bool=n.hosting and n.focus==key
    var hot:bool=n.hosting and _hot(s,n,key,Rect2(x+460,209,249,56))
    var value:String=n.level_text if editing else str(n.levels[team])
    if not editing and n.levels[team]==0:value="基础"
    l.panel(x+460,209,249,56,Color("132e4e") if hot else Color("081a39dd"),9,GOLD if editing else WHITE if hot else tint)
    s._txt("等级",x+484,236,22,WHITE,s.bold)
    if editing and Time.get_ticks_msec()%1000<620:value+="|"
    s._txt(value,x+598,235,27,GOLD if editing else tint,s.digits if value!="基础" else s.bold,1)
    if n.hosting:
        s._line(Vector2(x+654,221),Vector2(x+654,253),EDGE)
        s._txt("改",x+680,236,20,WHITE,s.bold,1)
    else:l.icon(0,x+674,236,21,HINT)

func _rule_choice(s,n,key:String,label:String,x:float,width:float,on:bool)->void:
    var hot:bool=n.hosting and _hot(s,n,key,Rect2(x,740,width,65))
    var edge:=WHITE if hot else ICE if on else EDGE
    s.lobby.panel(x,740,width,65,Color("15477d") if on else Color("193b60") if hot else INK,8,edge)
    if on:s.lobby.panel(x,800,width-8,5,ICE,2)
    s.lobby._value(label,x+width*.5,771,width-17.,22,ICE if on else WHITE,s.bold)

func _room(s,n)->void:
    var l=s.lobby
    var seats:={}
    var ready:=0
    for id in n.members:
        var member:Dictionary=n.members[id]
        seats[member.slot]=id
        if id==1 or member.ready:ready+=1
    var edge:Vector2=s.origin/s.unit
    s._rect(-edge.x,94,1600+2*edge.x,86,Color("071831ed"),0)
    if n.internet:
        s._txt("房间号",53,136,24,HINT,s.bold)
        l._value(n.invite,157,136,462,40,ICE,s.bold,0)
        _button(s,n,"copy","复制房间号",645,106,225,58,true)
    else:
        s._txt("房主地址",53,136,21,HINT,s.bold)
        l._value(n.invite,170,137,382,27,ICE,s.digits,0)
        _button(s,n,"copy","复制地址",577,109,159,54)
        if n.hosting and n.addresses.size()>1:_button(s,n,"ip","换地址",751,109,132,54)
    if n.locked:
        l.icon(0,928,136,24,GOLD)
        s._txt("口令  "+n.pin if n.hosting else "已设口令",952,136,22,GOLD,s.bold)
    else:s._txt("免口令",925,136,22,HINT,s.bold)
    s._txt("点击电脑位置加入，空位由电脑补齐",1542,136,22,WHITE,s.bold,2)
    _team(s,n,0,seats)
    _team(s,n,1,seats)
    s._rect(-edge.x,719,1600+2*edge.x,114,Color("061831fa"),0)
    s._txt("赛制",53,770,23,HINT,s.bold)
    for i in 3:
        var goal:int=[5,11,25][i]
        _rule_choice(s,n,"goal_"+str(goal),"%d 分"%goal,125.+122.*i,111,goal==n.goal)
    if n.hosting:
        _rule_choice(s,n,"base","双方基础",514,139,n.levels[0]==0 and n.levels[1]==0)
        _rule_choice(s,n,"max","双方 99999",662,149,n.levels[0]==99999 and n.levels[1]==99999)
        _rule_choice(s,n,"equal","浙大同步农林",820,164,false)
    else:s._txt("双方等级由房主分别设置",744,771,23,HINT,s.bold,1)
    s._txt("就绪  %d / %d"%[ready,n.members.size()],1087,772,22,WHITE,s.bold,1)
    if n.hosting:
        var start:bool=n.can_start()
        var label:="再来一局" if n.page=="end" else "开始比赛"
        if n.members.size()==1:label="单人开赛"
        elif not start:label="等待全员准备"
        _button(s,n,"start",label,1185,737,367,70,true,start)
    else:
        var mine:Dictionary=n.members.get(n.me,{})
        var pending:bool=mine.get("ready",false)
        _button(s,n,"ready","取消准备" if pending else "准备再战" if n.page=="end" else "准备",1185,737,367,70,not pending)

func draw(s,n)->void:
    var l=s.lobby
    var edge:Vector2=s.origin/s.unit
    var room:bool=n.page in ["room","end"]
    s._rect(-edge.x,-edge.y,1600+2*edge.x,900+2*edge.y,Color("041127aa") if room or n.page=="connecting" else Color("05152941"),0)
    s._rect(-edge.x,-edge.y,1600+2*edge.x,94+edge.y,Color("04142efb"),0)
    s.draw_texture_rect(l.BRAND,Rect2(34,15,88,64),false)
    s._txt("巅峰排球",127,45,37,WHITE,l.headline)
    s._txt("6V6",291,46,35,GOLD,l.italic)
    l.panel(398,0,245,94,Color("173765"),21)
    l.panel(398,88,224,6,GOLD,2)
    var title:="赛后房间" if n.page=="end" else "对战房间" if room else "联机大厅"
    s._txt(title,519,45,28,GOLD,s.bold,1)
    if n.page=="browse":
        _button(s,n,"offline","单机模式",1193,18,179,58)
        _button(s,n,"exit","退出",1392,18,158,58)
        _browse(s,n)
    elif n.page=="connecting":_connecting(s,n)
    elif room:
        s._txt("在线  %d / 12"%n.members.size(),703,45,24,ICE,s.bold)
        s._txt("电脑补位  %d 人"%(12-n.members.size()) if n.members.size()<12 else "全员真人",960,45,22,HINT,s.bold)
        if n.internet:l._value(n.via,1236,45,190,21,ICE,s.bold)
        _button(s,n,"leave","离开房间",1356,18,191,58)
        _room(s,n)
    s._rect(-edge.x,833,1600+2*edge.x,67+edge.y,Color("031027fa"),0)
    s._line(Vector2(-edge.x,833),Vector2(1600+edge.x,833),EDGE)
    var hint:="同一局域网自动搜房。与好友一同使用相同版本即可加入。"
    if n.internet:hint="房间号不区分大小写，可直接粘贴。请与好友使用相同版本。"
    if room:
        hint="点击队名旁的等级可分别输入 0–99999，0 为基础等级。空位自动由电脑补齐。" if n.hosting else "房主决定双方等级。选择位置后点准备，比赛中只能切换到己方电脑球员。"
    if n.page=="connecting":hint="正在申请房间号…" if n.opening else "正在等待房主回应…"
    var message:String=n.message if n.message!="" else hint
    s.draw_circle(Vector2(61,866),6,ICE if n.message=="" else GOLD)
    l._value(message,84,865,1449,22,WHITE if n.message!="" else HINT,s.bold,0)

