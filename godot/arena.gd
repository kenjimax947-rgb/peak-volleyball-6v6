extends Node3D
## Indoor volleyball hall. All dimensions are in metres. The mesh is visual
## only; the simulation owns the equivalent floor, posts, tape and antennae.

const FLOOR_SHADER = preload("res://arena/maple.gdshader")
const NET_SHADER = preload("res://arena/cord.gdshader")
const NET_POST = preload("res://assets/net_gear/post.glb")
const RIBBON = preload("res://arena/ribbon.gdshader")
const DUSK = preload("res://arena/dusk.gdshader")
const FLOOD = preload("res://arena/flood.gdshader")
const STRUCTURE = preload("res://arena/structure.gdshader")
const HOME_CREST = preload("res://assets/zafu.png")
const Tour = preload("res://campus/tour.gd")
var _away_crests: Array[Sprite3D] = []
const NAVY = Color("13243e")
const BLUE = Color("1257bb")
const CORAL = Color("d83d45")
const ICE = Color("caedff")
const TEAL = Color("53e0e5")
const STEEL = Color("425b77")
const LIGHT = Color("fffaf1")
const TIMBER = Color("835643")
const SIDE_SIGN_Z = -2.81
const GALLERY_Z = -4.78
const SEATS = [Color("122d50"),Color("234770"),Color("34587d"),Color("193669")]
const HOME = [Color("38bff8"),Color("2373e9"),Color("45cfde"),Color("1968ca")]
const AWAY = [Color("f65c4b"),Color("bd354e"),Color("ff9976"),Color("cc465d")]
const Fans = preload("res://spectators.gd")
const LETTER_FONT = ["Bahnschrift", "Arial", "Microsoft YaHei UI", "Helvetica Neue", "PingFang SC"]
enum Batch { SOLID, LIT, POLE, FAN }
var _batches: Array = [[], [], [], []]
var _structure := ShaderMaterial.new()
var _space := Transform3D.IDENTITY
var _rng := RandomNumberGenerator.new()
var _scores: Array[Label3D] = []
var _font := SystemFont.new()
var _home := 0
var _away := 0
var _bowl_shade := 1.0
var _ribbons: Array[ShaderMaterial] = []
var _status: Array[Label3D] = []
var _people: ShaderMaterial
var _reaction_time := 10.0
var _duration := 0.0
const Venues = preload("res://campus/venues.gd")
var _windows: Array[ShaderMaterial] = []
var _parquet: ShaderMaterial
var _school_labels: Array[Label3D] = []
var _court_labels: Array[Label3D] = []
var _stage_labels: Array[Label3D] = []
var _opponent_labels: Array[Label3D] = []
var _venue_labels: Array[Label3D] = []
var _frames := MultiMesh.new()
var _current := []


func _ready() -> void:
	_rng.seed = 9836
	_font.font_names = PackedStringArray(LETTER_FONT)
	_font.font_weight = 700
	_structure.shader = STRUCTURE
	_lighting()
	_court()
	_net()
	_roof()
	for side in 4:
		_grandstand(side)
	_space = Transform3D.IDENTITY
	_flush_meshes()
	_prepare_frames()
	set_campus("浙江农林大学", "杭州", "农林野球队", 1)
	set_score(_home, _away)
	set_process(false)


# The arena responds to actual ball contacts and referee decisions only.
# Audio is real-time even during assisted slow motion. Use the same clock.
func react(team: int, point: bool) -> void:
	var power := 1.0 if point else .45
	_duration = 2.55 if point else 1.25
	_reaction_time = 0.
	_people.set_shader_parameter("team",float(team))
	_people.set_shader_parameter("reaction_power",power)
	_people.set_shader_parameter("reaction_time",0.)
	for led in _ribbons:
		led.set_shader_parameter("side",float(team))
		led.set_shader_parameter("reaction_power",power)
		led.set_shader_parameter("reaction_time",0.)
	for label in _status:
		label.text = "POINT" if point else "SERVE"
		label.modulate = Color("60edff") if team==0 else Color("ff9779")
	set_process(true)


func reset_reaction() -> void:
	_reaction_time = 10.
	set_process(false)
	_people.set_shader_parameter("reaction_time",10.)
	for led in _ribbons:
		led.set_shader_parameter("reaction_time",10.)
	for label in _status:
		label.text = "V S"
		label.modulate = ICE


func _process(delta: float) -> void:
	_reaction_time += delta/maxf(.01,Engine.time_scale)
	if _reaction_time >= _duration:
		reset_reaction()
		return
	_people.set_shader_parameter("reaction_time",_reaction_time)
	for led in _ribbons:
		led.set_shader_parameter("reaction_time",_reaction_time)


