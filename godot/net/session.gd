extends RefCounted
## Room coordinator. Lobby state and match inputs are disjoint protocols.
const Rooms=preload("res://net/room_link.gd")
const Wire=preload("res://net/link.gd")
const Court=preload("res://net/court.gd")
const Frame=preload("res://net/frame.gd")
const Protocol=preload("res://net/protocol.gd")
var wire=Wire.new()
var mirror=preload("res://net/mirror.gd").new()
var ui=preload("res://net/room_ui.gd").new()
var hud=preload("res://net/net_hud.gd").new()
var controls=preload("res://net/input.gd").new()
var g
var page:=""
var message:=""
var nickname:=""
var address:=""
var pin:=""
var focus:=""
var level_text:=""
var rooms:Array=[]
var offset:=0
var members:={}
var me:=0
var hosting:=false
var invite:=""
var internet:=false
var opening:=false
var code:=""
var stage:=""
var via:=""
var _directory_ok:=true
var addresses:=PackedStringArray()
var adapter:=0
var port:=Wire.GAME_PORT
var locked:=false
var goal:=5
var levels:=[0,0]
var score:=[0,0]
var revision:=0
var round_id:=0
var owners:={}
var ping:=0
var countdown:=.0
var pace:=1.
var help_mode:=0
var route:=0
var suggested:=-1
var asked:=false
var marker:=Vector3.INF
var menu:=false
var confirm_leave:=false
var aim_revision:=0
var contacts:=0
var mine:=0
var court
var _world:SubViewport
var _timers:={}
var _rates:={}
var _seen:={}
var _pulse_at:=0
var _sequence:=0
var _deadline:=0
var _refresh:=0
var _input_due:=.0
var _last_frame:=0
var _home:=9
var _solo_help:=0
var _solo_mode:="match"
var _solo_goal:=5
var _solo_camera:=false
var _solo_look:=true
var _solo_audio:=true
var _notice_until:=0

func open(game)->void:
    if page!="":return
    g=game
    internet=not g.test_run and (Rooms.installed() or (OS.has_feature("online28") and OS.get_name()=="Windows"))
    _home=g.jersey
    _solo_help=g.assist.style
    _solo_mode=g.mode
    _solo_goal=g.goal
    _solo_camera=g.third_person
    _solo_look=g.follow_ball
    _solo_audio=g.sound_on
    if nickname=="":nickname="球友%03d"%(Time.get_ticks_usec()%1000)
    controls.setup(g)
    browse("")

func notice(line:String,duration:=3300)->void:
    message=line
    _notice_until=Time.get_ticks_msec()+duration

func _restore_solo()->void:
    g.phase="menu"
    g.mode=_solo_mode
    g.jersey=_home
    g.goal=_solo_goal
    g.third_person=_solo_camera
    g.follow_ball=_solo_look
    g.assist.choose(_solo_help)
    g.sound_on=_solo_audio
    g.audio.set_enabled(g.sound_on)
    g.networked=false
    for p in g.athletes:
        p.set_training(0,0,0,0)
        p.human=false
        p.sprinting=false
    g.stamina.reset(false)
    g.tactics.begin(false)
    g.cpu.reset()
    g.show_menu()

func _stop_match()->void:
    controls.release_field(self)
    controls.reset()
    if is_instance_valid(_world):
        _world.queue_free()
        _world=null
    court=null
    Engine.time_scale=1.
    menu=false
    confirm_leave=false
    pace=1.
    if g.networked:_restore_solo()
    g.pause_panel="online"
    g.screen.selected=""
    g._capture_mouse(false)

func disconnect_all()->void:
    wire.close()
    _timers.clear()
    _rates.clear()
    _seen.clear()
    _pulse_at=0
    members.clear()
    owners.clear()
    hosting=false
    opening=false
    invite=""
    via=""
    stage=""
    _directory_ok=true
    me=0
    locked=false
    _deadline=0
    round_id=0
    revision=0
    ping=0
    _stop_match()

func shutdown()->void:
    wire.close()
    controls.release_field(self)
    Engine.time_scale=1.
    if is_instance_valid(_world):_world.queue_free()
    _world=null
    court=null

