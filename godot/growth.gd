extends RefCounted
## Permanent training points belong to a shirt, never to a rotation slot.
const Roster=preload("res://roster.gd")
const SHIRTS=Roster.HOME
const TRAINING=["spike","receive","set","block","dive","rush"]
const STATS=["力量","速度","弹跳","控球","发球","拦网","救球","二传"]
const NOTES=["扣球爆发力","跑动速度","助跑预计离地","接传损失","发球提速上限","拦网反弹力度","鱼跃冲刺上限","传球偏差"]
const INITIAL=3
const EXTRA_POINTS=999999
const START_RANK=99999
const SCHEMA=3
const BASE_JUMP:=.84
const CENTIMETRES_PER_LEVEL:=2
const WIN_POINTS:=2
const LOSS_POINTS:=1
const DRILL_POINTS:=1

# The first ranks have a steady small impact. Beyond the bend, each rank
# still improves the stat. The logarithmic tail has no terminal rank.
static func progress(lv:int,bend:int)->float:
    if lv<=bend:return float(maxi(0,lv))
    return bend+50.*log(1.+log(1.+float(lv-bend)/50.))

static func bonus(stat:int,lv:int)->float:
    var ranks:=float(maxi(0,lv))
    match stat:
        3,7:return -ranks/(50.+ranks)
        4:return .0035*progress(lv,100)
        5:return ranks/(100.+ranks)
        0,1,6:return .005*progress(lv,100)
    return .0

static func jump_bonus(lv:int)->float:
    return CENTIMETRES_PER_LEVEL*.01*progress(lv,160)

static func jump_height(lv:int,natural:float=BASE_JUMP)->float:
    return natural+jump_bonus(lv)

static func natural_jump(n:int)->float:
    # Reference approach in metres. The actual leap also depends on the
    # run and plant, and is measured separately by the in-game meter.
    return BASE_JUMP+.0035*(Roster.rating(Roster.home_id(n),2)-86)

static func effect(i:int,lv:int,n:int=9)->String:
    if i==2:
        var metres:=jump_height(lv,natural_jump(n))
        if lv<160:return "%.2f 米"%metres
        return ("%.3f 米" if lv<500 else "%.4f 米")%metres
    var percent:=100.*bonus(i,lv)
    if is_zero_approx(percent):return "0%"
    if lv>600:return "%+.4f%%"%percent
    if lv>100:return "%+.3f%%"%percent
    if not is_equal_approx(percent*10.,roundf(percent*10.)):return "%+.2f%%"%percent
    return ("%+.0f%%" if is_equal_approx(percent,roundf(percent)) else "%+.1f%%")%percent

static func note(i:int)->String:
    return NOTES[i]

static func blank()->Array:
    var values:=[]
    values.resize(STATS.size())
    values.fill(0)
    return values

var _total:={}
var _levels:={}

var opening:int
var rank_edition:bool
var bonus_edition:bool:
    get:return rank_edition or opening==EXTRA_POINTS

func _init(extra:bool=OS.has_feature("points999999"),ranked:bool=OS.has_feature("rank99999"))->void:
    rank_edition=ranked
    opening=EXTRA_POINTS if ranked or extra else INITIAL
    # Account for the eight granted skills separately from unspent points.
    if ranked:opening+=STATS.size()*START_RANK
    for n in SHIRTS:
        _total[n]=opening
        _levels[n]=_starting_levels()

func _starting_levels()->Array:
    var levels:=blank()
    if rank_edition:levels.fill(START_RANK)
    return levels

func player_level(n:int)->int:
    # In the all-access edition a player's level is the average of their
    # eight skills. Other versions keep their original one-rank-per-point rule.
    if rank_edition:return floori(float(spent(n))/STATS.size())
    return 1+spent(n)

func level(n:int,stat:int)->int:
    if not _levels.has(n) or stat<0 or stat>=STATS.size():return 0
    return _levels[n][stat]

func spent(n:int)->int:
    if not _levels.has(n):return 0
    var used:=0
    for value in _levels[n]:used+=value
    return used

func available(n:int)->int:
    return _total.get(n,0)-spent(n)

func adjust(n:int,stat:int,delta:int)->bool:
    if not _levels.has(n) or stat<0 or stat>=STATS.size():return false
    if delta not in [-1,1]:return false
    if delta>0 and available(n)<1:return false
    if delta<0 and level(n,stat)==0:return false
    _levels[n][stat]+=delta
    return true

## One small credit per result. No rank or lifetime training budget cap.
func award(n:int,mode:String,won:bool,successes:int)->int:
    if not _total.has(n):return 0
    var reward:=0
    if mode=="match":reward=WIN_POINTS if won else LOSS_POINTS
    elif mode=="clutch" and won and successes>0:reward=1
    elif mode in TRAINING and successes>0:reward=DRILL_POINTS
    # Reject arithmetic wraparound from externally edited saves.
    if _total[n]+reward<_total[n]:return 0
    _total[n]+=reward
    return reward

func grant_card(n:int,points:int)->bool:
    if not _total.has(n) or points<1 or _total[n]+points<_total[n]:return false
    _total[n]+=points
    return true

func save_into(c:ConfigFile)->void:
    c.set_value("growth","schema",SCHEMA)
    for n in SHIRTS:
        c.set_value("growth","total_%d"%n,_total[n])
        c.set_value("growth","levels_%d"%n,_levels[n].duplicate())

## Schema 1 had four skills and could omit the substitutes. Schema 2
## had eight skills. Both import their actual points without a windfall.
func restore(c:ConfigFile)->bool:
    var version=c.get_value("growth","schema",1)
    if typeof(version)!=TYPE_INT or version not in [1,2,SCHEMA]:return false
    var legacy:bool=version==1
    var count:=4 if legacy else STATS.size()
    var valid:=true
    for n in SHIRTS:
        var has_total:=c.has_section_key("growth","total_%d"%n)
        var has_levels:=c.has_section_key("growth","levels_%d"%n)
        if not (has_total and has_levels) and (not legacy or has_total or has_levels):valid=false
        var total=c.get_value("growth","total_%d"%n,opening)
        _total[n]=opening
        _levels[n]=_starting_levels()
        if typeof(total)!=TYPE_INT or total<opening or (legacy and total>20):
            valid=false
            continue
        _total[n]=total
        if not has_levels:continue
        var levels=c.get_value("growth","levels_%d"%n)
        if typeof(levels)!=TYPE_ARRAY or levels.size()!=count:
            valid=false
            continue
        # Subtract each debit from the remaining balance so the sum of
        # two damaged, very large ranks can never wrap around and pass.
        var balance:int=total
        var good:=true
        for value in levels:
            if typeof(value)!=TYPE_INT or value<0 or value>balance or (legacy and value>5):
                good=false
                break
            balance-=value
        if not good:
            valid=false
            continue
        for i in count:_levels[n][i]=levels[i]
    return valid