func set_score(home: int, away: int) -> void:
	_home = home
	_away = away
	for idx in _scores.size():
		var value := home if idx % 2 == 0 else away
		var digits := "%02d" % value
		if _scores[idx].text != digits:
			_scores[idx].text = digits


func _lighting() -> void:
	var sky := WorldEnvironment.new()
	sky.name = "Arena environment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("111d35")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e5f1ff")
	# Compatibility works in display space. A horizontal white surface sees
	# about one unit total after the two directional cosine factors.
	env.ambient_light_energy = 0.64
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	sky.environment = env
	add_child(sky)
	var key := DirectionalLight3D.new()
	key.name = "Skylight"
	key.rotation_degrees = Vector3(-61, -31, 0)
	key.light_color = Color("fff1df")
	key.light_energy = 0.394
	key.shadow_enabled = true
	key.shadow_bias = 0.025
	key.shadow_normal_bias = 0.7
	key.directional_shadow_max_distance = 33.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.name = "Clerestory fill"
	fill.rotation_degrees = Vector3(-27, 153, 4)
	fill.light_color = Color("d3e9ff")
	fill.light_energy = 0.263
	add_child(fill)


func _panel(size: Vector2, at: Vector3, shader: Shader, flat: bool) -> MeshInstance3D:
	var ob := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if shader == DUSK: _windows.append(mat)
	if flat:
		var plane := PlaneMesh.new()
		plane.size = size
		ob.mesh = plane
	else:
		var quad := QuadMesh.new()
		quad.size = size
		ob.mesh = quad
	ob.material_override = mat
	ob.transform = _space * Transform3D(Basis.IDENTITY,at)
	ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ob)
	return ob


func _court() -> void:
	var parquet := _panel(Vector2(38.1,45), Vector3.ZERO, FLOOR_SHADER, true)
	parquet.name = "Maple court"
	_parquet = parquet.material_override
	for sign_z: int in [-1, 1]:
		_space = Transform3D(Basis(Vector3.UP, 0 if sign_z < 0 else PI), Vector3(0,0,11.25 * sign_z))
		var lettering := _caption("Z  A  F  U     /     V O L L E Y B A L L", Vector3(0,.005,0), .36, Color("72c2c3"))
		_court_labels.append(lettering)
		lettering.rotate_object_local(Vector3.RIGHT,-PI/2)
	_space = Transform3D.IDENTITY


func _net() -> void:
	var mesh := _panel(Vector2(9.6,1), Vector3(0,1.93,0), NET_SHADER, false)
	mesh.name = "10 cm net"
	_box(Vector3(0,2.395,0),Vector3(9.6,.07,.036),LIGHT)
	_box(Vector3(0,1.455,0),Vector3(9.6,.05,.014),LIGHT)
	for s: int in [-1,1]:
		_box(Vector3(s*4.5,1.93,0),Vector3(.05,1,.014),LIGHT)
		_box(Vector3(s*4.795,1.93,0),Vector3(.022,1,.014),ICE)
		for k in 18:
			_pole(Vector3(4.5*s,1.63+.1*k,0),Vector3(4.5*s,1.73+.1*k,0),.014,CORAL if k % 2 else LIGHT)
		# The four eyelets sit on the tape at x = ±4.795 m.
		var post := NET_POST.instantiate() as Node3D
		post.name = "West standard" if s < 0 else "East standard"
		post.position.x = 5.0 * s
		if s < 0:
			post.rotation.y = PI
		add_child(post)


func _roof_height(x: float) -> float:
	return 15.2 - absf(x)*.119


