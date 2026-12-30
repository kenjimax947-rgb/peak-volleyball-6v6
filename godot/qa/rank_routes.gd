extends "res://qa/sky_trials.gd"
## Exercise the complete all-access lineup. No contact or movement overrides.
const Ledger=preload("res://growth.gd")

func allocate(_shirt:int,level:int)->void:
    for n in g.SHIRTS:
        for i in Ledger.STATS.size():
            check(g.growth.level(n,i)==level,"rank of "+str(n))

func run()->void:
    g.growth=Ledger.new(false,true)
    await setup()
    var results:=[]
    var numbers:=[9,9,3,3,9,7]
    for r in ROUTES.size():
        var outcome:=await trial(r,numbers[r],Ledger.START_RANK)
        results.append(outcome)
        check(outcome.peak>5.7 and outcome.contact>7.5 and outcome.contact<9.2,ROUTES[r]+" playable high contact")
    check(results[1].flight+.2<results[4].flight,"flat speed retained")
    await finish_fixture()
