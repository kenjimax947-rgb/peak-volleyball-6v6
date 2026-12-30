extends SceneTree
## Compare the same CPU lineup against several tour opponents over live points.
## Human play will vary. The sampled score is diagnostic, never a rules check.
const Rally=preload("res://rally.gd")
const Tour=preload("res://campus/tour.gd")
var t:=Tour.new()

func _initialize()->void:call_deferred("run")

func run()->void:
    var limit:=60
    var flags:=OS.get_cmdline_user_args()
    if flags.size()>0:limit=clampi(int(flags[0]),5,200)
    for stage:int in [0,59,t.SCHOOLS.size()-1]:
        var g:=Rally.new()
        root.add_child(g)
        g.setup_world(false,571004)
        g.begin(9,"match",1,true)
        g.goal=limit+10
        g.cpu.tour_rank=t.rank_at(stage)
        g.cpu.tactic=t.style(stage)
        var hits:=0
        var spikes:=0
        var speed:=0.
        var serves:=0
        var service:=0.
        var pt:=0
        for tick in limit*4500:
            await physics_frame
            for ev in g.events:
                if ev.tag=="point":pt+=1
                if ev.tag=="touch" and ev.id>=6:
                    hits+=1
                    if ev.move=="spike":
                        spikes+=1
                        speed+=ev.v.length()*3.6
                    if ev.move=="serve":
                        serves+=1
                        service+=ev.v.length()*3.6
            g.events.clear()
            if pt>=limit:break
        print("Stage ",stage+1," | score ",g.score," | away contacts ",hits," | mean spike %.2f / serve %.2f km/h"%[speed/maxi(1,spikes),service/maxi(1,serves)])
        g.queue_free()
        await process_frame
        if pt<limit or hits==0:
            quit(1)
            return
    quit(0)