func _roof() -> void:
	# Keep the rigging darker than the balls that pass in front of it.
	_box(Vector3(0,15.42,0),Vector3(38.4,.24,45),Color("0b152e"))
	for s: int in [-1,1]:
		_box(Vector3(9.5*s,14.1,0),Vector3(19.2,.115,45),Color("192842"),Basis(Vector3.BACK,-s*.118))
		for i in 13:
			var x := s*(.4+1.48*i)
			_box(Vector3(x,_roof_height(x)-.12,0),Vector3(.078,.13,45),Color("283951"))
		for x in [4.9,10.5,16.3]:
			_box(Vector3(x*s,11.99,0),Vector3(.16,.21,44.),NAVY)
			_glow(Vector3(x*s,11.87,0),Vector3(.064,.036,43.8),Color("4f91be"))
	for row in range(-4,5):
		var z := row*5.25
		for s: int in [-1,1]:
			var center := Vector3(0,15.,z)
			var end := Vector3(s*19,12.75,z)
			_beam(center,end,.136,STEEL)
			_beam(center-Vector3.UP*.91,end-Vector3.UP*.91,.135,Color("5d7791"))
			for k in 16:
				var a := center.lerp(end,k/16.)
				var b := center.lerp(end,(k+1)/16.)
				_beam(a-Vector3.UP*(.91 if k%2 else 0.),b-Vector3.UP*(0. if k%2 else .91),.066,Color("435671"))
			for x in [4.9,10.5,16.3]:
				var mount := Vector3(s*x,11.85,z)
				_beam(mount,Vector3(s*x,_roof_height(x)-1,z),.055,STEEL)
				var tilt := Basis(Vector3.BACK,-s*x*.033)
				_box(mount,Vector3(2.73,.15,.52),Color("0d1c32"),tilt)
				for cell in range(-2,3):
					_glow(mount+tilt*Vector3(cell*.524,-.09,0),Vector3(.474,.038,.397),Color("ecf8ff"),tilt)
				var lamp := _panel(Vector2(5.8,2.34),mount-Vector3.UP*.18,FLOOD,false)
				lamp.basis = tilt*Basis(Vector3.RIGHT,PI/2)
	# Suspended line arrays flanking each scoreboard.
	for s: int in [-1,1]:
		for end: int in [-1,1]:
			var anchor := Vector3(6.73*s,11.74,17.4*end)
			_beam(anchor,anchor+Vector3(0,1.98,0),.066,STEEL)
			for i in 6:
				var at := anchor-Vector3(0,i*.35,end*.013*i*i)
				var tilt := Basis(Vector3.RIGHT,-end*i*.082)
				_box(at,Vector3(.86,.33,.69),Color("0a1427"),tilt)
				_box(at+tilt*Vector3(0,0,-end*.35),Vector3(.76,.292,.022),Color("1b283d"),tilt)
				_glow(at+tilt*Vector3(.315,0,-end*.365),Vector3(.033,.033,.009),TEAL)


