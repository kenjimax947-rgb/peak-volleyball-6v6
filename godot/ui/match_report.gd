extends RefCounted
## The score and all locations below come from the referee and contact events.
## Preserve at most one highlight in addition to the ordinary last-ball replay.
const INK=Color("061326")
const WHITE=Color("f4f9ff")
const QUIET=Color("b2c7df")
const LIME=Color("deff44")
const HOME=Color("6bdcff")
const AWAY=Color("ff867a")
const LINE=Color("bbdfff2b")
const DATA_KEYS=["spike","set","dig","block","dive"]
const LABELS=["扣球","二传","垫球","拦网","鱼跃"]
var count:=[{},{}]
var scores:Array=[]
var longest:=0
var top_speed:=[.0,.0]
var best:=[]
var best_rank:=-1.
var best_index:=-1
var shot:=.0
var my_touches:={}
var mark:=.0
var tab:=0
var backup:=[]
var playing:=false

func reset()->void:
    count=[{},{}]
    my_touches={}
    scores=[]
    longest=0
    top_speed=[.0,.0]
    best=[]
    best_rank=-1.
    best_index=-1
    tab=0
    shot=.0
    mark=.0
    backup=[]
    playing=false

func touch(g,ev:Dictionary)->void:
    if g.learning or g.online_active or g.mode!="match":return
    var side:int=g.athletes[ev.id].team
    var move:String=ev.move
    count[side][move]=int(count[side].get(move,0))+1
    if move=="spike":
        var speed:float=ev.v.length()*3.6
        top_speed[side]=maxf(top_speed[side],speed)
        if g.active==ev.id:shot=maxf(shot,speed)
    if g.active==ev.id:
        my_touches[move]=int(my_touches.get(move,0))+1
        mark=maxf(mark,{"block":5.,"spike":4.,"tip":3.,"dive":4.,"set":2.,"dig":1.}.get(move,.0))

func point(g)->void:
    if g.learning or g.online_active or g.mode!="match":return
    var won:bool=g.winner==0
    var rank:float=mark+(1.6 if won else .0)+minf(17.,g.touch_total)*.27+minf(130.,shot)*.052
    if won and g.player_contact() and g.last_kind in ["spike","block","tip","serve"]:rank+=2.9
    scores.append({"score":g.score.duplicate(),"won":won,"floor":g.last_floor,
            "reason":g.outcome,"hits":g.touch_total,"rank":rank})
    if scores.size()>120:scores.pop_front()
    longest=maxi(longest,g.touch_total)
    shot=.0
    mark=.0

func remember(g)->void:
    if g.learning or g.online_active or g.mode!="match" or scores.is_empty() or g.last_rally.size()<2:return
    var row:Dictionary=scores.back()
    if row.rank>best_rank:
        best_rank=row.rank
        best_index=g.clutch.points_played(g.score)
        # Recorder samples are immutable. Never retain live player nodes.
        best=g.last_rally.duplicate()

func play_best(g)->void:
    if g.phase!="end" or g.replaying or best.size()<2:return
    backup=g.last_rally
    g.last_rally=best
    playing=true
    g.start_replay()
    if not g.replaying:restore(g)

func restore(g)->void:
    if not playing:return
    g.last_rally=backup
    backup=[]
    playing=false

func _plot(o,x:float,y:float,w:float,h:float)->void:
    # Bounded by the last 28 rallies. A long deuce still has legible markers.
    var n:=mini(28,scores.size())
    if n==0:return
    var width:=w/n
    var gap:=minf(5.,width*.16)
    for i in n:
        var row:Dictionary=scores[scores.size()-n+i]
        var good:bool=row.won
        var at:=x+width*i
        o._rect(at,y,width-gap,h,HOME if good else AWAY,3.)
        if width>31.:o._txt("得" if good else "失",at+(width-gap)*.5,y+h*.5-1.,17,INK,o.bold,1)

func _stats(o)->void:
    for i in DATA_KEYS.size():
        var key:String=DATA_KEYS[i]
        var h:int=count[0].get(key,0)
        var a:int=count[1].get(key,0)
        var y:=266.+i*57.
        o._txt(LABELS[i],1152,y,20,WHITE,o.bold,1)
        o._txt(str(h),884,y,27,HOME,o.digits,1)
        o._txt(str(a),1420,y,27,AWAY,o.digits,1)
        var largest:=float(maxi(1,maxi(h,a)))
        o._rect(917,y-5,181,10,Color("263b52"),3)
        o._rect(1206,y-5,181,10,Color("263b52"),3)
        if h>0:o._rect(1098.-181.*h/largest,y-5,181.*h/largest,10,HOME,3)
        if a>0:o._rect(1206,y-5,181.*a/largest,10,AWAY,3)
    o.lobby._rule(849,525,603)
    o._txt("最快扣球",1152,564,20,QUIET,o.bold,1)
    for team in 2:
        var value:float=top_speed[team]
        o._txt("%d km/h"%roundi(value) if value>.0 else "—",960.+384.*team,563,25,HOME if team==0 else AWAY,o.digits,1)
    o._txt("最长一球    %d 次触球"%longest,1152,621,23,WHITE,o.bold,1)

