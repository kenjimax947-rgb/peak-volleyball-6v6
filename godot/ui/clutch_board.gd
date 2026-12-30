extends RefCounted
## Full-screen draw for the next fork in the cup. Each match is one
## hitbox, with the live team sheet used to identify the next server.
const BG=Color("06121f")
const LINE=Color("294459")
const TEXT=Color("eaf5fd")
const SUB=Color("a9c1d3")
const SKY=Color("68e5ff")
const GOLD=Color("deff44")
const ORANGE=Color("ffab66")
const ATTACKS=["均衡","主打斜线","抢攻边线","网前轻吊","底线重扣"]
const TIPS=["观察后排空当再出手","拦住斜线，留一人守直线","边拦守住标志杆，后排向边线补","后卫前压，别把网前交给拦网手","后排留深，骗出拦网再吊短球"]

func render(o,g)->void:
    var c=g.clutch
    var l=o.lobby
    o.draw_rect(Rect2(-o.origin/o.unit,o.size/o.unit),BG)
    o.draw_texture_rect(l.POSTERS[9],Rect2(0,0,1600,900),false,Color("a3cde934"))
    o.draw_rect(Rect2(0,0,1600,900),Color("06121f54"))
    o._rect(0,0,1600,104,Color("06121fec"),0)
    o.draw_texture_rect(l.BRAND,Rect2(64,27,70,50),false)
    o._txt("决胜三局",155,51,40,TEXT,l.headline)
    o._txt("本次  %d 星    /    最佳  %d 星    /    夺冠  %d 次"%[c.stars,c.best,c.titles],1292,51,22,SKY,o.bold,2)
    o._button("dismiss","返回   B" if g.pad.active else "返回   ESC",1327,25,203,54,false,false,21)
    o._txt("选一场关键分",75,184,59,TEXT,l.headline)
    o._txt("每轮选一场，连过三轮夺冠。每多赢一颗星，多拿一张招募券。",79,249,23,SUB,o.bold)
    for i in 3:
        var x:float=898.+219*i
        var color:Color=GOLD if i==c.wins else SKY if i<c.wins else SUB
        if i<2:o._line(Vector2(x+127,182),Vector2(x+183,182),LINE,3.)
        o.draw_circle(Vector2(x,182),26,color if i<=c.wins else LINE)
        o._txt("%02d"%(i+1),x,181,25,BG if i<=c.wins else SUB,l.italic,1)
        o._txt(c.TITLES[i],x+41,181,24,color,o.bold)
        if i<c.wins:o._txt("%d 星晋级"%c.path[i].worth,x+20,234,20,SKY,o.bold,1)
    for i in 2:_opponent(o,g,i,77.+740*i)
    var opening:int=g.jersey
    l.portrait(opening,Rect2(80,794,68,68))
    o._txt("主控   %02d 号   %s"%[opening,g.Roster.player_name(g.Roster.home_id(opening))],170,813,22,TEXT,o.bold)
    o._txt("晋级后自动保存进度，失利可原局再战。",170,850,20,SUB,o.bold)
    o._txt("十字键 选择     A 开赛" if g.pad.active else "←   →    选择        Enter   开赛       1 / 2   直接选择",1520,830,22,TEXT,o.bold,2)

func _opponent(o,g,i:int,x:float)->void:
    var l=o.lobby
    var c=g.clutch
    var option:Dictionary=c.options[i]
    var code:String="clutch_a" if i==0 else "clutch_b"
    var hot:bool=c.pick==i
    var accent:Color=SKY if i==0 else ORANGE
    var plate:Color=Color("113759") if i==0 else Color("502c34")
    var club:int=option.stage
    var card:=Rect2(x,303,705,449)
    o.hitboxes[code]=card
    o._rect(x,303,705,449,Color("0d2235"),13,GOLD if hot else LINE,3. if hot else 1.)
    o._rect(x+4,307,697,151,plate,9)
    for k in 5:l.panel(x+354.+36*k,307,25,151,Color(accent,.058+.017*k),22)
    l.panel(x+26,303,116,7,accent,2.)
    o.draw_texture_rect(g.tour.crest(club),Rect2(x+543,315,137,137),false)
    o._txt("01   /   标准局" if i==0 else "02   /   逆风局",x+35,347,22,accent,o.bold)
    o._txt(option.name,x+30,407,51,TEXT,l.headline)
    l._value("对阵    "+g.tour.school(club),x+35,492,632,23,TEXT,o.bold,0)
    o._txt("%02d"%option.home,x+34,557,65,SKY,l.italic)
    o._txt(":",x+118,554,42,SUB,l.italic)
    o._txt("%02d"%option.away,x+148,557,65,TEXT,l.italic)
    o._line(Vector2(x+258,533),Vector2(x+258,581),LINE,2.)
    var status:="对方发球   ·   我方接发"
    if option.side==0:
        var slot:int=option.rot
        var n:int=g.Roster.number(g.roster.starters[slot])
        if g.jersey!=18 and g.Roster.slot(g.jersey)==slot:n=g.jersey
        status="我方 %02d 号发球"%n
    o._txt(status,x+284,538,21,TEXT,o.bold)
    o._txt("%d 分制    领先 2 分获胜"%option.goal,x+284,575,20,SUB,o.bold)
    l._rule(x+34,606,637,LINE)
    o._txt(ATTACKS[option.style],x+34,639,22,accent,o.bold)
    l._value(TIPS[option.style],x+161,639,510,21,TEXT,o.bold,0)
    o._rect(x+22,675,661,58,GOLD if hot else Color("1c3951"),7)
    o._txt("选这场",x+47,703,24,BG if hot else TEXT,o.bold)
    o._txt("胜利   %d 星     +%d 招募券"%[option.worth,option.worth],x+605,703,21,BG if hot else TEXT,o.bold,2)
    l.icon(8,x+642,704,28,BG if hot else TEXT)