func _grandstand(side: int) -> void:
	var is_end := side % 2 == 0
	var front := 16.8 if is_end else 13.4
	var span := 38. if is_end else 33.6
	var yaw := -side * PI / 2
	var orient := Basis(Vector3.UP,yaw)
	_space = Transform3D(orient,-orient.z*front)
	var wall := -5.6
	var half := span*.5
	_box(Vector3(0,6.43,wall),Vector3(span,12.86,.18),Color("142442"))
	if not is_end:
		# End-wall returns above the last seating bays.
		for sign_x: int in [-1,1]:
			var cap := sign_x*19.6
			_box(Vector3(cap,6.43,wall),Vector3(5.6,12.86,.18),NAVY)
			_panel(Vector2(5.6,2.54),Vector3(cap,10.885,wall+.14),DUSK,false)
			for k in range(1,6):
				_box(Vector3(sign_x*(16.8+k*.93),10.88,wall+.231),Vector3(.058,2.57,.063),NAVY)
	_box(Vector3(0,8.86,wall+.15),Vector3(span,1.42,.24),TIMBER)
	for k in int(span/.31):
		_box(Vector3(k*.31-half,8.86,wall+.3),Vector3(.086,1.42,.084),Color("402e3c"))
	_glow(Vector3(0,8.08,wall+.48),Vector3(span,.075,.04),Color("ffaf65"))
	_box(Vector3(0,7.93,wall+.31),Vector3(span,.19,.47),NAVY)
	var bays := 8 if is_end else 7
	var width := span/bays
	_panel(Vector2(span,2.54),Vector3(0,10.885,wall+.14),DUSK,false)
	for k in bays:
		var x := -half+(k+.5)*width
		for j in range(1,5):
			_box(Vector3(x+width*(j/5.-.5),10.88,wall+.231),Vector3(.058,2.57,.063),NAVY)
		_box(Vector3(x,10.02,wall+.233),Vector3(width,.053,.063),STEEL)
	for idx in (bays+1):
		var x := -half+idx*width
		_box(Vector3(x,6.36,wall+.37),Vector3(.264,12.72,.44),NAVY)
		_beam(Vector3(x,9.16,wall+.58),Vector3(x,12.41,wall+2.44),.157,STEEL)
		_glow(Vector3(x,8.84,wall+.602),Vector3(.065,1.38,.025),Color("ffc490"))
	_box(Vector3(0,9.56,wall+.25),Vector3(span,.154,.51),NAVY)
	_box(Vector3(0,12.34,wall+.22),Vector3(span,.26,.55),NAVY)
	if is_end:
		_box(Vector3(0,13.5,wall),Vector3(span,2.91,.17),NAVY)
		_scoreboard()
		_box(Vector3(0,10.98,-1.80),Vector3(10.85,1.28,.17),NAVY)
		_school_labels.append(_caption("",Vector3(0,10.98,-1.69),.84,LIGHT))
	else:
		# Hang the sign in front of the deepest arch. Keep the bottom edge
		# clear of the upper deck, including arms raised on a point.
		_box(Vector3(0,8.85,SIDE_SIGN_Z),Vector3(14.48,1.36,.16),NAVY)
		for x in [-6.36,6.36]:
			_beam(Vector3(x,9.47,SIDE_SIGN_Z),Vector3(x,13.31,SIDE_SIGN_Z),.067,STEEL)
		_school_labels.append(_caption("",Vector3(0,8.85,SIDE_SIGN_Z+.13),.79,LIGHT))
	# Seven raked terraces interrupted by stair aisles and a service portal.
	var count := 28 if is_end else 25
	for row in 7:
		# Gallery overhang casts increasingly cool shade on the back rows.
		_bowl_shade = .79-.062*row
		var y := .71+.437*row
		var z := -.396-.746*row
		_box(Vector3(0,y*.5,z),Vector3(span,y,.747),Color("475971"))
		_box(Vector3(0,y-.069,z+.372),Vector3(span,.08,.015),Color("1c3656"))
		for step in range(-count,count+1):
			var x := step*.643
			if abs(step)%10 == 5:
				_box(Vector3(x,y+.091,z-.18),Vector3(.635,.183,.36),STEEL)
				_box(Vector3(x,y+.19,z-.029),Vector3(.605,.012,.047),Color("ffcc81"))
				# Recessed aisle guide lights, staggered along the risers.
				if row%2==0:
					_glow(Vector3(x+.213*signi(step),y+.107,z+.007),Vector3(.121,.028,.014),Color("d4ad75"))
				continue
			if not is_end and absi(step)<3 and row<5:
				continue
			var color: Color = SEATS[((row>>1)+side+_rng.randi_range(0,1))%4]
			_box(Vector3(x,y+.421,z),Vector3(.512,.115,.42),color)
			_box(Vector3(x,y+.636,z-.195),Vector3(.516,.52,.08),color,Basis(Vector3.RIGHT,-.124))
			if _rng.randf() < .92-.034*row:
				_fan(Vector3(x,y+.432,z),side)
	_bowl_shade = 1.0
	if not is_end:
		_box(Vector3(0,1.465,.095),Vector3(3.61,2.93,.58),NAVY)
		_box(Vector3(0,1.282,.406),Vector3(3.06,2.5,.045),Color("0a1625"))
		_box(Vector3(0,1.212,.443),Vector3(.024,2.41,.03),STEEL)
		_glow(Vector3(0,2.765,.4),Vector3(.71,.132,.028),TEAL)
	# Keep 1.5 m above the last seat for waving arms. The ribbon is also
	# the fascia of a narrow two-row upper deck.
	_box(Vector3(0,5.55,-3.94),Vector3(span,.76,3.2),NAVY)
	for tier in 2:
		var y := 5.94+tier*.46
		var z := -3.12-tier*.84
		_box(Vector3(0,y-.23,z),Vector3(span,.45,.86),Color("243a51"))
		_bowl_shade = .56-.13*tier
		for i in range(-count,count+1):
			var x := i*.643
			if abs(i)%10==5 or (is_end and absf(x)<5.9):
				continue
			_box(Vector3(x,y+.637,z-.24),Vector3(.54,.52,.07),SEATS[0])
			_box(Vector3(x,y+.42,z),Vector3(.54,.12,.44),SEATS[0])
			if _rng.randf() < .80:
				_fan(Vector3(x,y+.45,z),side)
	_bowl_shade = 1.
	for idx in (int(span/1.3)+1):
		_box(Vector3(-half+idx*1.3,6.17,-2.34),Vector3(.05,.72,.05),STEEL)
	for h in [6.18,6.53]:
		_box(Vector3(0,h,-2.34),Vector3(span,.045,.06),STEEL)
	var parts := 5
	var strip_width := 31.42 if is_end else 38.16
	if not is_end:
		for s: int in [-1,1]:
			_box(Vector3(s*17.945,5.55,-2.48),Vector3(2.29,.76,.30),NAVY)
	_strip(Vector3(0,5.595,-2.28),strip_width,.83,parts,true)
	_glow(Vector3(0,5.11,-2.39),Vector3(strip_width,.035,.051),Color("3d81ac"))
	for k in range(-2,3):
		var title := "" if k%2 else "PEAK  VOLLEY"
		var sign_text := _caption(title,Vector3((k+.023)*strip_width/parts,5.6,-2.232),.45,ICE)
		if k%2: _school_labels.append(sign_text)
		elif k==0: _stage_labels.append(sign_text)
	_adboards(is_end)
	if not is_end:
		_courtside(side)
	_space = Transform3D.IDENTITY


