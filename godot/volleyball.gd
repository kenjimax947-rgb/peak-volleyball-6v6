extends RigidBody3D
## Jolt owns integration, ball rotation, surface contact and post-point bounce.
const Air=preload("res://air.gd")
const Art=preload("res://ball_art.gd")
const INERTIA:=.666667*Air.MASS*Air.R*Air.R
var age:=0.
var in_play:=false
var flight_id:=0
var last_position:=Vector3.ZERO
var local_clock:=0.
var bounces:=0
var last_hardware:=""
var skin:Node3D

func setup(draw:bool)->void:
    name="比赛用球"
    mass=Air.MASS
    inertia=Vector3.ONE*INERTIA
    linear_damp_mode=DAMP_MODE_REPLACE
    angular_damp_mode=DAMP_MODE_REPLACE
    linear_damp=0.
    angular_damp=Air.SPIN_LOSS
    can_sleep=false
    continuous_cd=true
    max_contacts_reported=12
    contact_monitor=true
    collision_layer=2
    collision_mask=1
    var mat:=PhysicsMaterial.new()
    mat.bounce=.71
    mat.friction=.42
    physics_material_override=mat
    var sh:=CollisionShape3D.new()
    sh.shape=SphereShape3D.new()
    sh.shape.radius=Air.R
    add_child(sh)
    if draw:
        skin=Art.new()
        add_child(skin)
    freeze=true

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
    if freeze: return
    state.linear_velocity+=Air.aerodynamic(state.linear_velocity,state.angular_velocity,age)*state.step
    age+=state.step
    local_clock+=state.step

func hold(where:Vector3)->void:
    if not freeze: freeze=true
    in_play=false
    linear_velocity=Vector3.ZERO
    angular_velocity=Vector3.ZERO
    global_position=where
    last_position=where

func launch(velocity:Vector3,w:Vector3)->void:
    # The only kinematic state is a held ball. The throw and every later
    # contact change momentum at its current position, with no flight tween.
    freeze=false
    sleeping=false
    in_play=true
    bounces=0
    last_hardware=""
    last_position=global_position
    strike(velocity,w)

static func spin_after(desired_spin:Vector3,arm:Vector3,impulse:Vector3)->Vector3:
    # Reduce the contact force plus wrist couple to a central impulse and
    # a single net torque. Two large opposing impulses can individually
    # saturate Jolt's angular limit before they cancel.
    var off_axis:=arm.cross(impulse).limit_length(.0065)
    return (desired_spin+off_axis/INERTIA).limit_length(Air.MAX_SPIN)

func strike(desired_velocity:Vector3,desired_spin:Vector3,arm:Vector3=Vector3.ZERO)->Vector3:
    var impulse:Vector3=(desired_velocity.limit_length(Air.MAX_SPEED)-linear_velocity)*mass
    var spin:=spin_after(desired_spin,arm,impulse)
    apply_central_impulse(impulse)
    apply_torque_impulse((spin-angular_velocity)*INERTIA)
    age=0.
    flight_id+=1
    last_position=global_position
    return spin

func deflect(normal:Vector3,hand_velocity:Vector3,restitution:float)->Array:
    var n:=normal.normalized()
    var incoming:=linear_velocity-hand_velocity
    var speed:=incoming.dot(n)
    if speed>=0.: return []
    var tangent:=incoming-n*speed
    var v:=linear_velocity-n*(1.+restitution)*speed-tangent*.18
    var w:=angular_velocity*.54+n.cross(tangent)*.53
    v=v.limit_length(Air.MAX_SPEED)
    w=strike(v,w,-n*Air.R)
    return [v,w]