func _floor(o)->void:
    var x:=882.
    var y:=268.
    var areal:=30.
    var h:=9.*areal
    var w:=18.*areal
    o._rect(x,y,w,h,Color("214765"),2,WHITE)
    o._rect(x+6.*areal,y,6.*areal,h,Color("305475"),1)
    for z in [-3.,3.]:
        o._line(Vector2(1152.+z*areal,y),Vector2(1152.+z*areal,y+h),Color("829fba"),1.5)
    o._line(Vector2(1152,y-7.),Vector2(1152,y+h+7.),WHITE,3.)
    var outside:=0
    var absent:=0
    for row in scores:
        var floor_point:Vector3=row.floor
        if not floor_point.is_finite():
            absent+=1
            continue
        var point:=Vector2(1152.-floor_point.z*areal,403.+floor_point.x*areal)
        var inside:bool=o.g.Air.in_bounds(floor_point)
        if not inside:outside+=1
        point=point.clamp(Vector2(x-15.,y-15.),Vector2(x+w+15.,y+h+15.))
        var tint:=HOME if row.won else AWAY
        o.draw_circle(point,10.,INK,true,-1,true)
        if inside:o.draw_circle(point,7.,tint,true,-1,true)
        else:
            o._line(point-Vector2(5.,5.),point+Vector2(5.,5.),tint,3.)
            o._line(point-Vector2(-5.,5.),point+Vector2(-5.,5.),tint,3.)
    o._txt("蓝点 我方得分     红点 对方得分     × 出界",1152,586,21,WHITE,o.bold,1)
    var desc:="出界 %d 球    无落点 %d 球"%[outside,absent]
    if scores.size()==120:desc+="    最近 120 球"
    o._txt(desc,1152,628,19,QUIET,o.text_font,1)

func _mine(o)->void:
    var g=o.g
    var rows:=[
        ["扣球触球",str(my_touches.get("spike",0))+" 次","最高球速",str(roundi(g.top_spike))+" km/h" if g.top_spike>0. else "—"],
        ["垫球 / 鱼跃","%d / %d"%[my_touches.get("dig",0),my_touches.get("dive",0)],"拦网得分","%d 球"%g.block_points],
        ["二传出手","%d 次"%g.tactics.deliveries,"配合成功","%d 次"%g.tactics.connections],
        ["空中击球","%d 次"%g.airborne_hits,"挥空","%d 次"%g.missed_swings],
    ]
    for i in rows.size():
        var y:=265.+i*71.
        for j in 2:
            var x:=852.+j*315.
            o._txt(rows[i][j*2],x,y,20,QUIET,o.bold)
            o._txt(rows[i][j*2+1],x+272.,y,25,WHITE,o.bold,2)
        o.lobby._rule(850,y+33,598)
    var advice:="切到落点分布，找出对手反复进攻的空当。"
    if g.missed_swings>0:advice="挥空时先看球到没到击球窗，起跳后再挥臂。"
    elif g.top_spike>0.:advice="起跳后瞄准两名后卫之间，避开网前拦网。"
    elif g.tactics.deliveries>0:advice="试着把球分给不同攻手，拉开对手的拦网。"
    elif my_touches.get("dig",0)>0:advice="接发球时先移到球后，再把球送到二传手前方。"
    o._rect(846,550,602,100,Color("12314f"),8)
    var read:String="教练建议"
    if g.cpu.rival.reads>0:
        read="对手压防 %d 次   ·   我方变线 %d 次"%[g.cpu.rival.reads,g.cpu.rival.switches]
        advice="对方前压时打深，连防底线时用右键轻吊。"
        if g.cpu.rival.press!="":advice="对方"+g.cpu.rival.label()+"，"+g.cpu.rival.hint()+"。滚轮或 1 / 2 / 3 可以选进攻方向。"
    o._txt(read,868,576,19,LIME,o.bold)
    o.lobby._value(advice,868,617,560,21,WHITE,o.bold,0)