func _strip(at: Vector3, width: float, height: float, parts: int, upper: bool) -> void:
	var panel := _panel(Vector2(width,height),at,RIBBON,false)
	var led: ShaderMaterial = panel.material_override
	led.set_shader_parameter("bays",float(parts))
	led.set_shader_parameter("upper_deck",upper)
	_ribbons.append(led)


func _fan(at: Vector3, side: int, staff: bool = false) -> void:
	var hue: Color = Fans.SHIRTS[_rng.randi_range(0,Fans.SHIRTS.size()-1)]
	var home := at.x<0. if side%2==0 else side==3
	if _rng.randf()<.52:
		hue = (HOME if home else AWAY)[_rng.randi_range(0,3)]
	if staff:
		hue = Color("cddfe9")
	var variant := _rng.randi_range(0,Fans.COUNT-1)
	if staff:
		variant = 3
	elif variant==2 and at.y>3.1 and at.y<5.:
		# The back two rows lack vertical clearance for cheering sticks.
		variant = 4
	var scale_y := _rng.randf_range(.85,1.09)
	var lean := _rng.randf_range(-.11,.11)
	var face_court := clampf(-at.x*.047,-.49,.49)+lean
	var pose := Basis(Vector3.UP,face_court)*Basis(Vector3.BACK,lean*.70)
	if not staff:
		pose *= Basis(Vector3.RIGHT,(scale_y-.96)*.77)
	var size := Vector3(.95+lean*.88,scale_y,1.)
	hue.a = 1.0 if staff else _bowl_shade*.94
	_batches[Batch.FAN].append([_space*Transform3D(pose.scaled_local(size),at),hue,variant])


func _scoreboard() -> void:
	var y := 8.22
	var z := -1.91
	_box(Vector3(0,y,z),Vector3(10.92,3.66,.46),Color("101b31"))
	_glow(Vector3(0,y,z+.238),Vector3(10.58,3.37,.036),Color("071021"))
	_glow(Vector3(0,y+1.696,z+.26),Vector3(10.68,.058,.031),Color("699dbc"))
	_status.append(_caption("V S",Vector3(0,y+1.02,z+.286),.37,ICE))
	_caption(":",Vector3(0,y-.39,z+.286),1.67,ICE)
	for s: int in [-1,1]:
		var color := Color("60dcff") if s<0 else Color("ff8568")
		var ink := Color("13427b") if s<0 else Color("782233")
		_beam(Vector3(s*4.18,y+1.76,z),Vector3(s*4.18,13.15,z),.07,STEEL)
		_glow(Vector3(s*5.22,y,z+.27),Vector3(.126,3.29,.02),color)
		_glow(Vector3(s*2.90,y+1.02,z+.27),Vector3(4.21,.97,.015),ink)
		for k in 3:
			_glow(Vector3(s*(4.31+k*.21),y-.415,z+.27),Vector3(.118,1.83,.016),ink,Basis(Vector3.BACK,.14*s))
		var label := "农 林" if s<0 else ""
		if s<0:_crest(HOME_CREST,Vector3(-3.96,y+1.02,z+.33),.821)
		var team_label := _caption(label,Vector3(-2.39 if s<0 else 2.75,y+1.03,z+.31),.66,LIGHT)
		if s>0: _opponent_labels.append(team_label)
		var value := _caption("00",Vector3(s*2.75,y-.457,z+.307),2.11,color)
		_scores.append(value)
		_pennant(s)


func _pennant(side: int) -> void:
	# The two club banners hang on rails clear of the gallery balustrade.
	var base := Vector3(side*10.65,8.59,-2.08)
	var dye := BLUE if side < 0 else CORAL
	var accent := TEAL if side < 0 else Color("ffba67")
	_box(base,Vector3(1.84,3.17,.051),dye)
	_box(base+Vector3(0,1.607,0),Vector3(2.07,.074,.085),STEEL)
	_box(base+Vector3(0,-1.46,.033),Vector3(1.84,.21,.029),accent)
	for edge: int in [-1,1]:
		_box(base+Vector3(edge*.825,0,.033),Vector3(.02,3.14,.02),accent)
		_box(base+Vector3(edge*.29,-.64,.052),Vector3(.68,.118,.028),LIGHT,Basis(Vector3.BACK,edge*.49))
		_box(base+Vector3(edge*.29,-.888,.052),Vector3(.68,.063,.028),accent,Basis(Vector3.BACK,edge*.49))
	var badge := _crest(HOME_CREST if side<0 else Tour.crest(0),base+Vector3(0,.515,.072),1.4 if side<0 else 1.53)
	if side>0: _away_crests.append(badge)