func browse(line:String)->void:
    if page in ["room","end","play","connecting"]:pin=""
    disconnect_all()
    wire=Wire.new()
    page="browse"
    g.pause_panel="online"
    g.upgrading=false
    g.preview_drag=false
    g.preview_action=false
    g.pad.reset()
    g.skill_repeat.finish(g)
    g.screen.hitboxes.clear()
    g.human.visible=false
    if not internet and not g.test_run:wire.set_discovery(true)
    rooms=wire.rooms
    offset=0
    notice(line,6000)

func offline()->void:
    disconnect_all()
    pin=""
    page=""
    _restore_solo()

func draw(s)->void:
    if page=="play":hud.draw(s,self)
    else:ui.draw(s,self)

func can_start()->bool:
    if not hosting or page not in ["room","end"] or members.is_empty():return false
    for id in members:
        if id!=1 and not members[id].ready:return false
    return true

func _valid_identity()->bool:
    nickname=Protocol.clean(nickname)
    if nickname=="":
        notice("先给自己取个昵称")
        controls.edit(self,"nickname")
        return false
    if not Protocol.pin_ok(pin):
        notice("口令填 4 位数字，也可以留空")
        controls.edit(self,"pin")
        return false
    return true

func _mode(wan:bool)->void:
    if internet==wan:return
    if wan and OS.get_name()=="macOS" and not Rooms.installed():
        notice("这台 Mac 可使用局域网或直连。房间号功能需要匹配的联机组件。",6000)
        return
    internet=wan
    pin=""
    browse("")

func _paste_code()->void:
    if not internet or not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):return
    var candidate:=Rooms.normalize(DisplayServer.clipboard_get().left(80))
    if candidate=="":
        notice("剪贴板里没有有效的 12 位房间号")
        return
    code=candidate
    notice("已粘贴房间号，点击加入房间即可")

func _start_online(create:bool)->void:
    if not create:
        var normalized:=Rooms.normalize(code)
        if normalized=="":
            notice("请填写 12 位房间号，不含数字 0、1 和字母 I、O")
            controls.edit(self,"code")
            return
        code=normalized
    wire.close()
    wire=Rooms.new()
    opening=create
    invite="" if create else code
    stage="正在启动联机组件…"
    var problem:String=wire.start(create,invite)
    if problem!="":
        browse(problem)
        return
    page="connecting"
    g.screen.selected=""
    g.screen.hitboxes.clear()
    _deadline=Time.get_ticks_msec()+58000
    notice("")

func host()->void:
    if page!="browse" or not _valid_identity():return
    if internet:
        _start_online(true)
        return
    if wire.start_host(port,g.test_run)!=OK:
        browse("创建失败。请检查是否已有房间使用 UDP %d。"%port)
        return
    _become_host("")

func _become_host(shared:String)->void:
    _deadline=0
    opening=false
    me=1
    hosting=true
    members={1:{"name":nickname,"slot":3,"ready":true,"ping":0}}
    locked=pin!=""
    adapter=0
    if internet:
        addresses=PackedStringArray()
        invite=shared
        via="等待好友"
    else:
        addresses=wire.local_addresses()
        invite=addresses[0]+":"+str(port)
    score=[0,0]
    revision=1
    page="room"
    g.screen.selected=""
    g.screen.hitboxes.clear()
    if internet:notice("复制房间号发给好友。房主可分别设置两队 0 至 99999 级。",5500)
    else:notice("把房主地址发给朋友。点击两边的等级框，可分别设置 0 至 99999 级。",5500)
    _refresh=0

func join()->void:
    if page!="browse" or not _valid_identity():return
    if internet:
        _start_online(false)
        return
    address=address.strip_edges()
    if wire.join_host(address,port)!=OK:
        browse("地址格式有误。请粘贴房主的 IPv4 地址，可带端口号。")
        controls.edit(self,"address")
        return
    page="connecting"
    g.screen.hitboxes.clear()
    invite=address if ":" in address else address+":"+str(port)
    _deadline=Time.get_ticks_msec()+9000
    g.screen.selected=""
    notice("")

