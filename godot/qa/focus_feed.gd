extends "res://qa/quickplay.gd"
## Without arguments: compare simultaneous, legal candidates across six
## rotations. With -- 9 match 1 714238 quiet: play without ever requesting
## a set. E is only pressed AFTER the setter has called our jersey.
var deliveries:=0
var previous_set:=-1

func drive()->void:
    var b=g.tactics
    if b.waiting(g) and b.team==0 and b.hitter!=g.active:
        walk(Vector3.ZERO)
        return
    if b.in_flight(g) and b.team==0 and b.delivery!=previous_set:
        previous_set=b.delivery
        deliveries+=1
    if g.cpu.prepares_attack and g.cpu.receiver in range(6) and g.cpu.receiver!=g.active and not b.waiting(g):
        walk(Vector3.ZERO)
        return
    var before:=requests
    super.drive()
    if requests>before:
        check(b.hitter==g.active and b.reason!="响应要球","never steal a teammate's call")

func done()->void:
    print("Live sets to #",num,": ",sets_to_player,"/",deliveries," hits ",speed_log.size())
    check(deliveries>0,"no team sets")
    check(sets_to_player<=deliveries,"attack counted twice")
    check(speed_log.size()>=ceili(sets_to_player*.60),"controlled attacker connects")
    await finish_fixture()

func run()->void:
    if OS.get_cmdline_user_args().size()>=4:
        await super.run()
        return
    await setup()
    g.test_controls=true
    verify_options()
    for shirt in [9,17,3,11,7,5,20,14]:
        samples(shirt)
    await finish_fixture()

func samples(shirt:int)->void:
    g.begin(shirt,"match",1,false)
    var b=g.tactics
    var control=b.scan.get_script().new()
    var neutral:=[0,0]
    var selected:=[0,0]
    var routes:={}
    var random:=RandomNumberGenerator.new()
    random.seed=38121
    for rotation in 6:
        g.rotations[0]=rotation
        g.lineup()
        var front:=int(g.human.zone in [2,3,4])
        for i in 32:
            g.phase="live"
            b.setter=1
            b.team=0
            b.side=1.
            b.origin=Vector3(random.randf_range(-.64,1.67),2.05,random.randf_range(.76,2.72))
            b.pass_quality=random.randf_range(.60,1.)
            g.cpu.arrival=g.clock+random.randf_range(1.15,1.58)
            for j in 3:
                var blocker=g.zone_player(1,2+j)
                blocker.position=Vector3(3.12*(j-1)+random.randf_range(-1.84,1.84),0,-random.randf_range(.48,2.55))
            # Two independent histories on the same passes. Simulate the
            # previous neutral reader, including its human quick penalty.
            g.human.human=false
            var choices:Array=control.options(g,b)
            g.human.human=true
            var bot:Dictionary=choices[0]
            for pick in choices:
                if pick.who==g.active and pick.route==b.QUICK:pick.score-=.16
                if pick.score>bot.score:bot=pick
            control.record(0,bot.route,bot.who)
            var call:Dictionary=b.scan.options(g,b)[0]
            if bot.who==g.active:neutral[front]+=1
            if call.who==g.active:selected[front]+=1
            check(call.who!=1 and g.athletes[call.who].shirt_id<12,"illegal target")
            check((call.route==b.PIPE)==(g.athletes[call.who].zone in [1,5,6]),"back row")
            routes[call.route]=true
            b.scan.record(0,call.route,call.who)
    for row in 2:
        check(selected[row]>=neutral[row]+9,"more opportunities for #"+str(shirt))
        check(selected[row]<=70,"teammates still receive sets")
    check(routes.size()==5,"all five routes retained")
    print("#",shirt," per 96 back/front: neutral ",neutral," controlled ",selected," routes ",routes.keys())

func verify_options()->void:
    g.begin(9,"match",1,false)
    var b=g.tactics
    b.setter=1
    b.team=0
    b.side=1.
    b.origin=Vector3(.91,2.05,1.16)
    g.cpu.arrival=g.clock+1.43
    var p=g.human
    var first:=read_lane(b,p.uid)
    b.scan.record(0,b.QUICK,2)
    b.scan.record(0,b.BACK,2)
    check(read_lane(b,p.uid)>first,"skipped twice")
    b.scan.record(0,b.FLAT,p.uid)
    check(read_lane(b,p.uid)<first,"recently served")
    b.scan.begin()
    p.human=false
    var basic:=read_lane(b,p.uid)
    check(basic<first,"no priority for the previous controller")
    p.human=true
    for zone in [2,3]:g.zone_player(1,zone).position=Vector3(-3.54,0,-.55)
    var covered:=read_lane(b,p.uid)
    p.human=false
    check(is_equal_approx(covered,read_lane(b,p.uid)),"double block cancels priority")
    p.human=true
    var request:Dictionary=b.scan.options(g,b,p.uid)[0]
    check(request.who==p.uid and request.reason=="响应要球","manual call has precedence")
    g.zone_player(1,2).position.x=2.
    g.zone_player(1,3).position.x=.0
    var spot:Vector3=p.position
    p.position=Vector3(4.,0,8.2)
    g.cpu.arrival=g.clock+.22
    for candidate in b.scan.options(g,b):
        check(candidate.who!=p.uid or candidate.route==b.HIGH,"no late quick or pin")
    p.position=spot
    g.cpu.arrival=g.clock+1.43
    g.stamina.spend(p.member_id,98.)
    var tired:=read_lane(b,p.uid)
    p.human=false
    check(is_equal_approx(tired,read_lane(b,p.uid)),"no extra pressure on exhausted attacker")
    p.human=true

func read_lane(b,who:int)->float:
    for option in b.scan.options(g,b):
        if option.who==who and option.route==b.FLAT:return option.score
    check(false,"expected a legal left pin attack")
    return -INF
