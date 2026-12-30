extends RefCounted
## A rotation slot chooses between two players. The libero occupies a back-row
## position temporarily and never replaces the stored middle blocker.
const HOME=[7,12,3,9,11,5,18,16,1,14,17,20,6]
const JOBS=["主攻","二传","副攻","主攻","接应","副攻"]
const ORDER=[3,2,1,4,5,0]
# Number, name, height (cm), power, speed, jump and control (out of 100).
# Original VBR model IDs 0..13 stay stable, reserves occupy 14..25.
const PLAYERS=[
    [7, "陈远航",187,80,89,83,88],
    [12,"陆极霸",184,73,87,79,96],
    [3, "胡米零",200,89,72,88,71],
    [9, "马哥",  190,85,82,86,78],
    [11,"奥",    194,96,77,84,74],
    [5, "沈屿",  197,86,76,90,75],
    [2, "曹嘉泽",189,84,85,87,81],
    [10,"宋哲",  183,74,88,82,93],
    [6, "顾柏舟",199,88,73,89,72],
    [13,"姜凌",  191,90,80,85,77],
    [8, "罗峻",  193,94,79,83,76],
    [4, "金铠",  196,87,75,91,73],
    [18,"江澈",  175,64,98,76,98],
    [15,"韩瑜",  177,67,96,75,97],
    [16,"唐子墨",181,75,94,95,83],
    [1, "方言",  191,83,81,85,91],
    [14,"贺松",  204,92,66,80,68],
    [17,"叶星河",186,79,91,97,82],
    [20,"秦越",  196,98,71,81,70],
    [6, "程朗",  192,82,84,93,80],
    [19,"杜廷",  182,76,93,94,84],
    [1, "孟杰",  188,81,83,84,90],
    [16,"任山",  202,91,69,81,69],
    [17,"白潇",  185,78,92,96,85],
    [21,"雷霆",  195,97,70,80,72],
    [14,"严承",  192,83,82,92,79],
]
var starters:=[0,1,2,3,4,5,6,7,8,9,10,11]

static func role_id(id:int)->int:
    return id if id<14 else id-14

static func number(id:int)->int:
    return PLAYERS[id][0]

static func player_name(id:int)->String:
    return PLAYERS[id][1]

static func height_cm(id:int)->int:
    return PLAYERS[id][2]

static func rating(id:int,stat:int)->int:
    return PLAYERS[id][3+stat]

static func job(id:int)->String:
    var role:=role_id(id)
    return "自由人" if role>=12 else JOBS[role%6]

static func home_id(n:int)->int:
    var i:=HOME.find(n)
    return i if i<6 else 12 if i==6 else i+7

static func slot(n:int)->int:
    return 5 if n==18 else role_id(home_id(n))

func reserve(position:int)->int:
    return position+14 if starters[position]==position else position

func select(n:int)->void:
    if n in HOME and n!=18:starters[slot(n)]=home_id(n)

func set_opponent(stage:int)->void:
    # Each school fields a stable combination, including the away reserves.
    for i in 6:
        starters[6+i]=6+i+(14 if stage & (1<<i) else 0)

func save_into(config:ConfigFile)->void:
    var shirts:=[]
    for i in 6:shirts.append(number(starters[i]))
    config.set_value("play","starting_six",shirts)

func restore(config:ConfigFile)->void:
    var shirts=config.get_value("play","starting_six",[])
    for i in 6:
        starters[i]=i
        if typeof(shirts)!=TYPE_ARRAY or shirts.size()!=6:continue
        var n=shirts[i]
        if typeof(n)==TYPE_INT and n in HOME and n!=18 and slot(n)==i:select(n)