func _send(id:int,body:Dictionary,ordered:=true)->void:
    wire.send(id,Protocol.encode(body),ordered)

func _distribute(bytes:PackedByteArray,ordered:=true)->void:
    for id in members:
        if id!=1:wire.send(id,bytes,ordered)

func _broadcast()->void:
    if hosting:_distribute(Protocol.encode(Protocol.room(self)))

func _change_rules(next_goal:int,next_levels:Array)->void:
    if not hosting or page not in ["room","end"] or next_goal not in Protocol.GOALS:return
    if goal==next_goal and levels==next_levels:return
    for level in next_levels:
        if not Protocol.integer(level,0,Protocol.MAX_LEVEL):return
    goal=next_goal
    levels=next_levels.duplicate()
    revision+=1
    for id in members:members[id].ready=id==1
    notice("规则已更新，等待队员重新准备")
    _broadcast()

func apply_level(side:int,value:int)->void:
    if side not in [0,1]:return
    var new_levels:=levels.duplicate()
    new_levels[side]=value
    _change_rules(goal,new_levels)

func _taken(slot:int)->bool:
    for m in members.values():
        if m.slot==slot:return true
    return false

func _assign()->int:
    var blue:=0
    for m in members.values():
        if m.slot<6:blue+=1
    var team:=1 if blue*2>=members.size() else 0
    for pass_id in 2:
        for index in [3,1,4,0,2,5]:
            var uid:int=index+6*team
            if not _taken(uid):return uid
        team=1-team
    return -1

func _seat(id:int,slot:int)->void:
    if not hosting or not members.has(id) or page not in ["room","end"] or slot not in range(12):return
    if _taken(slot):
        if id!=1:_send(id,{"k":"busy"})
        return
    members[id].slot=slot
    members[id].ready=id==1
    notice("已更新双方阵容",1300)
    _broadcast()

func _reject(id:int,reason:String)->void:
    _send(id,{"k":"reject","why":reason})
    wire.kick(id)
    _timers.erase(id)
    _rates.erase(id)

func _lost(id:int)->void:
    _seen.erase(id)
    _timers.erase(id)
    _rates.erase(id)
    if not members.has(id):return
    var who:String=members[id].name
    members.erase(id)
    if page=="play" and court!=null:court.remove_peer(id)
    notice(who+(" 已离线，电脑接管" if page=="play" else " 已离开房间"))
    _broadcast()

func _guest_packet(id:int,d:Dictionary)->void:
    if not members.has(id):
        if not _timers.has(id):return
        if d.get("k")!="hello" or not Protocol.integer(d.get("v"),Protocol.PROTOCOL,Protocol.PROTOCOL):
            _reject(id,"版本不一致，请使用同一版联机包")
            return
        if page not in ["room","end"]:
            _reject(id,"正在比赛，请等待本局结束")
            return
        if members.size()>=12:
            _reject(id,"房间已满，最多 12 人")
            return
        var name:=Protocol.clean(d.get("name"))
        if name=="" or not Protocol.pin_ok(d.get("pin")) or (locked and d.pin!=pin):
            _reject(id,"口令错误，请重新输入 4 位口令")
            return
        var free:=_assign()
        if free<0 or id>65535:
            _reject(id,"房间已满")
            return
        _timers.erase(id)
        members[id]={"name":name,"slot":free,"ping":-1,"ready":false}
        notice(name+" 加入房间")
        _broadcast()
        return
    if page=="play":
        if d.get("k")=="in" and court!=null:
            var request:=Protocol.command(d,round_id)
            if not request.is_empty():court.feed(id,request)
        return
    if not Protocol.integer(d.get("rev"),revision,revision):return
    if d.get("k")=="slot" and Protocol.integer(d.get("slot"),0,11):
        _seat(id,int(d.slot))
    elif d.get("k")=="ready" and d.get("on") is bool and members[id].ready!=d.on:
        members[id].ready=d.on
        if can_start():notice("全员已准备，可以开始比赛",2400)
        _broadcast()

