shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Evening sky behind the upper glass. World direction keeps the distant
// buildings fixed at the horizon when moving along the service line.
uniform bool hills = false;
uniform vec3 horizon = vec3(.36,.64,.86);
varying vec3 at;
void vertex() {
    at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float random_cell(vec2 p) {
    vec3 q = fract(p.xyx*vec3(.1031,.103,.0973));
    q += dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
void fragment() {
    vec3 ray = normalize(at - CAMERA_POSITION_WORLD);
    float az = atan(ray.x,ray.z);
    float y = 1.-UV.y;
    float sun = pow(max(0.,dot(normalize(ray.xz),vec2(-.675,-.738))),6.);
    vec3 sky = mix(horizon,horizon*.25,smoothstep(.0,1.18,y));
    sky += sun*vec3(.73,.26,.106)*pow(1.-y,1.65);
    float haze = .5+.5*cos(az*9.+y*1.16);
    sky += vec3(.13,.075,.047)*haze*(1.-smoothstep(.39,.77,y));
    for (int i = 0; i < 2; i++) {
        float fi = float(i);
        float u = (az+3.141593)*(i==0 ? 24.5 : 18.0);
        float h = (.08+.36*random_cell(vec2(floor(u),fi)))*(1.-.47*fi);
        if (hills) {
            h = .45-.20*fi + .12*sin(az*11.+fi) + .068*sin(az*23.+fi*5.)
                + .03*cos(az*41.-fi) + .03*random_cell(vec2(floor(az*450.),fi));
        }
        float mask = 1.-smoothstep(h-.013,h+.013,y);
        vec3 block = mix(vec3(.153,.266,.45),vec3(.067,.126,.243),fi);
        vec2 cells = vec2(6.*u,y*19.);
        float lights = step(.76,random_cell(floor(cells))) * step(.41,fract(cells.x)) * step(.39,fract(cells.y));
        if (hills) { block = mix(vec3(.14,.36,.38), vec3(.035,.20,.22),fi); lights = 0.; }
        sky = mix(sky,block+.36*lights*vec3(.97,.74,.43),mask*.95);
    }
    // Interior banks reflected along the upper panes.
    float beam = 1.-smoothstep(.005,.056,abs(y-.835+.032*cos(az*13.)));
    sky += vec3(.15,.19,.23)*beam*smoothstep(.14,.83,cos(az*26.));
    sky += .075*vec3(.35,.58,.99)*smoothstep(.7,1.,y);
    ALBEDO = OUTPUT_IS_SRGB ? sky : pow(sky,vec3(2.2));
}

