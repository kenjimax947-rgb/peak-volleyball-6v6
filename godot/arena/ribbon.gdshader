shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// A continuous, metre-scaled LED strip. The centre of each bay stays
// dark for the lettering. One travelling highlight per match event.
uniform vec3 dye = vec3(.055,.32,.90);
uniform vec3 rim = vec3(.16,.88,.97);
uniform float bays = 5.0;
uniform float reaction_time = 10.0;
uniform float reaction_power = 0.0;
uniform float side = 0.0;
uniform bool upper_deck = false;

void fragment() {
    float x = UV.x*bays;
    float bay = floor(x);
    float y = UV.y;
    float local = fract(x);
    float hot = mod(bay,2.);
    float event = reaction_power * smoothstep(.025,.19,reaction_time)
        * (1.0-smoothstep(.48,1.0,reaction_time/mix(1.1,2.15,step(.7,reaction_power))));
    vec3 cyan = vec3(.16,.88,.97);
    vec3 blue = vec3(.055,.32,.90);
    vec3 red = vec3(.96,.18,.22);
    vec3 tint = mix(dye,rim,hot*.28);
    if (upper_deck) {
        tint *= .79;
    }
    tint = mix(tint,mix(blue,red,side),event);
    vec3 accent = mix(rim,vec3(1.,.78,.42),hot*.27);
    accent = mix(accent,mix(cyan,vec3(1.,.7,.25),side),event);
    float tilt = local+.078*(y-.5);
    float fold = smoothstep(.57,1.1,local+.23*y);
    float fin = 1.0-smoothstep(.08,.38,tilt);
    vec3 led = vec3(.018,.054,.13)+tint*(.21+.32*fold+.19*fin+.18*event);
    led += tint*.18*step(.83,tilt);
    float tabs = fract(tilt*24.);
    float a = smoothstep(.04,.05,tilt)*(1.-smoothstep(.163,.172,tilt));
    led = mix(led,accent,a*(1.0-smoothstep(.43,.57,tabs))*(.62+.38*event));
    led = mix(led,accent,.41*step(.942,tilt)*(1.-step(.969,tilt)));
    float sweep = 1.-smoothstep(.015,.14,abs(UV.x+(.5-y)*.02-(reaction_time*.91-.18)));
    led += event*(.20*accent+.43*sweep);
    led += (.27+.4*event)*accent*step(.944,y);
    led *= .72+.28*smoothstep(0.,.20,y);
    float lattice = 1.-smoothstep(.3,1.,fwidth(y)*49.);
    led *= 1.-.13*lattice*(.5+.5*cos(307.876*y));
    ALBEDO = OUTPUT_IS_SRGB ? led : pow(led,vec3(2.2));
}

