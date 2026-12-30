extends RefCounted
## Setter's play selection and projected set. No hitboxes under mouse capture.
const PLAYS := ["自动", "平拉开", "近体快", "背传", "高球", "后攻"]
const ZONES := ["自动", "四号位", "三号位", "二号位", "四号位", "六号位"]
const BOARD := Color("061831f5")
const TILE := Color("193451")
const EDGE := Color("476989")
const PREVIEW := Rect2(32, 137, 1536, 542)

func render(o, g) -> bool:
    var info: Dictionary = g.tactics.hud(g)
    if info.is_empty():
        return false
    var incoming: bool = info.stage == "incoming"
    var choosing: bool = incoming or info.stage == "ready"
    var changed: bool = info.selected != 0 and info.route != info.selected
    var accent: Color = o.YELLOW if changed else o.CYAN
    if info.stage != "finish" and info.target.is_finite():
        _preview(o, g, info, accent, choosing)
    o._rect(364, 708, 872, 114, BOARD, 13, EDGE)
    if incoming:
        _footwork(o, g, info.queued)
    var title: String = ZONES[info.route]
    if info.hitter >= 0 and info.hitter < g.athletes.size():
        var player = g.athletes[info.hitter]
        title += "   %02d 号" % player.number()
    if info.time > 0.:
        title += "   %.2f 秒" % info.time
    if info.target.is_finite() and info.target.y > 0.:
        title += "   %.2f 米" % info.target.y
    o._txt(title, 384, 735, 19 if title.length() > 19 else 21, accent, o.bold)
    var note: String = o._hint(info.note)
    var size_px := 22
    while size_px > 16 and o.bold.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > 326.:
        size_px -= 1
    o._txt(note, 800, 735, size_px, accent if changed or info.queued else o.WHITE, o.bold, 1)
    var tip := "二传出手" if info.stage == "flight" else "进攻结果"
    if choosing:
        tip = "← → 选线   B 传球" if g.pad.active else "滚轮选线   右键传球"
    if changed:
        tip = "改传  " + PLAYS[info.route]
    o._txt(tip, 1215, 735, 20, o.YELLOW if changed else o.MUTED, o.bold, 2)
    for i in PLAYS.size():
        var x := 377. + i * 142.
        var key: String = "" if g.pad.active else info["keys"][i]
        var active: bool = i == info.selected
        var face: Color = o.CYAN if active else TILE
        var ink: Color = o.INK if active else o.WHITE
        o._rect(x, 760, 136, 49, face, 7)
        if key != "":
            o._rect(x + 8, 768, 32, 33, o.INK, 5)
            o._txt(key, x + 24, 784, 23, face if active else o.MUTED, o.digits, 1)
        o._txt(PLAYS[i], x + (86 if key != "" else 68), 784, 23, ink, o.bold, 1)
        if info.route != info.selected and i == info.route:
            o._rect(x + 10, 805, 116, 4, o.YELLOW, 2)
    return true

func result(o, g) -> void:
    var book = g.tactics
    var accent: Color = (o.YELLOW if book.direct_point(g) else o.CYAN) if book.completed else o.RED
    var heading := "配合得分" if book.direct_point(g) else ("配合成功" if book.completed else "再试一次")
    var detail := "来球时按右键，在蓝圈里完成二传"
    if book.completed:
        var runner = g.athletes[book.hitter]
        detail = "%s   %02d 号   %.2f 秒   击球 %.2f 米   %s" % [PLAYS[book.used],runner.number(),book.actual_time,book.actual_height,g.outcome]
    elif book.delivery >= 0:
        detail = "攻手没赶上，试试早点选线或传高球"
    elif not g.assist.enabled:
        detail = "跑进蓝圈，球到额前再按一次右键"
    o._rect(457, 42, 686, 96, BOARD, 12, Color(accent,.65))
    o._txt(heading, 553, 89, 29, accent, o.bold, 1)
    o._line(Vector2(645,60),Vector2(645,120),EDGE,1.5)
    o._txt(o._hint(detail), 890, 74, 21, o.WHITE, o.bold, 1)
    var change := "← →" if g.pad.active else "滚轮"
    o._txt("%s 回放     ·     %s选线，下一球用%s" % [o._key("replay"),change,PLAYS[book.selected]],890,109,18,o.MUTED,o.text_font,1)

func _footwork(o, g, queued: bool) -> void:
    var delta: Vector3 = g.cpu.stance - g.human.position
    var gap := Vector2(delta.x, delta.z).length()
    var eta: float = g.cpu.arrival - g.clock
    var ready := eta < .184 and eta > .039
    if gap > .36:
        var keys := ""
        if absf(delta.z) > .18:
            keys = "W" if delta.z < 0 else "S"
        if absf(delta.x) > .18:
            keys += (" + " if keys != "" else "") + ("A" if delta.x < 0 else "D")
        o._backed("%s    %.1f m" % [o._hint(keys), gap], 800, 680, 23, o.WHITE)
    elif ready and not queued:
        o._backed(o._hint("现在按右键"), 800, 680, 23, o.YELLOW)
    o._rect(380, 708, 840 * clampf(1. - (eta - .12) / .74, 0., 1.), 4, o.YELLOW if ready else o.CYAN, 2)

func _preview(o, g, info: Dictionary, accent: Color, choosing: bool) -> void:
    # A marker on the near half remains visible when setting behind the head.
    var target: Vector3 = info.target
    var mark: Vector2 = o._map_pos(target)
    var path: PackedVector3Array = info.path
    if not path.is_empty():
        var source: Vector2 = o._map_pos(path[0])
        if source.distance_to(mark) > 16.:
            var d := source.direction_to(mark)
            o._line(source + d * 6., mark - d * 9., accent, 2.5)
    o.draw_arc(mark, 10., 0., TAU, 28, o.INK, 6., true)
    o.draw_arc(mark, 10., 0., TAU, 28, accent, 3., true)
    if not choosing:
        return
    var cam: Camera3D = g.view.camera
    var previous := Vector2.INF
    var phase := 0.
    for sample in path:
        if cam.is_position_behind(sample):
            previous = Vector2.INF
            continue
        var pt: Vector2 = o._world(sample)
        if previous.is_finite() and pt.is_finite():
            var length := previous.distance_to(pt)
            # Limit near-camera jumps, carrying dash spacing over sample boundaries.
            if length > .01 and length < 1800.:
                var dir := (pt - previous) / length
                var start := -phase
                while start < length:
                    var a := previous + dir * maxf(start, 0.)
                    var b := previous + dir * minf(start + 12., length)
                    if start + 12. > 0. and _safe(a) and _safe(b):
                        o._line(a, b, Color("041527a0"), 5.)
                        o._line(a, b, accent, 2.5)
                    start += 22.
                phase = fposmod(phase + length, 22.)
        previous = pt
    if not cam.is_position_behind(target):
        var end: Vector2 = o._world(target)
        if _safe(end):
            o.draw_arc(end, 14., 0., TAU, 28, o.INK, 7., true)
            o.draw_arc(end, 14., 0., TAU, 28, accent, 3., true)
            o.draw_circle(end, 4., accent)

func _safe(pt: Vector2) -> bool:
    if pt.y < 334 and pt.x > 1360:
        return false
    if pt.y < 230 and pt.x < 330:
        return false
    return PREVIEW.has_point(pt)
