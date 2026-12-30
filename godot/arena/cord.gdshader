shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

// A ten-centimetre grid, integrated over each pixel to prevent moire at range.
void fragment() {
    vec2 p = UV*vec2(96.,10.);
    vec2 fw = max(fwidth(p),vec2(.0001));
    vec2 dist = abs(fract(p+.5)-.5);
    vec2 half_width = max(vec2(.0125),.286*fw);
    vec2 opacity = (1.-smoothstep(half_width-.42*fw,half_width+.42*fw,dist))
                    *min(vec2(.93),vec2(.074)/fw);
    ALBEDO = vec3(.047,.065,.079);
    ALPHA = clamp(1.-(1.-opacity.x)*(1.-opacity.y),.0,.94);
}
