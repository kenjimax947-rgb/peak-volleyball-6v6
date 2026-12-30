extends RefCounted
## A three-leg cup, independent from the 119-stage tour. Persist cleared
## rounds and the next draw. Never serialize or credit an unfinished rally.
const LEGS=3
const TITLES=["首轮","半决赛","决赛"]
# name, home, away, target, serving team, home rotation, opponent identity
# (same division as the season), and tactical theme; scores use win by two.
const SCENES=[
    [
        ["守住一分",8,7,11,1,0,1],["轮到我发",8,8,11,0,2,2],
        ["末段追平",7,8,11,1,4,4],["反抢发球权",8,9,11,1,1,3]
    ],[
        ["发球强压",12,12,15,0,5,4],["两翼拉开",12,12,15,1,3,3],
        ["扳回一局",12,13,15,0,0,1],["稳住一传",12,14,15,1,2,2]
    ],[
        ["争夺赛点",23,23,25,1,5,2],["决赛加分",24,24,25,0,3,1],
        ["背水一战",23,24,25,0,4,3],["连救赛点",22,24,25,1,2,4]
    ]
]
var playing:=false
var options:Array=[]
var wins:=0
var stars:=0
var best:=0
var titles:=0
var pick:=0
var settled:=false
var won:=false
var current:Dictionary={}
var path:Array=[]
var _rng:=RandomNumberGenerator.new()
var _draw_state:int=0
var has_draw:=false
var dirty:=false

func _init()->void:_rng.randomize()

func restore(c:ConfigFile)->void:
    var peak:Variant=c.get_value("clutch","best",0)
    var count:Variant=c.get_value("clutch","titles",0)
    best=clampi(peak,0,6) if peak is int else 0
    titles=clampi(count,0,999999) if count is int else 0
    playing=false
    settled=false
    won=false
    wins=0
    stars=0
    has_draw=false
    dirty=false
    path.clear()
    options.clear()
    current.clear()
    var legs:Variant=c.get_value("clutch","legs",[])
    var state:Variant=c.get_value("clutch","draw",false)
    if not (legs is Array) or legs.size()>=LEGS or not (state is int):return
    for reward in legs:
        if not (reward is int) or reward not in [1,2]:return
    for reward in legs:
        path.append({"worth":reward})
        stars+=reward
    wins=path.size()
    _rng.state=state
    has_draw=true

func save_into(c:ConfigFile)->void:
    c.set_value("clutch","best",best)
    c.set_value("clutch","titles",titles)
    var legs:=[]
    if wins<LEGS and (wins>0 or has_draw):
        for leg in path:legs.append(leg.worth)
        c.set_value("clutch","draw",_rng.state if options.is_empty() else _draw_state)
    elif c.has_section_key("clutch","draw"):
        c.erase_section_key("clutch","draw")
    c.set_value("clutch","legs",legs)

func open(tour)->void:
    playing=false
    if wins==LEGS:
        wins=0
        stars=0
        options.clear()
        path.clear()
    if not options.is_empty():return
    if not has_draw:dirty=true
    has_draw=true
    _draw_state=_rng.state
    pick=0
    for risk in 2:
        var scene:Array=SCENES[wins][_rng.randi_range(0,1)+risk*2]
        var low:int=[2,39,82][wins]+risk*7
        var high:int=[31,72,117][wins]
        var schools:=[]
        for i in range(low,high+1):
            if tour.style(i)==scene[6]:schools.append(i)
        var stage:int=schools[_rng.randi_range(0,schools.size()-1)]
        var rotation:int=scene[5]
        # Same situation, different serving lanes and attackers next time.
        var other:int=_rng.randi_range(0,5)
        options.append({"leg":wins,"name":scene[0],"home":scene[1],"away":scene[2],"goal":scene[3],
            "side":scene[4],"rot":rotation,"enemy_rot":other,"stage":stage,"style":scene[6],"worth":risk+1})

func select(index:int)->bool:
    if playing or index<0 or index>=options.size() or wins>=LEGS:return false
    pick=index
    current=options[pick].duplicate()
    playing=true
    settled=false
    won=false
    return true

func prepare(g)->void:
    if not playing or g.mode!="match":return
    g.goal=current.goal
    g.score=[current.home,current.away]
    g.serving_side=current.side
    g.rotations=[current.rot,current.enemy_rot]

func finish(victory:bool)->int:
    if not playing or settled:return 0
    settled=true
    won=victory
    if not won:return 0
    wins+=1
    path.append(current.duplicate())
    stars+=current.worth
    dirty=true
    has_draw=wins<LEGS
    options.clear()
    if wins==LEGS:
        best=maxi(best,stars)
        titles=mini(999999,titles+1)
    return current.worth

func result_label()->String:
    if not won:return "惜败"
    return "捧起奖杯" if wins==LEGS else "晋级决胜局" if wins==2 else "晋级半决赛"

func points_played(score:Array)->int:
    var total:int=score[0]+score[1]
    return total-current.home-current.away if playing else total

func action_label()->String:
    if not won:return "原局再战"
    return "再开一程" if wins==LEGS else "选择下一场"

func opening_note()->String:
    if not playing:return ""
    return "%s  ·  %s"%[TITLES[current.leg],current.name]