func _host_packet(d:Dictionary)->void:
    match d.get("k"):
        "reject":
            if page=="connecting":browse(Protocol.clean(d.get("why"),46))
        "busy":notice("该位置已有玩家，请换个位置")
        "cue":
            if page=="play":Protocol.apply_cue(g,self,d)
        "note":
            if page=="play" and Protocol.integer(d.get("r"),round_id,round_id):notice(Protocol.clean(d.get("line"),48),950)
        "room":
            var next:=Protocol.roster(d,me)
            if next.is_empty() or d.rev<revision:return
            if d.page=="play" and page=="play" and (d.r!=round_id or int(d.levels[0])!=levels[0] or int(d.levels[1])!=levels[1] or d.goal!=goal):return
            if d.page=="play" and (page=="connecting" or d.r<1 or (page!="play" and d.r<=round_id)):return
            if page=="play" and d.page=="room":return
            var was:=page
            if revision>0 and d.rev!=revision and d.page!="play":notice("房主更新了规则，请核对双方等级后重新准备")
            if page=="connecting":notice("已加入房间，点击电脑位置可换队或换人")
            if page=="play" and next.size()<members.size():notice("有队员离开，电脑已接管")
            members=next
            if internet:_seen[1]=Time.get_ticks_msec()
            revision=int(d.rev)
            round_id=int(d.r)
            goal=int(d.goal)
            levels=[int(d.levels[0]),int(d.levels[1])]
            locked=d.locked
            _deadline=0
            if d.page!="play":score=[int(d.score[0]),int(d.score[1])]
            if was!=d.page:
                g.screen.hitboxes.clear()
                if d.page=="play":_launch()
                else:
                    if was=="play":
                        _stop_match()
                        notice("本局结束。可以换队、调整等级，再来一局。")
                    page=d.page
                    g.screen.selected=""

func _receive(id:int,blob:PackedByteArray,now:int)->void:
    if blob.is_empty():return
    if hosting:
        var bucket:Array=_rates.get(id,[now,0])
        if now-bucket[0]>=1000:bucket=[now,0]
        bucket[1]+=1
        _rates[id]=bucket
        if bucket[1]> (135 if page=="play" else 24):return
        var input:=Protocol.decode(blob)
        _guest_packet(id,input)
        if internet and members.has(id) and not input.is_empty():_seen[id]=now
    elif blob[0]==Frame.SIGN:
        if page=="play" and mirror.receive(g,self,blob):_last_frame=now
    else:_host_packet(Protocol.decode(blob))

func _poll(now:int)->void:
    for ev in wire.poll():
        if ev.type=="stage" and page=="connecting":
            stage=ev.line
        elif ev.type=="hosted" and page=="connecting" and opening:
            _become_host(ev.code)
        elif ev.type=="directory" and hosting:
            _directory_ok=ev.state=="ok"
            if _directory_ok:notice("房间号已恢复，可以邀请好友")
            else:notice("房间号暂时无法刷新，已进房的队员可继续比赛",5500)
        elif ev.type=="connect":
            if hosting:_timers[ev.id]=now+(9000 if internet else 4000)
            elif page=="connecting":
                if internet:
                    stage="已连接，等待房主确认…"
                    _deadline=now+13000
                me=wire.own_id
                _send(1,{"k":"hello","v":Protocol.PROTOCOL,"name":nickname,"pin":pin})
        elif ev.type=="packet":
            # Late motion datagrams must not consume the lobby action budget
            # when the teams are selecting seats for the next set.
            if page!="play" and ev.get("fast",false):continue
            _receive(ev.id,ev.data,now)
        elif ev.type=="disconnect" and hosting:_lost(ev.id)
        elif ev.type in ["disconnect","failed"]:
            if page!="browse":
                var reason:String=ev.get("line","连接失败，请核对地址、端口及网络")
                if ev.type=="disconnect":reason="房主已离线或房间已解散"
                browse(reason)
            return
        if page=="browse":return
    if _deadline>0 and now>=_deadline:
        browse("联机超时，请检查网络和房间号后重试" if internet else "房主没有回应，请核对地址或确认房间仍开放")
        return
    if internet and page in ["room","end","play"]:
        via=wire.route_text(members) if _directory_ok else "房间号重连中"
        # QUIC stays alive independently of the game. Reclaim seats even if
        # the player process hangs while its helper is still responsive.
        if hosting:
            for id in _seen.keys():
                if now-_seen[id]>15000:
                    wire.kick(id)
                    _lost(id)
        elif page!="play":
            if now-_seen.get(1,now)>15000:
                browse("房主长时间无响应，请确认房间仍开放")
                return
            if now>=_pulse_at:
                _send(1,{"k":"pulse","rev":revision})
                _pulse_at=now+2000
    if hosting:
        for id in _timers.keys():
            if now>=_timers[id]:_reject(id,"连接超时，请重试")
        if not internet and not g.test_run:wire.advertise(members[1].name+" 的球场",members.size(),page=="play",locked)
        if now>=_refresh:
            for id in members:
                if id!=1:members[id].ping=mini(999,wire.ping(id))
            if page!="play" and members.size()>1:_broadcast()
            _refresh=now+1200
    elif page in ["play","end","room"]:
        ping=wire.ping(1)
        if page=="play":
            if now-_last_frame>10000:browse("同步超时，本局由电脑接管。请在本局结束后重新加入。")
            elif now-_last_frame>1100:notice("等待房主同步…",550)

