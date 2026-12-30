shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

// Soft falloff for the light banks in the compatibility renderer.
void fragment() {
    vec2 d = abs(UV-.5)*2.;
    float flare = max(0.,1.-length(d));
    vec2 core = max(vec2(0.),d-vec2(.38,.025));
    float beam = exp(-14.*length(core));
    ALBEDO = vec3(.57,.79,1.);
    ALPHA = .37*flare*flare+.59*beam;
}
