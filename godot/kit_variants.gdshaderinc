// Surface dyes change only the team's printed shirt, sleeves and collar.
// The existing kit map supplies the exact badge, numeral and lettering.
uniform int kit_style = 0;
uniform bool libero_kit = false;

vec3 uniform_base(int tier, bool keeper) {
    if (keeper) {
        if (tier == 3) return vec3(.49,.89,.98);
        if (tier == 4) return vec3(.84,.78,1.);
        return vec3(1.,.55,.133);
    }
    if (tier == 3) return vec3(.02,.435,.661);
    if (tier == 4) return vec3(.268,.168,.633);
    return vec3(.059,.117,.274);
}

vec3 thread_color(int tier) {
    if (tier == 3) return vec3(.57,.978,1.);
    if (tier == 4) return vec3(.887,.749,1.);
    return vec3(1.,.789,.353);
}

// Contrasting tape for the light libero variant leaves the number legible.
vec3 binding_color(int tier, bool keeper) {
    if (!keeper) return thread_color(tier);
    if (tier == 3) return vec3(.023,.32,.51);
    if (tier == 4) return vec3(.314,.163,.487);
    return vec3(.108,.159,.303);
}

// The ribbed V, piping and cuffs are separate geometry in the Blender rig.
// Their white yarn can be re-dyed without tinting a player's skin or gloves.
vec3 binding_dye(vec3 src, bool collar, bool piping, float sky, float edge) {
    if (kit_style==0) return src;
    float yarn=smoothstep(.49,.811,src.g);
    vec3 trim=binding_color(kit_style,libero_kit);
    vec3 tape=uniform_base(kit_style,false)*(.48+.79*src.b);
    if (collar) {
        tape=mix(tape,libero_kit ? trim : vec3(.021,.05,.144),.33);
    } else if (piping) {
        tape*=.56;
        yarn=smoothstep(.21,.69,src.g);
    } else {
        // Preserve dark compression sleeves and the inside of the cuff.
        tape=mix(src,tape*.92,smoothstep(.226,.334,src.b));
    }
    return mix(tape,trim*(.83+.17*sky+.14*edge),yarn);
}

float chevron(float distance_to_seam, float halfwidth, float blur) {
    return 1. - smoothstep(halfwidth-blur, halfwidth+blur, abs(distance_to_seam));
}

vec3 jersey_dye(vec3 src, vec2 uv, float sky, float edge) {
    if (kit_style == 0) return src;
    // Compute a colour mask in display space so it is identical in both
    // Compatibility and Forward+. Never dye the coloured team badge.
    vec3 rgb = OUTPUT_IS_SRGB ? src : pow(src, vec3(.45454545));
    float panel = abs(fract(2.*uv.x)-.5);
    float luminance = dot(rgb, vec3(.22,.66,.12));
    float blue = smoothstep(.081,.21,rgb.b-rgb.r);
    float shirt = libero_kit ? smoothstep(.43,.68,luminance) : blue;
    float accent = libero_kit ? (1.-shirt)*smoothstep(.38,.54,rgb.b) : smoothstep(.579,.76,rgb.g)*blue;
    vec2 seal = (uv-vec2(.8195,.28))*vec2(2.,1.);
    float badge = 1.-smoothstep(.076,.086,length(seal));
    float width = max(.0016,fwidth(uv.y)+fwidth(panel)*.62);
    float seam = uv.y+.478*panel;
    float bias = uv.y-.686*panel;
    float rib = 0.;
    float fleck = 0.;
    vec3 base = uniform_base(kit_style,libero_kit);
    vec3 trim = binding_color(kit_style,libero_kit);
    float pt = clamp(1.-uv.y,.0,1.);
    vec3 body = base*(.81+.22*pt+.158*luminance);
    if (kit_style == 3) {
        // Fine parallel waves on the shoulder panels, larger at the waist.
        float crest = uv.y+.073*cos(panel*17.6-uv.y*3.1)+panel*.24;
        float swirl = .5+.5*cos(72.*crest);
        rib = pow(swirl,3.)*(1.-smoothstep(.013,.057,width))*(.35+.65*smoothstep(.32,.75,uv.y));
        fleck = chevron(seam-.88,.006,width)+chevron(seam-.905,.003,width);
        body += vec3(.02,.093,.128)*rib;
        body = mix(body, vec3(.043,.232,.541),.51*smoothstep(.60,.96,uv.y));
    } else if (kit_style == 4) {
        // Alternate plum and ultraviolet facets with a silver selvedge.
        float slash = bias+.14*sin(9.*seam);
        float broad = smoothstep(.37,.39,fract(6.*slash));
        float cross = smoothstep(.63,.67,fract(5.*seam));
        body += vec3(.134,.035,.11)*broad*(.8-.63*cross);
        body += vec3(.095,.036,.107)*(1.-smoothstep(.3,.5,uv.y));
        fleck = chevron(bias-.040,.008,width)+chevron(bias-.071,.003,width);
        fleck += chevron(seam-.925,.007,width);
    } else {
        // Navy championship kit. Double V, metallic side braid and tonal diamonds.
        float argyle = cos(87.*bias)*cos(83.*seam);
        body *= 1.+(.13*argyle+.085)*(1.-smoothstep(.012,.035,width));
        body += vec3(.016,.042,.117)*smoothstep(.18,.51,panel);
        // End the yoke before the crest and leave the back lettering clear.
        float yoke = (1.-smoothstep(.103,.193,panel))*step(.5,uv.x);
        fleck = yoke*(chevron(seam-.214,.008,width)+chevron(seam-.238,.003,width));
        float wings=1.-smoothstep(.251,.297,panel);
        fleck += wings*(chevron(seam-.82,.008,width)+chevron(seam-.846,.003,width));
        fleck += chevron(panel-.296,.006,width)*smoothstep(.395,.519,uv.y);
        trim *= .81+.22*sky+.39*edge;
    }
    body = mix(body,trim,clamp(fleck,0.,1.)*.90);
    vec3 finished = mix(rgb,body,shirt);
    finished = mix(finished,trim,accent*.95);
    finished = mix(finished,rgb,badge);
    return OUTPUT_IS_SRGB ? finished : pow(max(vec3(0.),finished),vec3(2.2));
}

vec3 sleeve_dye(vec3 pigment) {
    if (kit_style==0) return pigment;
    float blue = smoothstep(.116,.25,pigment.b-pigment.r);
    float fabric = libero_kit ? smoothstep(.55,.81,pigment.r) : blue*smoothstep(.30,.51,pigment.b);
    float band = smoothstep(.61,.86,pigment.g)*blue;
    vec3 solid = uniform_base(kit_style,libero_kit)*(.42+.71*pigment.b);
    return mix(mix(pigment,solid,fabric),thread_color(kit_style),band);
}