func _crest(texture: Texture2D, at: Vector3, diameter: float) -> Sprite3D:
	var crest := Sprite3D.new()
	crest.texture = texture
	crest.pixel_size = diameter/texture.get_width()
	crest.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crest.double_sided = false
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crest.transform = _space*Transform3D(Basis.IDENTITY,at)
	add_child(crest)
	return crest


func _adboards(is_end: bool) -> void:
	var width := 5.16
	var z := 1.24
	for k in range(-2,3):
		if not is_end and k==0:continue
		var x := k*width
		_box(Vector3(x,.485,z),Vector3(width-.012,.97,.32),NAVY)
		_box(Vector3(x,.054,z+.17),Vector3(width,.108,.05),Color("102741"))
		if is_end or absi(k)==2:
			var label := "" if k%2 else "PEAK  VOLLEY"
			var board := _caption(label,Vector3(x+.242,.53,z+.214),.445,LIGHT)
			if k%2: _venue_labels.append(board)
	if is_end:
		_strip(Vector3(0,.512,z+.176),width*5.,.833,5,false)
	else:
		for sign_x: int in [-1,1]:
			_strip(Vector3(sign_x*width*1.5,.512,z+.176),width*2.,.833,2,false)


func _courtside(side: int) -> void:
	# Both banks sit beyond the run-out, leaving the entire free zone open.
	if side == 3:
		_box(Vector3(0,.407,2.32),Vector3(4.41,.811,.84),NAVY)
		_box(Vector3(0,.84,2.32),Vector3(4.49,.065,.9),STEEL)
		_glow(Vector3(0,.445,2.75),Vector3(4.21,.666,.024),Color("0d3153"))
		_caption("OFFICIALS",Vector3(0,.455,2.781),.34,TEAL)
		for n in range(-1,2):
			var x := n*1.27
			_box(Vector3(x,.47,1.565),Vector3(.55,.079,.45),NAVY)
			_box(Vector3(x,.707,1.35),Vector3(.55,.524,.066),NAVY)
			_fan(Vector3(x,.496,1.56),side,true)
			_box(Vector3(x,.911,2.22),Vector3(.41,.052,.27),Color("081523"))
			_box(Vector3(x,1.066,2.347),Vector3(.427,.303,.034),Color("1e2738"),Basis(Vector3.RIGHT,.2))
			_glow(Vector3(x,1.064,2.373),Vector3(.082,.026,.018),ICE)
	else:
		# Low camera riser with tripod, pedestal monitor and a matte lens hood.
		_box(Vector3(0,.091,1.825),Vector3(2.5,.18,1.72),Color("122137"))
		for i in 3:
			var leg := Vector3(sin(TAU*i/3.),0.,cos(TAU*i/3.))*.62
			_beam(Vector3(0,1.53,1.755),Vector3(0,.18,1.755)+leg,.063,STEEL)
		_box(Vector3(0,1.46,1.755),Vector3(.198,.27,.25),NAVY)
		_box(Vector3(0,1.756,1.755),Vector3(.43,.383,.65),Color("0d1627"))
		_box(Vector3(0,2.036,1.535),Vector3(.335,.209,.105),STEEL)
		_pole(Vector3(0,1.76,2.03),Vector3(0,1.76,2.5),.152,Color("0b1320"))
		_pole(Vector3(0,1.76,2.502),Vector3(0,1.76,2.515),.118,Color("264257"))
		_glow(Vector3(.157,1.89,2.088),Vector3(.059,.04,.022),CORAL)
	for sign_x: int in [-1,1]:
		# Folding chairs, gear cases and water bottles for both teams.
		var dye := Color("164991") if (side==1)==(sign_x==1) else Color("9a2d42")
		for k in 5:
			var x := sign_x*(5.14+.76*k)
			for dx in [-.212,.212]:
				for dz in [-.21,.21]:
					_beam(Vector3(x+dx,.014,2.2+dz),Vector3(x+dx,.506,2.2-dz),.033,STEEL)
			_box(Vector3(x,.49,2.2),Vector3(.55,.082,.49),NAVY)
			_box(Vector3(x,.736,1.957),Vector3(.545,.52,.068),dye,Basis(Vector3.RIGHT,-.14))
			_box(Vector3(x,.909,1.968),Vector3(.443,.036,.021),ICE)
		_box(Vector3(sign_x*4.,.263,2.228),Vector3(.842,.52,.566),dye)
		_box(Vector3(sign_x*4.,.529,2.228),Vector3(.89,.081,.615),LIGHT)
		for k in 3:
			var base := Vector3(sign_x*(3.797+k*.18),.57,2.26)
			_pole(base,base+Vector3.UP*.246,.057,Color("7eaec0"))
			_pole(base+Vector3.UP*.237,base+Vector3.UP*.284,.04,dye)