func _launch()->void:
    controls.release_field(self)
    controls.reset()
    g.screen.selected=""
    page="play"
    _rates.clear()
    aim_revision=0
    _sequence=0
    _input_due=.0
    owners.clear()
    for id in members:owners[members[id].slot]=id
    score=[0,0]
    contacts=0
    mine=0
    route=0
    help_mode=0
    suggested=-1
    asked=false
    countdown=Court.START_DELAY
    marker=Vector3.INF
    notice("")
    _last_frame=Time.get_ticks_msec()
    if hosting and internet:
        for id in _seen:_seen[id]=_last_frame
    if hosting:
        _world=SubViewport.new()
        _world.own_world_3d=true
        _world.render_target_update_mode=SubViewport.UPDATE_DISABLED
        g.add_child(_world)
        court=Court.new()
        _world.add_child(court)
        court.start(members,goal,levels,round_id)
    mirror.begin(g,self)
    if hosting:
        _broadcast()
        _snapshot(true)

func _snapshot(ordered:bool)->void:
    var bytes:=Frame.pack(court)
    mirror.receive(g,self,bytes)
    _distribute(bytes,ordered)

func _finish()->void:
    score=court.score.duplicate()
    _stop_match()
    page="end"
    _rates.clear()
    revision+=1
    for id in members:members[id].ready=id==1
    notice("本局结束。可以换队、调整等级，再来一局。")
    _broadcast()

func _events()->void:
    var reliable:=[]
    for event in court.events:
        var d:=Protocol.cue(court,event)
        if not d.is_empty():reliable.append(d)
    if not reliable.is_empty() or court.local_tick%3==0 or not court.events.is_empty():
        _snapshot(not reliable.is_empty() or not court.events.is_empty())
    for d in reliable:
        _distribute(Protocol.encode(d))
        Protocol.apply_cue(g,self,d)
    court.events.clear()
    for u in court.pilots.values():
        if u.message!="":
            if u.peer==1:notice(u.message,900)
            else:_send(u.peer,{"k":"note","line":u.message,"r":round_id})
            u.message=""

func physics(dt:float)->void:
    if page!="play" or not hosting or court==null:return
    court.step(dt)
    Engine.time_scale=court.pace_scale
    if court.phase=="end":
        _finish()
        return
    _events()

func process(dt:float)->void:
    var now:=Time.get_ticks_msec()
    if now>_notice_until:message=""
    _poll(now)
    if page=="browse":
        rooms=wire.rooms
        offset=clampi(offset,0,maxi(0,4*floori((rooms.size()-1)/4.)))
    if page!="play":return
    controls.tick(self,dt)
    _input_due-=dt
    if _input_due<=0.:
        action("")
        _input_due=.025
    mirror.animate(g,self,dt)

