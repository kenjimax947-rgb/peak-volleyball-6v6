extends Node3D
## The 18 rolled panels come from blender/match_ball.py. The rigid body
## supplies translation and rotation, with the same 105 mm contact radius.
const RADIUS := 0.105
const PANELS := preload("res://assets/match_ball/panels.res")
const ATLAS := preload("res://assets/match_ball/leather.res")
static var _leather: ShaderMaterial

const LEATHER := """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
    vec2 mm = UV * vec2(50., 150.);
    vec2 border = min(mm, vec2(50., 150.) - mm);
    float edge = min(border.x, border.y);
    float pixel = max(length(dFdx(mm)), length(dFdy(mm)));
    float soft = max(0.09, 0.46 * pixel);
    float groove = (1.0 - smoothstep(0.38-soft, 0.38+soft, edge))
        * (1.0 - smoothstep(1.2, 6.0, pixel));
    float trim = (1.0 - smoothstep(0.12, 1.2+soft, abs(edge - 0.87)))
        * (1.0 - smoothstep(0.28, 2.0, pixel));
    // Keep mip samples within the selected panel even in long shots.
    float k = floor(UV2.x + 0.5);
    vec2 tile = vec2(mod(k,2.), floor(k*.5));
    vec2 pad = clamp(pixel * vec2(.009, .003), vec2(.0015), vec2(.24));
    vec2 coord = (tile + clamp(UV, pad, 1.0-pad)) * .5;
    vec3 pigment = textureGrad(artwork, coord, dFdx(UV)*.5, dFdy(UV)*.5).rgb;
    vec2 cell = mm / vec2(1.35, 1.17);
    cell.x += 0.5 * mod(floor(cell.y), 2.0);
    vec2 p = fract(cell) - vec2(0.5);
    float valve = step(2.5, k)*(1.0-smoothstep(3.2,4.1,length(mm-vec2(25.,75.))));
    float pores = (1.0 - smoothstep(0.05, 0.45, length(p)))
        * (1.0 - smoothstep(0.14, 0.89, pixel)) * (1.0-valve);
    pigment *= 1.0 - pores*0.10 + trim*0.067;
    pigment = mix(pigment, vec3(0.025, 0.027, 0.045), 0.72 * groove);
    ALBEDO = pigment;
    EMISSION = pigment * 0.115;
    ROUGHNESS = 0.48 + 0.22 * pores + 0.26 * groove + 0.29 * valve;
    SPECULAR = 0.36;
    NORMAL_MAP = vec3(0.5 + 0.44 * p * pores, 1.0);
}
"""


func _ready() -> void:
	if _leather == null:
		_leather = ShaderMaterial.new()
		_leather.shader = Shader.new()
		_leather.shader.code = LEATHER
		_leather.set_shader_parameter("artwork", ATLAS)
	var shell := MeshInstance3D.new()
	shell.name = "MatchBall"
	shell.mesh = PANELS
	shell.material_override = _leather
	add_child(shell)
	# Backing sits below the recessed joints. At the T junctions the short
	# and long edges have different tessellation, so their chord samples
	# need an opaque backing when the ball passes close to the camera.
	var bladder := SphereMesh.new()
	bladder.radius = RADIUS - 0.0012
	bladder.height = bladder.radius * 2.0
	bladder.radial_segments = 64
	bladder.rings = 32
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("1b243b")
	rubber.roughness = 0.97
	bladder.material = rubber
	var lining := MeshInstance3D.new()
	lining.name = "Backing"
	lining.mesh = bladder
	lining.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lining)
