shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;

// The panel sits behind the athlete, leaving skin, fabric and the swing sharp.
uniform sampler2D arena : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float preview = 0.0;
uniform float center = 0.7;

void fragment(){
    vec2 uv = SCREEN_UV;
    vec2 pos = vec2((uv.x-center)*VIEWPORT_SIZE.x/VIEWPORT_SIZE.y, uv.y-0.435);
    vec3 court = textureLod(arena, uv, mix(4.35, 1.2, preview)).rgb;
    float halo = exp(-3.15 * dot(pos, pos));
    float stripe = pos.x + pos.y * 0.39;
    vec3 haze = mix(vec3(0.008,0.04,0.13),vec3(0.08,0.245,0.435),halo);
    haze += vec3(0.17,0.295,0.37)*exp(-8.5*dot(pos, pos));
    float beams = smoothstep(0.22,0.35, stripe)-smoothstep(0.35,0.352,stripe)
                + (smoothstep(-0.52,-0.37,stripe)-smoothstep(-0.37,-0.368,stripe))*0.72;
    float shear = fract(stripe*9.0 + sin(TIME*0.42)*0.045);
    haze += vec3(0.2,0.59,0.81)*(beams*0.09+pow(shear,32.0)*0.012);
    vec3 tint = mix(haze,court*vec3(0.67,0.86,1.0),0.13 - 0.08*halo);
    ALBEDO = mix(tint, court, preview*0.60);
    ALPHA = 1.0;
}
