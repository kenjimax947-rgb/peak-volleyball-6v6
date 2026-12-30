shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Metres in court coordinates. This is a single surface from end to end;
// the lines share the parquet's lighting and never flicker with the camera.
varying vec2 court;
uniform vec4 maple : source_color = vec4(0.754,0.551,0.341,1.);
uniform vec4 free_zone : source_color = vec4(0.048,0.413,0.484,1.);
uniform vec4 paint : source_color = vec4(0.987,0.983,0.947,1.);

void vertex() {
    court = VERTEX.xz;
}

float hash(vec2 cell) {
    vec3 a = fract(vec3(cell.xyx) * vec3(.1031,.1030,.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.x+a.y)*a.z);
}

float grain(vec2 p) {
    vec2 c = floor(p), k = fract(p);
    k = k*k*(3.-2.*k);
    return mix(mix(hash(c), hash(c+vec2(1,0)), k.x),
               mix(hash(c+vec2(0,1)), hash(c+vec2(1,1)), k.x), k.y);
}
float stripe(float x, float width, float aa) {
    return 1.-smoothstep(width-aa,width+aa,abs(x));
}
float standard_reflection(vec2 offset,vec3 ray) {
    float run = dot(ray.xz,offset);
    float height = max(0.,-run*ray.y)/max(.0001,dot(ray.xz,ray.xz));
    float across = abs(dot(vec2(ray.z,-ray.x),offset))/max(.001,length(ray.xz));
    float blur = 1.-smoothstep(.03,.28+.091*height,across);
    return blur*step(.0,run)*(1.-smoothstep(.0,2.55,height));
}
void fragment() {
    vec2 footprint = max(fwidth(court),vec2(.00001));
    vec2 aa = footprint*.58;
    vec2 p = abs(court);
    vec2 marks = p-vec2(4.5,9.0);
    float edge = max(marks.x,marks.y);
    float w = marks.x>marks.y ? aa.x : aa.y;
    float in_bounds = 1.-smoothstep(-w,w,edge);
    float perimeter = stripe(edge+.025,.025,w);
    float attack = stripe(p.y-2.975,.025,aa.y);
    float middle = stripe(p.y,.025,aa.y);
    float dash = stripe(fract((p.x-4.5)/.35)-.785,.214,min(.19,aa.x/.35));
    float extension = dash*step(p.x,6.25);
    float service = stripe(marks.x+.025,.025,aa.x)*stripe(marks.y-.275,.075,aa.y);
    float line = max(max(attack*max(extension,in_bounds),middle*in_bounds),max(perimeter,service));

    // Random-length staggered courses with grain running the length of the boards.
    vec2 q = court*vec2(7.1,.56);
    float row = floor(q.x);
    q.y += hash(vec2(row,7.))*17.;
    vec2 cell = floor(q);
    float tint = hash(cell);
    vec2 seams = .5-abs(fract(q)-.5);
    vec2 d = footprint*vec2(7.1,.56);
    float gap = max(stripe(seams.x,.01,d.x*.65)/(1.+11.*d.x),
                    stripe(seams.y,.0011,d.y*.65)/(1.+120.*d.y));
    float u = q.x*6.0+3.2*grain(vec2(q.x*.8,q.y*1.3));
    float figure = grain(vec2(u,q.y*2.2))-.5;
    float fibres = grain(vec2(u*5.,q.y*6.))-.5;
    // Satin-finished planks. Blend out the fine fibres at grazing angles
    // before the narrow grain aliases into visible marching lines.
    float texture_fade = 1.-smoothstep(.008,.15,d.x);
    float tone = 1.+(tint-.5)*.137+figure*.102+fibres*.057*texture_fade-.23*gap;
    tone = mix(tone,1.,smoothstep(.16,.88,d.x));
    vec3 boards = maple.rgb*tone*vec3(.762,.799,.888);
    boards *= vec3(1.,1.+.03*figure,1.+.045*figure);
    // The perimeter vinyl is screen printed. Keep the wave motifs low
    // contrast and clear of the actual line markings and service ticks.
    vec3 sea = (free_zone.rgb*.75+vec3(.027,.039,.045))*(1.+.024*figure);
    sea *= 1.-.42*smoothstep(.38,7.4,edge);
    vec2 apron = (p-vec2(4.5,9.0))/vec2(7.55,6.44);
    float radial = length(max(apron,vec2(0.)));
    float sweep = radial+.072*sin(.47*p.x+.59*p.y)+.034*sin(.95*p.x+.48*p.y);
    float motif = smoothstep(.35,.37,sweep)*(1.-smoothstep(1.,1.1,sweep));
    float curve = pow(.5+.5*cos(46.*sweep),7.);
    sea = mix(sea,sea*vec3(1.06,.90,1.08),motif);
    sea += vec3(.016,.043,.058)*motif*curve;
    // Soft occlusion at the boards, the equipment and the officials' desk.
    vec2 perimeter_gap = vec2(11.99,15.40)-p;
    float shade = .53*(1.-smoothstep(-.06,1.5,min(perimeter_gap.x,perimeter_gap.y)));
    float side_gap = abs(p.x-11.18);
    float bench = 1.-smoothstep(1.60,2.37,abs(p.y-6.68));
    float case_shadow = 1.-smoothstep(.28,.83,abs(p.y-4.0));
    shade += .43*(1.-smoothstep(.06,.67,side_gap))*max(bench,case_shadow);
    shade += .45*(1.-smoothstep(.35,1.13,side_gap))*(1.-smoothstep(1.68,2.68,p.y));
    shade += .55*(1.-smoothstep(.065,.41,length(p-vec2(5.,0.))));
    sea *= 1.-min(.79,shade);
    // Feathered banks of overhead light keep the playing surface legible,
    // with less spill on the service surrounds.
    float spill = 1.-.062*smoothstep(.1,1.24,length(p/vec2(4.5,9.)));
    ALBEDO = mix(mix(sea,boards*spill,in_bounds),paint.rgb*.912,line);
    ROUGHNESS = mix(.70,.41+.05*figure,in_bounds);
    SPECULAR = .12;
    // Soft reflected skylights on the sealed floor. No screen sampling or
    // second scene render, so first-person and high cameras see the same hall.
    vec3 view_ray = normalize(vec3(court.x,0.,court.y)-CAMERA_POSITION_WORLD);
    vec2 ceiling = abs(court + view_ray.xz*11.8/max(.04,-view_ray.y));
    vec2 glow = abs(fract(vec2((ceiling.x+.7)/5.6,ceiling.y/5.25)+.5)-.5);
    float lamps = (1.-smoothstep(.145,.42,glow.x))*(1.-smoothstep(.041,.28,glow.y));
    lamps += .61*(1.-smoothstep(.12,.29,glow.x))*(1.-smoothstep(.036,.125,glow.y));
    lamps *= (1.-smoothstep(18.,23.,ceiling.x))*(1.-smoothstep(21.,25.,ceiling.y))*smoothstep(1.,4.,ceiling.x);
    // Analytic reflection of the perimeter LEDs. Fade with grazing angle
    // and surface roughness instead of rendering a second camera.
    vec2 distances = (vec2(12.,15.4)-sign(view_ray.xz)*court)/max(abs(view_ray.xz),vec2(.0001));
    float t = min(distances.x,distances.y);
    float h = t*max(.0,-view_ray.y);
    vec2 wall = court + view_ray.xz*t;
    float u_wall = distances.x<distances.y ? wall.y : wall.x;
    float shimmer = .90+.14*figure+.15*sin(u_wall*1.20);
    float band = 1.-smoothstep(.06,1.18,abs(h-.57));
    float h_top = h+max(.0,-view_ray.y)*4.;
    float upper = 1.-smoothstep(.0,1.83,abs(h_top-5.6));
    float glass = (1.-smoothstep(.4,2.75,abs(h_top-10.8)));
    float fascia = (1.-smoothstep(.46,2.9,abs(h_top-8.1)));
    vec3 ribbon = mix(vec3(.20,.49,.91),free_zone.rgb,.62);
    vec3 led = ribbon*(.164*band+.135*upper)+vec3(.119,.083,.047)*fascia;
    led += vec3(.092,.124,.167)*glass;
    float fresnel = .048+.115*pow(1.-max(0.,-view_ray.y),3.);
    vec3 sky = vec3(.48,.64,.91)*fresnel;
    float lacquer = mix(.53,1.,in_bounds)*(1.-line*.74)*max(.0,1.-shade);
    // Ray/plane distance to the reflected net standards. A wide penumbra
    // prevents the mirrored shape being read as another painted boundary.
    float post = max(standard_reflection(vec2(5.,0.)-court,view_ray),
                     standard_reflection(vec2(-5.,0.)-court,view_ray));
    post *= smoothstep(.02,.13,length(view_ray.xz));
    ALBEDO *= 1.-.173*post*(1.-line);
    EMISSION = (vec3(.88,.96,1.)*.135*lamps*tone+led*shimmer+sky)*lacquer*(1.-.61*post);
}
