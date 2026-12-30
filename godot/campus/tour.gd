extends RefCounted
## The playing school and the browser cursor are deliberately separate.
## Looking at another hall, including a locked one, must never start that match.
const SCHOOLS=preload("res://campus/schools.gd").SCHOOLS
const Venues=preload("res://campus/venues.gd")
const PAGE=8
const BADGES=[preload("res://ui/grove.svg"),preload("res://ui/bolt.svg"),preload("res://ui/flame.svg"),preload("res://ui/wave.svg"),preload("res://ui/wings.svg")]
const STYLES=["全面均衡","斜线突击","边线强攻","轻吊变线","后场施压"]
const HINTS=["先稳住一传，找空当扣球","边拦封斜线，后排补位","盯住边线，及时并拦","前排退一步，留心短球","后排站深，提前垫球"]
var cleared:=0
var stage:=0
var cursor:=0
var first_win:=false
var unsaved:=false
var open_all:=false
var _wins:={}

func frontier()->int:
    if open_all:return stage
    return mini(cleared,SCHOOLS.size()-1)

func unlocked(i:int)->bool:
    return i>=0 and i<SCHOOLS.size() and (open_all or i<=frontier())

func passed(i:int)->bool:
    return _wins.has(i) if open_all else i>=0 and i<cleared

func select(i:int)->bool:
    if not unlocked(i):return false
    stage=i
    return true

func finish(won:bool)->void:
    if open_all:
        first_win=won and unlocked(stage) and not passed(stage)
        if first_win:
            _wins[stage]=true
            cleared=_wins.size()
            unsaved=true
        return
    first_win=won and stage==cleared and cleared<SCHOOLS.size()
    if first_win:
        cleared+=1
        unsaved=true

func restore(c:ConfigFile)->void:
    _wins.clear()
    if open_all:
        _merge_wins(c)
        var last:Variant=c.get_value("zhejiang","selected",-1)
        stage=last if typeof(last)==TYPE_INT and unlocked(last) else mini(cleared,SCHOOLS.size()-1)
    else:
        cleared=_read_count(c)
        stage=frontier()
    cursor=stage
    first_win=false
    unsaved=false

func _read_count(c:ConfigFile)->int:
    var n:Variant=c.get_value("zhejiang","cleared",0)
    return n if typeof(n)==TYPE_INT and n>=0 and n<=SCHOOLS.size() else 0

# A sequential save represents a prefix. Once a player can skip schools,
# the count alone cannot identify which opponents they defeated.
func _merge_wins(c:ConfigFile)->void:
    if not c.has_section_key("zhejiang","passed"):
        for i in _read_count(c):_wins[i]=true
    else:
        var indices:Variant=c.get_value("zhejiang","passed")
        if typeof(indices)==TYPE_ARRAY:
            for i in indices:
                if typeof(i)==TYPE_INT and unlocked(i):_wins[i]=true
    cleared=_wins.size()

func save_into(c:ConfigFile)->void:
    if open_all:
        _merge_wins(c)
        var indices:=_wins.keys()
        indices.sort()
        c.set_value("zhejiang","passed",indices)
        c.set_value("zhejiang","selected",stage)
        c.set_value("zhejiang","cleared",cleared)
        return
    # Another window may have won a later round since the last save.
    c.set_value("zhejiang","cleared",maxi(_read_count(c),cleared))

func school(i:int)->String:
    return SCHOOLS[i][0]

func city(i:int)->String:
    return SCHOOLS[i][1]

func venue(i:int)->String:
    return Venues.title(school(i),city(i))

func opponent(i:int)->String:
    return SCHOOLS[i][2]

static func crest(i:int)->Texture2D:
    if i==0:return BADGES[0]
    if i==1:return BADGES[1]
    if i==SCHOOLS.size()-1:return BADGES[4]
    return BADGES[i%BADGES.size()]

func style(i:int)->int:
    if i==0 or i==SCHOOLS.size()-1:return 0
    return (i*3)%STYLES.size()

func rank_at(i:int)->float:
    # A continuous 0..2 skill scale, independent of match length and player stats.
    return 2.*float(i)/float(SCHOOLS.size()-1)

func browse(i:int)->void:
    cursor=clampi(i,0,SCHOOLS.size()-1)

func page_by(delta:int)->void:
    var page:=floori(float(cursor)/PAGE)
    var last:=floori(float(SCHOOLS.size()-1)/PAGE)
    if page+delta>=0 and page+delta<=last:browse(cursor+delta*PAGE)

