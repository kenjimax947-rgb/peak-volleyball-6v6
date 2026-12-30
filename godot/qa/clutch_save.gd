extends SceneTree
## Exercise the actual user:// file formats, exclusively under a fresh test
## directory. Imported 3.2 cards and growth use the original ledger.
const Game=preload("res://match.gd")
var failures:=0
func expect(ok:bool,label:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",label)

func _initialize()->void:
    run.call_deferred()

func run()->void:
    var dir:=OS.get_user_data_dir().replace("\\","/").to_lower()
    if "/.volley-tools/duel33/tmp-save33-" not in dir or FileAccess.file_exists(Game.PROFILE) or FileAccess.file_exists(Game.TRAINING_SAVE):
        print("Use a fresh isolated save33 profile")
        quit(2)
        return
    var g:=Game.new()
    g._restore()
    g.phase="menu"
    g.market.page="banner"
    g.scout._rng.seed=333
    var cards:Array=g.recruit(10)
    expect(cards.size()==10,"old card receipts created")
    cards.reverse() # match the ledger's most-recent-first order
    g.roster.select(14)
    g.roster.select(20)
    g.jersey=18
    g.match_length=11
    g.tour.cleared=3
    g.tour.select(2)
    g.wins=3
    g.matches=8
    g._save()
    var old:=ConfigFile.new()
    expect(old.load(Game.PROFILE)==OK,"normal profile file")
    if old.has_section("clutch"):old.erase_section("clutch")
    old.set_value("kept","v32","preserve")
    expect(old.save(Game.PROFILE)==OK,"3.2 fixture")
    var previous:=ConfigFile.new()
    expect(previous.load(Game.TRAINING_SAVE)==OK,"original training and scout")
    if previous.has_section("clutch"):previous.erase_section("clutch")
    expect(previous.save(Game.TRAINING_SAVE)==OK,"3.2 ledger without cup fields")
    # A normal tour saves cleared schools and re-opens on its frontier.
    var before:=[g.growth.available(18),g.scout.tickets,g.scout.pity5,g.roster.starters.duplicate(),g.tour.cleared]
    var digest:=FileAccess.get_sha256(Game.TRAINING_SAVE)
    g.free()
    g=Game.new()
    g._restore()
    g.phase="menu"
    g._save()
    expect(g.clutch.titles==0 and g.clutch.best==0 and g.jersey==18 and g.match_length==11,"3.2 selection and records")
    expect(g.scout.history==cards and FileAccess.get_sha256(Game.TRAINING_SAVE)==digest,"ordinary save preserves receipts and ledger bytes")
    var variants:={}
    g.clutch._rng.seed=714238
    g.clutch.open(g.tour)
    g.clutch.select(0)
    var first:Array=g.clutch.options.duplicate(true)
    g._save()
    g.free()
    g=Game.new()
    g._restore()
    g.phase="menu"
    g.sound_on=false
    g._save()
    g.free()
    g=Game.new()
    g._restore()
    g.phase="menu"
    g.clutch.open(g.tour)
    expect(not g.clutch.playing and g.clutch.wins==0 and first==g.clutch.options,"first draw survives closing during play")
    var paid:=0
    for run_id in 14:
        for leg in 3:
            g.clutch.open(g.tour)
            for opt in g.clutch.options:
                variants[opt.name]=true
                expect(g.tour.style(opt.stage)==opt.style and opt.leg==leg,"school matches the scouting card")
            var index:int=(leg+run_id)%2
            expect(g.clutch.select(index),"can enter")
            var options:Array=g.clutch.options.duplicate(true)
            expect(g.clutch.finish(false)==0,"loss has no reward")
            g.clutch.open(g.tour)
            expect(g.clutch.options==options,"retry same fixture")
            g.clutch.select(index)
            var n:int=g.clutch.finish(true)
            expect(n==1+index and g.clutch.finish(true)==0,"one payout")
            if run_id==0:
                expect(g.scout.award("clutch",true,n)==n and g.growth.award(18,"clutch",true,n)==1,"wallet credited")
                paid+=n
            g.clutch.playing=false
    expect(variants.size()==12,"all twelve situations")
    g.clutch.open(g.tour)
    g.clutch.select(1)
    g.clutch.finish(true)
    g.clutch.open(g.tour)
    var semifinal:Array=g.clutch.options.duplicate(true)
    g.clutch.select(1)
    g.growth_unsaved=true
    g._save()
    expect(not g.growth_unsaved and not g.profile_unsaved,"successful writes")
    g.free()
    g=Game.new()
    g._restore()
    expect(g.clutch.best==5 and g.clutch.titles==14 and not g.clutch.playing,"completed records persist")
    expect(g.clutch.wins==1 and g.clutch.stars==2 and g.clutch.path[0].worth==2,"resume after one win")
    g.clutch.open(g.tour)
    expect(g.clutch.options==semifinal,"resume the same draw after restart")
    g.clutch.select(0)
    g.clutch.finish(true)
    g._save()
    g.clutch.open(g.tour)
    var final_pair:Array=g.clutch.options.duplicate(true)
    g.free()
    g=Game.new()
    g._restore()
    g.clutch.open(g.tour)
    expect(g.clutch.wins==2 and g.clutch.stars==3 and final_pair==g.clutch.options,"reopen at the final draw")
    expect(g.growth.available(18)==before[0]+3 and g.scout.tickets==before[1]+paid and g.scout.pity5==before[2],"points and tickets persist separately")
    expect(g.roster.starters.slice(0,6)==before[3].slice(0,6) and g.tour.cleared==before[4] and g.tour.stage==3 and g.wins==3 and g.matches==8,"tour and reserves intact")
    expect(old.load(Game.PROFILE)==OK and old.get_value("kept","v32","")=="preserve","unknown values intact")
    old.set_value("clutch","best","six")
    old.set_value("clutch","titles",-2)
    old.set_value("clutch","legs",[2,999])
    g.clutch.restore(old)
    expect(g.clutch.best==0 and g.clutch.titles==0 and g.clutch.wins==0,"invalid records isolated")
    print("Clutch variants ",variants.size()," retained cards ",g.scout.history.size()," first cup paid ",paid," errors ",failures)
    g.free()
    await concurrent_results()
    quit(int(failures>0))

func new_game():
    var game:=Game.new()
    game._restore()
    game.phase="menu"
    return game

func concurrent_results()->void:
    for conflict in ["ledger","settings"]:
        var a=new_game()
        a.clutch.open(a.tour)
        a.clutch.select(1)
        a._save()
        var b=new_game()
        var prior:int=a.scout.tickets
        var points:int=a.growth.available(18)
        var cups:int=a.clutch.titles
        expect(a.clutch.wins==2,"starts at final")
        if conflict=="ledger":
            b.market.page="banner"
            expect(b.recruit(1).size()==1,"another window recruited")
        else:
            b.match_length=25
            b._save()
        b.free()
        var stars:int=a.clutch.finish(true)
        a.scout.award("clutch",true,stars)
        a.growth.award(18,"clutch",true,stars)
        a.growth_unsaved=true
        a._save()
        var c=new_game()
        if conflict=="ledger":
            expect(a.growth_unsaved and a.clutch.dirty and c.clutch.wins==2 and c.clutch.titles==cups and c.scout.tickets==prior-1,"stale ledger cannot save only advancement")
        else:
            expect(a.profile_unsaved and not a.growth_unsaved and c.match_length==25,"new settings preserved")
            expect(c.clutch.wins==0 and c.clutch.titles==cups+1 and c.scout.tickets==prior+2 and c.growth.available(18)==points+1,"advancement and awards saved atomically")
        print("Conflict ",conflict," wins ",c.clutch.wins," titles ",c.clutch.titles," credits ",c.scout.tickets)
        c.free()
        a.free()
    print("Checkpoint / award failures ",failures)
