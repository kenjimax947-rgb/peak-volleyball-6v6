extends RefCounted
## A collection card is keyed by shirt AND rarity. It never locks a player.
## The caller credits each result's points to Growth before saving both.
const Roster=preload("res://roster.gd")
const Growth=preload("res://growth.gd")
const BANNERS=[9,12,18]
const NAMES=["破空重扣","凌空妙传","极限救球"]
const SKINS=["校队主场","潮汐蓝","极光紫","曜金"]
const KITS=[0,3,4,5]
var featured:int=BANNERS[0]
var _worn:Dictionary={}
const LIMIT5=50
const LIMIT4=10
const START_TICKETS=20
const REWARDS=[[1,3,8],[2,5,12]]
const SCHEMA=2

var tickets:int=START_TICKETS
var pity5:int=0
var pity4:int=0
var featured_due:bool=false
var history:Array=[]
var total:int=0
var _counts:Dictionary={}
var _rng:=RandomNumberGenerator.new()

func _init()->void:
    _rng.randomize()

func copies(shirt:int,stars:int)->int:
    if shirt not in Roster.HOME or stars<3 or stars>5:return 0
    return _counts.get(shirt*10+stars,0)

func select_feature(n:int)->bool:
    if n not in BANNERS:return false
    featured=n
    return true

func kit_name(shirt:int,stars:int)->String:
    if shirt==18 and stars==3:return "冰川蓝"
    if shirt==18 and stars==5:return "炽阳橙"
    return SKINS[maxi(0,KITS.find(stars))]

func wearing(n:int)->int:
    return _worn.get(n,0)

func wear(n:int,stars:int)->bool:
    if n not in Roster.HOME or stars not in KITS:return false
    if stars==0:_worn.erase(n)
    elif copies(n,stars)>0:_worn[n]=stars
    else:return false
    return true

func award(mode:String,won:bool,successes:int)->int:
    var gain:=0
    if mode=="match":gain=3 if won else 1
    elif mode=="clutch" and won:gain=clampi(successes,0,2)
    elif mode in Growth.TRAINING and successes>0:gain=1
    if tickets+gain<tickets:return 0
    tickets+=gain
    return gain

func _shirt(stars:int)->int:
    if stars!=5:return Roster.HOME[_rng.randi_range(0,Roster.HOME.size()-1)]
    if featured_due or _rng.randi_range(0,1)==0:
        featured_due=false
        return featured
    featured_due=true
    # The lost coin flip samples uniformly from the other twelve shirts.
    var i:=_rng.randi_range(0,Roster.HOME.size()-2)
    if i>=Roster.HOME.find(featured):i+=1
    return Roster.HOME[i]

func draw(amount:int)->Array:
    if amount not in [1,10] or tickets<amount or total+amount<total:return []
    var results:=[]
    tickets-=amount
    for i in amount:
        var roll:=_rng.randi_range(0,99)
        var stars:=3
        if pity5>=LIMIT5-1 or roll<2:stars=5
        elif pity4>=LIMIT4-1 or roll<14:stars=4
        pity5=0 if stars==5 else pity5+1
        pity4=0 if stars>=4 else pity4+1
        var shirt:=_shirt(stars)
        var count:=copies(shirt,stars)
        _counts[shirt*10+stars]=count+1
        var card:={"shirt":shirt,"stars":stars,"fresh":count==0,"banner":featured,
                "points":REWARDS[int(count>0)][stars-3]}
        total+=1
        results.append(card)
        history.push_front(card.duplicate())
        if history.size()>LIMIT5:history.pop_back()
    return results

func save_into(c:ConfigFile)->void:
    c.set_value("scout","schema",SCHEMA)
    c.set_value("scout","tickets",tickets)
    c.set_value("scout","featured",featured)
    c.set_value("scout","worn",_worn.duplicate())
    c.set_value("scout","total",total)
    c.set_value("scout","counts",_counts.duplicate())
    c.set_value("scout","history",history.duplicate(true))

## Fifty records always include the last five-star if one has ever dropped.
## Rebuild both guarantees and featured status from these records, avoiding
## conflicting counters. Reject a damaged section before mutating live state.
func restore(c:ConfigFile)->bool:
    if not c.has_section("scout"):return true
    var schema=c.get_value("scout","schema",0)
    var balance=c.get_value("scout","tickets",-1)
    var draws=c.get_value("scout","total",-1)
    var counts=c.get_value("scout","counts",false)
    var recent=c.get_value("scout","history",false)
    if typeof(schema)!=TYPE_INT or schema not in [1,SCHEMA]:return false
    var selected=c.get_value("scout","featured",9 if schema==1 else null)
    var kits=c.get_value("scout","worn",{} if schema==1 else null)
    if typeof(selected)!=TYPE_INT or selected not in BANNERS:return false
    if typeof(kits)!=TYPE_DICTIONARY or kits.size()>Roster.HOME.size():return false
    if typeof(balance)!=TYPE_INT or balance<0 or typeof(draws)!=TYPE_INT or draws<0:return false
    if typeof(counts)!=TYPE_DICTIONARY or counts.size()>Roster.HOME.size()*3:return false
    if typeof(recent)!=TYPE_ARRAY or recent.size()!=mini(draws,LIMIT5):return false
    var remaining:int=draws
    for key in counts:
        if typeof(key)!=TYPE_INT or key<0 or key>999:return false
        if int(key/10) not in Roster.HOME or key%10 not in [3,4,5]:return false
        if typeof(counts[key])!=TYPE_INT or counts[key]<=0 or counts[key]>remaining:return false
        remaining-=counts[key]
    if remaining!=0:return false
    for n in kits:
        if typeof(n)!=TYPE_INT or n not in Roster.HOME:return false
        if typeof(kits[n])!=TYPE_INT or kits[n] not in [3,4,5]:return false
        if not counts.has(n*10+kits[n]):return false
    var unseen:Dictionary=counts.duplicate()
    recent=recent.duplicate(true)
    var since4:=0
    var since5:=0
    var due:=false
    # Walking backwards must encounter a first copy exactly when the
    # collection count reaches zero, even with a truncated history.
    for card in recent:
        if typeof(card)!=TYPE_DICTIONARY or card.size()!=(4 if schema==1 else 5):return false
        if schema==1:card.banner=9
        if typeof(card.get("banner"))!=TYPE_INT or card.banner not in BANNERS:return false
        if typeof(card.get("shirt"))!=TYPE_INT or card.shirt not in Roster.HOME:return false
        if typeof(card.get("stars"))!=TYPE_INT or card.stars not in [3,4,5]:return false
        var key:int=card.shirt*10+card.stars
        var n:int=unseen.get(key,0)
        if n<=0 or typeof(card.get("fresh"))!=TYPE_BOOL or card.fresh!=(n==1):return false
        if typeof(card.get("points"))!=TYPE_INT or card.points!=REWARDS[int(n>1)][card.stars-3]:return false
        unseen[key]=n-1
    for i in range(recent.size()-1,-1,-1):
        var card:Dictionary=recent[i]
        if card.stars==5:
            if due and card.shirt!=card.banner:return false
            due=card.shirt!=card.banner
        since5=0 if card.stars==5 else since5+1
        since4=0 if card.stars>=4 else since4+1
        if since5>=LIMIT5 or since4>=LIMIT4:return false
    tickets=balance
    featured=selected
    _worn=kits.duplicate()
    total=draws
    _counts=counts.duplicate()
    history=recent.duplicate(true)
    pity4=since4
    pity5=since5
    featured_due=due
    return true
