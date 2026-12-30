extends Node3D
## All court geometry is static Jolt collision. Contact names feed the referee.
func _ready()->void:
    _box("Floor",Vector3(0,-.10,0),Vector3(54,.20,58),0.,.58)
    _box("Mesh",Vector3(0,1.91,0),Vector3(9.6,.96,.025),.60,.8)
    _box("Tape",Vector3(0,2.39,0),Vector3(9.6,.068,.036),.40,.65)
    _round("Cord",Vector3(0,2.414,0),.016,9.6,true,.29)
    _box("Ceiling",Vector3(0,12.38,0),Vector3(38,.21,44),.3,.45)
    for s in [-1.,1.]:
        _round("Antenna"+str(s),Vector3(s*4.5,2.93,0),.014,1.0,false,.22)
        _round("Post"+str(s),Vector3(s*5.,1.31,0),.108,2.62,false,.27)

func _make(label:String,at:Vector3,shape:Shape3D,absorption:float,friction:float)->StaticBody3D:
    var body:=StaticBody3D.new()
    body.name=label
    body.collision_layer=1
    body.collision_mask=6
    body.position=at
    var col:=CollisionShape3D.new()
    col.shape=shape
    body.add_child(col)
    var mat:=PhysicsMaterial.new()
    mat.absorbent=true
    mat.bounce=absorption
    mat.friction=friction
    body.physics_material_override=mat
    add_child(body)
    return body

func _box(label:String,at:Vector3,size:Vector3,absorption:float,friction:float)->void:
    var shape:=BoxShape3D.new()
    shape.size=size
    _make(label,at,shape,absorption,friction)

func _round(label:String,at:Vector3,r:float,length:float,across:bool,absorption:float)->void:
    var shape:=CylinderShape3D.new()
    shape.radius=r
    shape.height=length
    var body:=_make(label,at,shape,absorption,.44)
    if across:body.rotation.z=PI*.5