func _caption(content: String, at: Vector3, height: float, ink: Color) -> Label3D:
	var label := Label3D.new()
	label.font = _font
	label.font_size = 80
	label.pixel_size = height / 80.0
	label.text = content
	label.outline_size = 0
	label.modulate = ink
	label.shaded = false
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.transform = _space * Transform3D(Basis.IDENTITY,at)
	add_child(label)
	return label


func _instance(batch: int, at: Vector3, size: Vector3, color: Color, rot: Basis) -> void:
	var t := _space * Transform3D(rot.scaled_local(size),at)
	if _bowl_shade < 1.0:
		color = NAVY.lerp(color, _bowl_shade)
	_batches[batch].append([t,color])


func _box(at: Vector3, size: Vector3, color: Color, rot: Basis = Basis.IDENTITY) -> void:
	_instance(Batch.SOLID,at,size,color,rot)


func _glow(at: Vector3, size: Vector3, color: Color, rot: Basis = Basis.IDENTITY) -> void:
	_instance(Batch.LIT,at,size,color,rot)


func _beam(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var d := b-a
	_box((a+b)*.5,Vector3(width,d.length(),width),color,Basis(Quaternion(Vector3.UP,d.normalized())))


func _pole(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var d := b-a
	_instance(Batch.POLE,(a+b)*.5,Vector3(radius,d.length(),radius),color,Basis(Quaternion(Vector3.UP,d.normalized())))


func _flush_meshes() -> void:
	var tube := CylinderMesh.new()
	tube.height = 1.
	tube.top_radius = 1.
	tube.bottom_radius = 1.
	tube.radial_segments = 16
	tube.rings = 0
	var shapes := [BoxMesh.new(),BoxMesh.new(),tube]
	for variant in Fans.COUNT:
		shapes.append(Fans.new().build(variant))
	_people = Fans.material()
	for batch in _batches.size():
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .81
		if batch == Batch.LIT:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# Keep the audience behind the camera out of the visible draw list.
		var crowd := batch == Batch.FAN
		var bays := []
		for i in (4*Fans.COUNT if crowd else 1):
			bays.append([])
		for item: Array in _batches[batch]:
			var t: Transform3D = item[0]
			var sector := 0
			if crowd:
				if absf(t.origin.z)>16.66:
					sector = 0 if t.origin.z<0.0 else 2
				else:
					sector = 1 if t.origin.x>0.0 else 3
				sector = sector*Fans.COUNT+item[2]
			bays[sector].append(item)
		for bay: Array in bays:
			if bay.is_empty():
				continue
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			# Compatibility packs the instance colour ahead of custom data.
			# Keep a white multiplier so the vertex skin palette is preserved.
			multi.use_colors = true
			multi.use_custom_data = crowd
			multi.mesh = shapes[batch+bay[0][2]] if crowd else shapes[batch]
			multi.instance_count = bay.size()
			for i in multi.instance_count:
				multi.set_instance_transform(i,bay[i][0])
				if crowd:
					multi.set_instance_color(i,Color.WHITE)
					multi.set_instance_custom_data(i,bay[i][1])
				else:
					multi.set_instance_color(i,bay[i][1])
			var inst := MultiMeshInstance3D.new()
			inst.name = ["Structure", "LEDs", "Posts", "Spectators"][batch]
			inst.multimesh = multi
			inst.material_override = _people if crowd else (_structure if batch==Batch.SOLID else mat)
			if crowd:
				inst.extra_cull_margin = .65
			# The roof must not shadow the entire court.
			if batch != Batch.POLE:
				inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(inst)
	_batches.clear()


func _prepare_frames() -> void:
	# One draw call shared by every campus. Neither fans nor lighting need
	# rebuilding when browsing the route.
	var frames := MultiMeshInstance3D.new()
	frames.name = "Campus gallery"
	_frames.transform_format = MultiMesh.TRANSFORM_3D
	_frames.use_colors = true
	_frames.mesh = BoxMesh.new()
	frames.multimesh = _frames
	frames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frames.material_override = _structure
	add_child(frames)


func set_campus(school: String, city: String, opponent: String, stage_number: int) -> void:
	var request := [school, city, opponent, stage_number]
	if _current == request: return
	_current = request
	for badge in _away_crests:
		badge.texture = Tour.crest(stage_number-1)
	var theme := Venues.design(school, city)
	var style: int = theme[0]
	var dye: Color = theme[1]
	var accent: Color = theme[2]
	for sign_text in _school_labels:
		if not sign_text.has_meta("size"):
			sign_text.set_meta("size", sign_text.pixel_size)
		var size: float = sign_text.get_meta("size")
		var width := 4.45 if size < .007 else 10.05
		sign_text.pixel_size = minf(size, width / maxf(1, school.length()) / 80.)
		sign_text.text = school
	for label in _stage_labels:
		label.text = "第 %03d 关" % stage_number
	for label in _court_labels:
		label.text = school + "     /     " + city
		label.modulate = accent
	for label in _opponent_labels:
		label.text = opponent
		label.pixel_size = minf(.64, 3.9 / maxf(1,opponent.length())) / 80.
	for label in _venue_labels:
		label.text = Venues.title(school,city)
	for led in _ribbons:
		led.set_shader_parameter("dye",Vector3(dye.r,dye.g,dye.b))
		led.set_shader_parameter("rim",Vector3(accent.r,accent.g,accent.b))
	for panel in _windows:
		panel.set_shader_parameter("hills",style in [Venues.GROVE, Venues.GABLE, Venues.TIDE])
		panel.set_shader_parameter("horizon",Vector3(.14,.36,.56)+Vector3(accent.r,accent.g,accent.b)*.41)
	_parquet.set_shader_parameter("free_zone",dye)
	_parquet.set_shader_parameter("maple",Color("cc9659") if style in [Venues.GROVE, Venues.FAN] else Color("c28e58"))
	_gallery(style, theme[3], accent)


func _gallery(style: int, frame: Color, accent: Color) -> void:
	# Reuse the arena's metre-based beam helpers for a separate decorative
	# batch. The framing stays above the spectators and behind the score.
	_batches = [[]]
	for side in 4:
		var orient := Basis(Vector3.UP, -side * PI / 2)
		var ends := side % 2 == 0
		_space = Transform3D(orient, -orient.z * (21.58 if ends else 13.4-GALLERY_Z))
		var bays := 8 if ends else 7
		var span := 38. if ends else 33.6
		var width := span / bays
		if not ends:
			# Brushed edging plus short chevrons keyed to each campus.
			var depth := SIDE_SIGN_Z-GALLERY_Z+.10
			for side_x in [-1.,1.]:
				_box(Vector3(0,8.85+side_x*.65,depth),Vector3(14.48,.042,.026),frame)
				for k in 3:
					var trim := Vector3(side_x*(5.83+.32*k),8.85,depth)
					_box(trim,Vector3(.159,1.03,.026),accent if k==0 else frame,Basis(Vector3.BACK,side_x*.238))
		for i in bays:
			var x := (i + .5) * width - span * .5
			var low := Vector3(x, 8.15, 0.)
			var high := Vector3(x, 12.22, 1.09)
			var reach := Vector3.RIGHT * width * .5
			match style:
				Venues.GROVE:
					# Branching timber columns, paired like a bamboo grove.
					var joint := low.lerp(high,.43)
					_beam(low,joint,.31,frame)
					for s: int in [-1,1]:
						_beam(joint,high+reach*s,.19,frame)
						_beam(joint+Vector3.UP*.6,high+reach*s*.54,.088,accent)
				Venues.GABLE:
					for s: int in [-1,1]:
						var eave := high+reach*s-Vector3.UP*1.42
						_beam(eave,high,.29,Color("122036"))
						_beam(eave-Vector3.UP*.23,high-Vector3.UP*.23,.14,frame)
				Venues.TIDE:
					for j in 7:
						var offset := (j-3)/3.5
						var top := high+reach*offset
						var drop := 1.4+.8*sin((x+width*offset*.5)*.93)
						_beam(top,top-Vector3.UP*drop,.115,frame if j%2 else accent)
				Venues.FAN:
					for j in range(-3,4):
						_beam(low,high+reach*(j/3.),.12,frame if j%2 else accent)
				Venues.LATTICE:
					for s: int in [-1,1]:
						_beam(low+reach*s,high-reach*s,.15,frame)
						_beam(low.lerp(high,.5),high-reach*s,.18,accent)
				Venues.VAULT:
					for j in 10:
						var a := PI*j/10.
						var b := PI*(j+1)/10.
						var center := high-Vector3.UP*2.62
						_beam(center+reach*cos(a)+Vector3.UP*2.62*sin(a), center+reach*cos(b)+Vector3.UP*2.62*sin(b),.205,accent)
					_beam(low+reach,high+reach-Vector3.UP*2.62,.27,frame)
	_space = Transform3D.IDENTITY
	_frames.instance_count = _batches[0].size()
	for i in _frames.instance_count:
		_frames.set_instance_transform(i,_batches[0][i][0])
		_frames.set_instance_color(i,_batches[0][i][1])
	_batches.clear()

