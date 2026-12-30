// UV follows the shirt pattern. Front and back centres are .75 and .25.
// Use the same filtering on both axes so the weave disappears in long shots.
vec3 match_fabric(vec3 pigment, vec2 uv, float sky, float side, float edge) {
    vec2 texel = vec2(312., 172.) * uv;
    float density = length(fwidth(texel));
    float near_weave = 1. - smoothstep(.21, .7, density);
    float near_mesh = 1. - smoothstep(.42, 1.55, density);
    vec2 course = texel * 6.2831853;
    float knit = cos(course.x + .95 * sin(course.y)) * cos(course.y);
    float wale = sin(course.x * .5 + .52 * sin(.5 * course.y));
    float rib = .051 * knit * near_weave + .027 * wale * near_mesh;

    // Fine self-shadow along the bias of the cut, stable in motion.
    float panel = abs(fract(uv.x * 2.) - .5);
    float underarm = smoothstep(.27, .49, panel);
    float seam = abs(panel - .358 + .032 * sin(uv.y * 6.9));
    float width = max(.0015, fwidth(panel));
    float piping = 1. - smoothstep(.001, .0025 + width, seam);
    float stitch = (.5 + .5 * cos(course.y * .54)) * near_mesh;
    float occlusion = 1. - .087 * underarm - piping * (.105 - .055 * stitch)
                          * (1. - smoothstep(.004, .019, width));
    float luma = dot(pigment, vec3(.24, .67, .09));
    // Matte polyester has a broad milky response at grazing angles.
    vec3 dye = mix(pigment, vec3(luma), .112);
    vec3 diffuse = dye * (.855 + .148 * sky + .048 * side) * (occlusion + rib);
    return diffuse + vec3(.038, .043, .05) * edge * (.24 + .76 * sky);
}

// Swept folds run from the sleeve to the side seam, with shorter compressed
// folds at the waistband. Heights are in metres on the shirt's rest surface.
float welt(float t) {
    float a=t*t;
    return 1./(1.+a*(2.+a));
}

float shirt_relief(vec3 bind_pos, vec3 pos, vec3 n, vec2 tension, out vec3 perturbed) {
    float x=bind_pos.x;
    float w=abs(x);
    float y=bind_pos.y-.872;
    float back=smoothstep(-.05,.04,bind_pos.z);
    float reach=mix(tension.x,tension.y,smoothstep(-.045,.045,x));
    float along=mix(tension.y,tension.x,smoothstep(-.045,.045,x));
    float side=smoothstep(.031,.167,w);
    float print_area=.27+.73*smoothstep(.021,.118,w);
    float hem=smoothstep(.001,.048,y)*(1.-smoothstep(.154,.308,y));
    float r=y-.018*sin(32.*x+back*2.)-.013*sin(16.*x+.8)-.022*reach;
    float slack=1.-.52*reach;
    float folds=(.82*welt((r-.054)*69.)-.68*welt((r-.076)*109.));
    folds+=(.67*welt((y-.105+.44*x-.17*w+.041*back)*55.)-.65*welt((y-.125+.44*x-.17*w+.041*back)*90.));
    folds*=hem*(.52+.48*side)*slack;
    float diagonal=y-.84*w-.11*x-.035*back+reach*(.047-.39*w);
    float bias=y-.49*w+.018*sin(22.*x+.6)+.035*reach;
    float under=welt((diagonal-.228)*42.)-.64*welt((diagonal-.256)*86.);
    under+=.62*welt((bias-.293)*57.)-.39*welt((bias-.318)*75.);
    under*=print_area*(1.-smoothstep(.411,.509,y))*(.49+.51*slack);
    float gather=folds+under*.83;
    float straight=x-.027*sin(12.*y+back*1.2)-.033*along+.026*reach;
    gather+=(.35*welt((straight+.123)*60.)-.31*welt((straight+.102)*70.))*welt((y-.214)*6.);
    gather-=.26*welt((straight-.109)*67.)*welt((y-.26)*6.6);
    float axilla=side*welt((y-.374)*11.);
    gather+=.39*cos(112.*y-31.*w+3.*back+2.9*reach)*axilla*slack;
    // Keep fine ridges from flickering at the far end of the court.
    vec3 du=dFdx(pos);
    vec3 dv=dFdy(pos);
    float fade=1.-smoothstep(.004,.023,max(length(du),length(dv)));
    float height=gather*.0041;
    vec3 u=cross(dv,n);
    vec3 v=cross(n,du);
    float det=dot(du,u);
    vec3 slope=(u*dFdx(height)+v*dFdy(height))*sign(det)/max(1.e-10,abs(det));
    slope*=min(1.,.42/max(.0001,length(slope)));
    perturbed=normalize(n-slope*fade);
    return fade*clamp(.116*gather+.217*dot(slope,vec3(.18,-.88,.0)),-.225,.155);
}