func draw(o)->void:
    var g=o.g
    var l=o.lobby
    var t=g.tour
    var won:bool=g.score[0]>g.score[1]
    var hero:Color=LIME if won else AWAY
    var champ:bool=t.cleared==t.SCHOOLS.size() if t.open_all else t.stage==t.SCHOOLS.size()-1
    var title:="全省通关" if won and champ else "挑战成功" if won else "本场落败"
    var cup:bool=g.clutch.playing
    if cup:title=g.clutch.result_label()
    var stage:int=g.court_stage()
    o.draw_rect(Rect2(-o.origin/o.unit,o.size/o.unit),Color("010919cb"))
    o._rect(89,65,1422,771,Color("081829fa"),17,Color("527590"))
    l.panel(143,65,244,6,hero,2)
    o._line(Vector2(796,110),Vector2(796,788),LINE,2.)
    var context:String=g.clutch.opening_note() if cup else "第 %02d 关"%(stage+1)
    l._value(context+"    /    "+t.school(stage),150,128,580,23,HOME,o.bold,0)
    o._txt(title,139,214,75,WHITE,l.headline)
    l.panel(142,281,302,110,Color("104eb3"),17.)
    l.panel(458,281,290,110,Color("ae2a48"),17.)
    o.draw_texture_rect(l.HOME,Rect2(166,301,69,69),false)
    o.draw_texture_rect(t.crest(stage),Rect2(628,293,87,87),false)
    o._txt("%02d"%g.score[0],332,333,81,WHITE,l.italic,1)
    o._txt("%02d"%g.score[1],545,333,81,WHITE,l.italic,1)
    o._txt("农林",284,422,24,HOME,o.bold,1)
    l._value(t.opponent(stage),602,422,282,24,AWAY,o.bold)
    _plot(o,151,464,589,26.)
    o._txt("逐球得失" if scores.size()<=28 else "最近 28 球",150,521,19,QUIET,o.text_font)
    o._txt("本场 %d 球   ·   %d 分制"%[g.clutch.points_played(g.score),g.goal],736,521,20,QUIET,o.bold,2)
    o._rect(147,560,589,92,Color("102c47"),8)
    var n:int=g.reward_jersey()
    l.portrait(n,Rect2(159,568,76,76))
    o._txt("%02d 号  %s"%[n,g.Roster.player_name(g.Roster.home_id(n))],254,587,22,WHITE,o.bold)
    o._txt("存档写入失败" if g.growth_write_failed else "训练点 +%d     招募券 +%d"%[g.reward_points,g.reward_tickets],254,624,21,LIME,o.bold)
    o._button("upgrade","球员成长",557,579,161,54,false,false,21)
    var footer:="已通过 %d / 119 关"%t.cleared
    if g.can_advance():footer+="    下一站  "+t.school(t.stage+1)
    if t.unsaved and not g.test_run:footer="关卡进度未保存，退出前将重试"
    if cup:
        footer="决胜三局    已胜 %d / 3    ·    本次 %d 星    ·    最佳 %d 星"%[g.clutch.wins,g.clutch.stars,g.clutch.best]
        if g.growth_write_failed:footer="本轮进度与奖励未保存，请检查是否另开了游戏"
        elif g.profile_unsaved:footer="杯赛已保存，设置与常规战绩未写入"
    l._value(footer,149,690,586,20,QUIET,o.text_font,0)
    if cup:
        o._button("start",g.clutch.action_label(),146,732,409 if won else 213,66,false,true,25)
        if not won:o._button("clutch_route","换个对手",372,732,183,66,false,false,22)
    elif g.can_advance():
        o._button("advance","下一关",146,732,228,66,false,true,25)
        o._button("start","重打本关",387,732,168,66,false,false,22)
    else:o._button("start","再战一场" if won else "重打本关",146,732,409,66,false,true,25)
    o._button("back","返回大厅",570,732,166,66,false,false,22)
    o._txt("赛后战报",846,135,37,WHITE,l.headline)
    l._segment("report0","全队",1056,114,106,tab==0)
    l._segment("report1","落点分布",1171,114,139,tab==1)
    l._segment("report2","个人",1319,114,127,tab==2)
    if tab==2:
        o._txt("你操控的球员",850,207,22,HOME,o.bold)
        o._txt("起跳 %d 次   ·   拦网触球 %d 次"%[g.approaches,g.block_touches],1444,207,20,QUIET,o.bold,2)
        _mine(o)
    else:
        o._txt("我方" if tab==0 else "我方半场",864,207,22,HOME,o.bold)
        o._txt("对方" if tab==0 else "对方半场",1437,207,22,AWAY,o.bold,2)
        if tab==0:_stats(o)
        else:_floor(o)
    l._rule(846,671,602)
    o._txt("本场回放",848,702,19,QUIET,o.bold)
    o._txt("X 精彩球    RB 切页" if g.pad.active else "C 精彩球    Tab 切页",1444,702,18,QUIET,o.text_font,2)
    if best_index>0:o._button("best_replay","精彩第 %d 球"%best_index,845,732,302,66,true,false,23)
    if g.last_rally.size()>1:o._button("replay","最后一球",1162,732,286,66,false,false,23)
