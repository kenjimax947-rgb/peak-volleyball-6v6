shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Shared static box batch. Bake the large pools of light, shade under
// the balcony and indirect light from the clerestory into the vertices.
// This keeps the hall independent of the two lights used by the players.
varying vec3 local_position;
varying flat float is_tape;
varying flat float is_header;

void vertex() {
    vec3 center = MODEL_MATRIX[3].xyz;
    local_position = vec3(VERTEX.x*length(MODEL_MATRIX[0].xyz),VERTEX.yz);
    is_tape = float(abs(center.z)<.02 && abs(center.x)<4.9 && center.y<2.5 && center.y>1.4);
    is_header = float(center.y>2.35);
    vec3 at = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    vec2 depth = abs(at.xz) - vec2(13.4,16.8);
    float aisle = max(depth.x,depth.y);
    float lane = depth.x > depth.y ? at.z : at.x;
    float overhead = .5+.5*cos(lane*1.1968);
    float soffit = smoothstep(.0,4.5,aisle)*(1.-smoothstep(5.1,5.6,at.y));
    float bowl = smoothstep(-1.8,.35,aisle)*(1.-smoothstep(4.95,5.5,at.y));
    float timber = smoothstep(7.8,8.45,at.y)*(1.-smoothstep(9.45,9.8,at.y));
    float high = smoothstep(8.,11.9,at.y);
    float light = .84+.10*overhead-.19*bowl-.16*soffit-.15*high;
    light *= .68+.32*smoothstep(0.,.9,at.y);
    vec3 dye = COLOR.rgb*light;
    dye += vec3(.022,.038,.051)*bowl;
    dye += vec3(.118,.063,.029)*timber*(.34+.66*overhead);
    dye += vec3(.036,.066,.092)*high*overhead;
    COLOR.rgb = dye;
}

void fragment() {
    vec3 ink = COLOR.rgb;
    if (is_tape>.5) {
        // Vinyl binding, folded edges and twin rows of thread. Box-local
        // coordinates preserve the physical width on either side of the net.
        vec2 uv = local_position.xy;
        float x = uv.x;
        float pixel = max(.00001,fwidth(uv.y));
        float edge = abs(uv.y);
        float seam = 1.-smoothstep(.014,.024+pixel,abs(edge-.411));
        float hem = smoothstep(.422,.494+pixel,edge);
        float roll = .5+.5*sin(39.*x+.7*sin(68.*x)+3.*uv.y);
        float weave = (.5+.5*sin(1256.*x))*(1.-smoothstep(.001,.006,fwidth(x)));
        float value = .703+.041*is_header+.058*uv.y+.029*roll+.016*weave;
        value -= (.125+.052*weave)*seam/(1.+pixel*9.)+.071*hem;
        ink = vec3(.968,.993,1.)*value;
    }
    ALBEDO = OUTPUT_IS_SRGB ? ink : pow(ink,vec3(2.2));
}