func action(act:String,arg:int=0)->void:
    if page!="play":return
    match act:
        "view":
            g.preferences.toggle_lens(g)
            return
        "look":
            g.follow_ball=not g.follow_ball
            notice("自动追球已开启" if g.follow_ball else "自动追球已关闭")
            return
        "assist":arg=(help_mode+1)%3
        "route":arg=posmod(arg,6)
        "pause":
            toggle_menu()
            return
    if mirror.rally==0 or (act!="" and act not in Court.ACTIONS):return
    _sequence+=1
    var stick:Vector3=Vector3.ZERO if menu or act=="neutral" else controls.movement(self)
    var d:={"k":"in","r":round_id,"seq":_sequence,"uid":g.active,"rally":mirror.rally,"act":act,"arg":arg,
        "x":snappedf(stick.x,.0001),"z":snappedf(stick.z,.0001),"sprint":not menu and controls.sprinting(),
        "aim":aim_revision,"yaw":snappedf(g.shot_yaw,.00001),"pitch":snappedf(g.shot_pitch,.00001)}
    if hosting:court.feed(me,d)
    else:_send(1,d,act!="")

func toggle_menu()->void:
    if page!="play":return
    if confirm_leave:
        confirm_leave=false
        return
    menu=not menu
    controls.reset()
    g._capture_mouse(not menu)
    g.screen.selected=""
    if menu:action("neutral")

func choose(key:String)->void:
    if page=="play":
        if key=="resume":toggle_menu()
        elif key=="leave":confirm_leave=true
        elif key=="confirm_leave" and confirm_leave:browse("已解散房间" if hosting else "已离开房间")
        elif key=="cancel_leave":confirm_leave=false
        elif key in ["view","assist"]:action(key)
        elif key.begins_with("slot_"):
            action("slot",key.substr(5).to_int())
            if menu:toggle_menu()
        return
    if key in ["pin","nickname","code" if internet else "address"] and page=="browse":
        controls.edit(self,key)
        return
    if hosting and key in ["level_0","level_1"]:
        controls.edit(self,key)
        return
    controls.release_field(self,true)
    if page=="browse":
        match key:
            "wan":_mode(true)
            "lan":_mode(false)
            "paste_code":_paste_code()
            "host":host()
            "join":join()
            "offline":offline()
            "exit":g.shutdown()
            "prev":offset=maxi(0,offset-4)
            "next":
                if offset+4<rooms.size():offset+=4
        if not internet and key.begins_with("lan_"):
            var index:=key.substr(4).to_int()
            if index>=0 and index<rooms.size():
                var item:Dictionary=rooms[index]
                address=item.address+":"+str(item.port)
                if not item.locked:pin=""
                if item.locked and pin=="":
                    notice("这个房间有口令。输入 4 位口令后，点击加入房间。")
                    controls.edit(self,"pin")
                else:join()
    elif page=="connecting":
        if key=="cancel":browse("已取消连接")
    elif page in ["room","end"]:
        if key=="leave":browse("已离开房间")
        elif key=="copy":
            if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
                DisplayServer.clipboard_set(invite)
                if internet:notice("房间号已复制，口令需单独告诉好友" if locked else "房间号已复制，发给好友即可")
                else:notice("已复制房主地址，口令需另行告知好友")
        elif key.begins_with("slot_"):
            var slot:=key.substr(5).to_int()
            if hosting:_seat(1,slot)
            else:_send(1,{"k":"slot","slot":slot,"rev":revision})
        elif key=="ready" and not hosting:
            _send(1,{"k":"ready","on":not members[me].ready,"rev":revision})
        elif hosting:
            if key=="ip" and addresses.size()>1:
                adapter=(adapter+1)%addresses.size()
                invite=addresses[adapter]+":"+str(port)
                notice("已切换显示地址，选择与好友互通的网卡地址即可")
            elif key=="start" and can_start():
                round_id+=1
                _launch()
            elif key.begins_with("goal_"):_change_rules(key.substr(5).to_int(),levels)
            elif key=="max":_change_rules(goal,[Protocol.MAX_LEVEL,Protocol.MAX_LEVEL])
            elif key=="base":_change_rules(goal,[0,0])
            elif key=="equal":_change_rules(goal,[levels[0],levels[0]])
