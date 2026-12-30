shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform highp sampler2D grip_keys : filter_nearest, repeat_disable;
uniform int grip_row = -1;
uniform sampler2D kit : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D complexion : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://cloth_real.gdshaderinc"
#include "res://kit_variants.gdshaderinc"
#include "res://hair_real.gdshaderinc"
uniform bool visor = false;
uniform float blink = 0.0;
uniform float breath = 0.0;
uniform float flex = 0.0;
uniform vec2 sleeve_load;
uniform float guide = 0.0;
uniform mat3 wrist_l;
uniform mat3 wrist_r;
uniform mat3 skull;
uniform vec3 pivot;
uniform vec2 look_mm;
// Smile, concentration and opening of the mandible.
uniform vec3 expression;
uniform float ruffle = 0.0;
varying float part;
varying float region;
varying vec3 sculpt;
varying vec3 face_map;

void vertex() {
    region = UV2.x;
    part = UV2.y;
    sculpt=vec3(0.);
    face_map=CUSTOM0.xyz;
    // Also track the collar in animated head space for soft jaw occlusion.
    if (abs(region-6.)<.1) sculpt=transpose(skull)*(VERTEX-pivot)*1000.;
    // CUSTOM0 retains the garment's rest position while NORMAL follows
    // the bent spine. Keep the collar and armhole stitching stationary.
    if (abs(region-1.)<.1) {
        float bib=smoothstep(1.05,1.26,face_map.y)*(1.-smoothstep(1.32,1.414,face_map.y));
        bib*=1.-smoothstep(.091,.157,abs(face_map.x));
        bib*=1.-smoothstep(-.10,.012,face_map.z);
        VERTEX+=NORMAL*(.0062*breath*bib);
    }
    if (part > 1.5 && part < 2.5) {
        // The mesh is already skinned. Move lids and irises along the head's
        // axes, including in a dive or when the head is pitched back.
        sculpt=transpose(skull)*(VERTEX-pivot)*1000.;
        vec3 delta=vec3(0.);
        float ax=abs(sculpt.x);
        float effort=expression.y;
        if (abs(region+1.) < .1 || abs(region+5.) < .1) {
            float close_lid=mix(.096*effort,1.,blink);
            delta.yz+=UV.xy*close_lid;
            // Blink travel is signed. Follow the ball mostly with the
            // upper eyelid and leave the seam intact at full closure.
            float upper=smoothstep(.34,5.4,-UV.x);
            float lower=smoothstep(.42,2.95,UV.x);
            float follow=clamp(look_mm.y,-1.5,1.85)*(1.-blink);
            delta.y+=follow*(.52*upper+.10*lower);
            delta.z+=follow*.12*upper;
            float front=1.-smoothstep(-87.,-60.,sculpt.z);
            float inner=(1.-smoothstep(18.,51.,ax))*smoothstep(2.,12.,ax);
            float arch=smoothstep(34.,41.,sculpt.y)*(1.-smoothstep(47.,63.,sculpt.y));
            delta.y+=front*arch*((.82*expression.x-2.16*effort)*inner+.32*effort);
            float corner=front*(1.-smoothstep(4.,23.,abs(ax-22.)))*(1.-smoothstep(2.,24.,abs(sculpt.y+35.)));
            delta.xy+=vec2(sign(sculpt.x)*2.28,2.19+.35*sign(sculpt.x))*corner*expression.x;
            delta.y+=front*(1.-smoothstep(4.,26.,abs(ax-42.)))*(1.-smoothstep(5.,24.,abs(sculpt.y-5.)))*1.36*expression.x;
            delta.yz+=vec2(-5.14,1.07)*expression.z*(1.-COLOR.a);
        }
        if (abs(region+3.)<.1 || abs(region+7.)<.1) {
            // Travel along the corneal arc so the far iris edge cannot float.
            vec2 eye=vec2(sculpt.x-sign(sculpt.x)*32.3,sculpt.y-29.);
            vec2 shift=look_mm*(1.-blink);
            delta.xy=shift;
            delta.z=dot(vec2(.073,.117)*shift,2.*eye+shift*.82)*.61;
            delta.z+=shift.x*sign(sculpt.x)*.134;
        }
        if (abs(region+3.)<.1 || abs(region+7.)<.1 || abs(region+6.)<.1 || abs(region+10.)<.1) {
            delta.z+=4.3*smoothstep(.49,.94,blink);
        }
        if (abs(region+2.) < .1) {
            delta.xz+=vec2(1.62,.84)*ruffle*pow(max(0.,UV.y),3.);
        }
        VERTEX+=skull*delta*.001;
    }
    bool hand=(abs(part-5.)<.1 || abs(part-8.)<.1);
    if (hand && grip_row>=0 && CUSTOM0.w>.5) {
        // Blend adjacent Blender keys in wrist space. Position and normal
        // offsets travel with the same forearm as the point of contact.
        float pose=clamp(4.*(part<6. ? guide : flex),0.,6.);
        int lower=min(5,int(pose));
        float t=pose-float(lower);
        ivec2 uv=ivec2(int(CUSTOM0.w)-1,grip_row+2*lower);
        vec3 move=mix(texelFetch(grip_keys,uv,0).xyz,texelFetch(grip_keys,uv+ivec2(0,2),0).xyz,t);
        vec3 turn=mix(texelFetch(grip_keys,uv+ivec2(0,1),0).xyz,texelFetch(grip_keys,uv+ivec2(0,3),0).xyz,t);
        mat3 wrist=part<6. ? wrist_l : wrist_r;
        VERTEX+=wrist*move;
        NORMAL=normalize(NORMAL+wrist*turn);
    } else if (hand && UV.y<-.076) {
        vec2 local = UV + vec2(0.,.076);
        float curl = part<6. ? guide : flex;
        float bend = (part<6. ? 1. : -1.) * curl * (.37 + 1.096 * min(1.,-local.y/.077));
        vec2 curled = mat2(vec2(cos(bend), sin(bend)), vec2(-sin(bend), cos(bend))) * local;
        float close_fingers = .59 * curl * smoothstep(.076,.161,-UV.y);
        vec3 change = vec3(curled-local, -region * close_fingers);
        VERTEX += part<6. ? wrist_l * change : wrist_r * change;
    }
    if (visor && (part < 2.5 || part > 8.5)) {
        VERTEX = vec3(0.);
    }
}

// Scleral UVs are millimetres from the corneal apex. All features share
// a depth surface. Fade fine iris spokes before they alias at court range.
vec3 cornea(vec2 p,vec3 white,float footprint,out float reflection){
    float r=length(p);
    float aa=clamp(.48*footprint,.10,1.84);
    float theta=atan(p.y,p.x+.00001);
    float fiber=(.48*sin(theta*23.+r)+.35*cos(theta*38.-r*.4)+.17*sin(theta*65.))*(1.-smoothstep(.24,.94,footprint));
    vec3 iris=mix(vec3(.064,.048,.047),vec3(.311,.188,.113),clamp(.45-p.y*.098+.28*fiber,0.,1.));
    iris=mix(iris,vec3(.088,.062,.068),smoothstep(4.53,5.7,r));
    iris=mix(vec3(.048,.035,.049),iris,smoothstep(2.46-aa,2.82+aa,r));
    vec3 pigment=mix(iris,white,smoothstep(5.77-aa,6.13+aa,r));
    float key=length((p-vec2(1.91,.71))*vec2(.66,1.12));
    float fill=length(p-vec2(-2.66,-2.13));
    float gleam=1.03*(1.-smoothstep(.53-aa,.86+aa,key))+.53*(1.-smoothstep(.26-aa,.45+aa,fill));
    pigment+=vec3(.068,.081,.099)*smoothstep(.3,2.95,p.y)*(1.-smoothstep(3.,5.6,r));
    gleam*=1.-smoothstep(1.35,3.75,footprint);
    reflection=gleam;
    return pigment;
}

float grain(vec2 p) {
    vec3 p3=fract(p.xyx*vec3(.1031,.1030,.0973));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}

void fragment() {
    vec3 pigment = COLOR.rgb;
    float gloss = .154;
    float rough = .765;
    if (!FRONT_FACING) NORMAL=-NORMAL;
    bool face = abs(region+1.)<.1;
    vec3 normal_world=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
    float sky = clamp(.5+.5*normal_world.y,0.,1.);
    float side = dot(normal_world, normalize(vec3(.72,.48,-.54)));
    float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.2);
    bool neck = abs(region-6.)<.1;
    bool skin = face || neck || (abs(region)<.1 && pigment.r>pigment.b*1.27 && pigment.r>.4);
    if (region > .5 && region < 1.5 && abs(part-1.)<.1) {
        pigment = jersey_dye(texture(kit, UV).rgb,UV,sky,edge) * mix(vec3(1.),clamp(COLOR.rgb,.58,1.03),.86);
        pigment=match_fabric(pigment,UV,sky,side,edge);
        vec3 seam_normal;
        float gather=shirt_relief(face_map,VERTEX,NORMAL,sleeve_load,seam_normal);
        NORMAL=seam_normal;
        pigment*=1.+gather;
        gloss=.112;
        rough=.844;
    } else {
        bool upper_arm=abs(part-3.)<.1 || abs(part-6.)<.1;
        bool collar=abs(part-1.)<.1 && abs(region)<.1;
        if (upper_arm && region>1.51 && region<2.5) {
            pigment = sleeve_dye(pigment);
        } else if (collar || (upper_arm && !skin)) {
            pigment = binding_dye(pigment,collar,region>2.5,sky,edge);
        }
        if (skin) {
            gloss=.173;
            rough=.625;
            // Soft wrap from the clerestory, darker under the jaw and arms.
            float diffuse=.887+.198*sky+.06*side;
            pigment*=diffuse*vec3(1.01,1.,.997);
            if (!face) {
                vec2 rest=(face_map.xy+face_map.z*vec2(.92,.49))*1000.;
                if (neck) {
                    // Arc length around the bind-space neck. Moving the seam to
                    // the nape also avoids stretched pores near the jaw angles.
                    vec2 radial=face_map.xz-vec2(.002,-.052);
                    rest=vec2(56.*atan(radial.x,-radial.y),1000.*face_map.y);
                }
                float density=length(fwidth(rest));
                float fleck=grain(floor(rest*1.49))-.5;
                float freckle=grain(floor(rest*.59))-.5;
                float fine=1.-smoothstep(.5,2.06,density);
                float strength=neck ? .72 : 1.;
                pigment*=vec3(.944,.919,.914)*(1.+strength*fine*(fleck*.098+freckle*.081));
                if (neck) {
                    float rise=1.-UV.y;
                    float axis=abs(rest.x);
                    float side_neck=smoothstep(24.,98.,axis);
                    float tendon=axis-mix(7.,80.,smoothstep(.05,.78,rise));
                    float cord=(1.-smoothstep(1.,19.,abs(tendon)))*(1.-smoothstep(.51,.89,rise));
                    float fold=(1.-smoothstep(1.,18.,abs(tendon+17.)))*(1.-smoothstep(.47,.81,rise));
                    float jaw_height=-87.+.011*sculpt.x*sculpt.x+.22*(sculpt.z+62.);
                    float cast=smoothstep(jaw_height-42.,jaw_height+8.,sculpt.y)*(1.-smoothstep(-37.,26.,sculpt.z));
                    float collar=1.-smoothstep(.03,.26,rise);
                    // Occlusion follows the angle below the ear. Keep
                    // the lateral jaw and the neck in the same penumbra.
                    float hinge=smoothstep(22.,57.,abs(sculpt.x))*(1.-smoothstep(4.,51.,sculpt.z));
                    pigment*=1.-.039*hinge*smoothstep(-91.,-40.,sculpt.y);
                    pigment*=vec3(.985,.998,1.013)*(.971+.032*sky+.059*cord-.066*fold);
                    pigment*=1.-.234*cast-.051*side_neck-.113*collar;
                }
                rough=.594+strength*fine*fleck*.105;
                gloss=neck ? .143 : .195;
            }
            if (face) {
                vec3 albedo=texture(complexion,face_map.xy).rgb;
                float cover=clamp(face_map.z,0.,1.);
                vec3 ratio=clamp(COLOR.rgb/vec3(.812,.588,.47),vec3(.52),vec3(1.14));
                vec3 shade=pow(ratio,vec3(.57,.57,.53));
                // Blend the orbital rim into the mobile lids. No iris or
                // sclera from the reference appears on the moving surface.
                float socket=length((vec2(abs(sculpt.x),sculpt.y)-vec2(31.2,25.6))/vec2(15.2,5.2));
                cover*=mix(.12,1.,smoothstep(.75,1.16,socket));
                float lips=1.-smoothstep(.75,1.18,length(vec2(sculpt.x/27.,(sculpt.y+35.)/10.)));
                vec3 target=albedo*shade*(.983+.045*sky);
                target=mix(target,vec3(dot(target,vec3(.28,.6,.12))),.32*lips);
                float brow=1.-smoothstep(.56,1.12,length((vec2(abs(sculpt.x),sculpt.y)-vec2(32.,42.))/vec2(29.,8.9)));
                target=mix(target,target*.91+vec3(.042,.032,.019),brow);
                pigment=mix(pigment,target,cover*.95);
                float orbit=1.-smoothstep(1.03,2.6,socket);
                pigment*=1.-.132*orbit*(1.-.5*blink);
                float root=1.-smoothstep(45.,73.,abs(sculpt.x));
                pigment*=1.-.087*root*smoothstep(47.,74.,sculpt.y);
                pigment*=vec3(1.027,1.017,1.012);
                pigment+=vec3(.029,.022,.016)*max(0.,side)*sky;
                pigment=mix(pigment,pigment*vec3(1.018,.974,.96),1.-sky);
                // Diffuse falloff below the chin and the hairline. A faint
                // warm flush follows effort instead of tinting the eyeballs.
                float front=1.-smoothstep(-80.,-29.,sculpt.z);
                float jaw=(1.-smoothstep(-79.,-41.,sculpt.y))*(.4+.6*smoothstep(-99.,-63.,sculpt.z));
                float temple=smoothstep(51.,85.,abs(sculpt.x))*(1.-smoothstep(0.,39.,sculpt.z));
                // Approach the mastoid with the same warm penumbra as the
                // neck. The weight dies out before the chin and outer ear.
                float angle=smoothstep(33.,55.,abs(sculpt.x))*(1.-smoothstep(-42.,-2.,sculpt.y));
                angle*=smoothstep(-76.,-22.,sculpt.z)*(1.-smoothstep(3.,45.,sculpt.z));
                pigment*=1.-.112*temple-.109*smoothstep(44.,76.,sculpt.y)*front-.138*jaw-.235*angle;
                float cheek=front*(1.-smoothstep(8.,30.,length(vec2(abs(sculpt.x)-44.,sculpt.y-4.))));
                pigment*=mix(vec3(1.),vec3(1.038,.948,.944),cheek*(.36+.64*expression.y));
                // The commissures sink slightly into the cheek on a smile.
                float pit=length((vec2(abs(sculpt.x),sculpt.y)-vec2(23.,-37.))*vec2(.87,1.14));
                pigment*=1.-(.038+.083*expression.x)*front*(1.-smoothstep(.95,5.66,pit));
                float nose=front*(1.-smoothstep(4.,16.,abs(sculpt.x)))*smoothstep(-22.,8.,sculpt.y);
                // Form-stable grain, visible only in the closest portraits.
                vec2 film=sculpt.xy+sculpt.z*vec2(.88,.24);
                float detail=1.-smoothstep(.56,2.1,length(fwidth(film)));
                float grain_a=grain(floor(film*1.67));
                float grain_b=grain(floor(film*.53));
                pigment*=1.+(.069*(grain_a-.5)+.046*(grain_b-.5))*detail;
                float warmth=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
                pigment+=vec3(.031,.013,.007)*warmth*sky;
                float ear=smoothstep(67.,81.,abs(sculpt.x))*smoothstep(-55.,-16.,sculpt.z);
                pigment*=mix(vec3(1.),vec3(.97,.977,.972),ear);
                float film_light=dot(albedo,vec3(.28,.62,.10));
                float sweat=smoothstep(.56,.84,film_light)*cover;
                float lip_sheen=front*(1.-smoothstep(.24,1.,length(vec2(sculpt.x/18.,(sculpt.y+43.5)/4.43))));
                pigment+=vec3(.023,.017,.014)*lip_sheen;
                rough=.59-.092*lip_sheen-.075*nose-.04*cheek-.061*expression.y-.081*sweat+.086*(grain_a-.5)*detail;
                gloss=.19+.052*nose+.042*expression.y+.057*sweat;
            }
            pigment+=edge*sky*vec3(.042,.039,.036);
        }
        if (abs(region+2.)<.1) {
            pigment=groom_color(pigment,UV,edge,sky);
            // Use root-to-tip stroke coordinates to separate front locks
            // into smaller wisps. Fade only the projected fringe over skin.
            float bangs=(1.-smoothstep(-75.,-42.,sculpt.z))*(1.-smoothstep(62.,76.,abs(sculpt.x)));
            float stroke=sin(UV.x*39.+UV.y*1.23)+.65*cos(UV.x*27.+UV.y*6.3);
            float feather=smoothstep(.661,.998,UV.y+stroke*.067);
            float scale=1.-smoothstep(.95,2.4,length(fwidth(sculpt.xy)));
            pigment=mix(pigment,vec3(.47,.315,.232),feather*bangs*.28*scale);
            gloss=.112;
            rough=.595;
        }
        if (abs(region+9.)<.1) {
            float shave=grain(floor(sculpt.xy*2.3+sculpt.z*.73))-.5;
            pigment*=.93+.24*shave*(1.-smoothstep(.35,1.15,length(fwidth(sculpt.xy))));
            float roots=1.-smoothstep(.015,.153,UV.y+.041*shave);
            float temple=smoothstep(51.,70.,abs(sculpt.x));
            pigment=mix(pigment,vec3(.59,.403,.316),roots*(.91+.32*shave)*(1.-.13*temple));
            rough=.72;
            gloss=.082;
        }
        if (part<1.5 || part>2.5) {
            if (!skin) {
                float textile=.869+.151*sky+.047*side;
                pigment *= textile;
                pigment = mix(pigment,vec3(dot(pigment,vec3(.24,.67,.09))),.087);
                gloss=.105;
                rough=.81;
            }
        }
        if (region>2.5 && part>8.5) {
            if (region<3.5) {
                rough=.46;
                gloss=.285;
                pigment+=vec3(.047,.062,.079)*edge*sky;
            } else {
                vec2 stitch=UV*(region<4.5 ? vec2(65.,92.) : vec2(39.,52.));
                float fade=1.-smoothstep(.22,.72,length(fwidth(stitch)));
                float knit=cos(6.283*stitch.x+sin(6.283*stitch.y))*cos(6.283*stitch.y);
                pigment*=1.+.105*fade*knit;
                rough=.76;
                gloss=.154;
            }
        }
        if (abs(region+4.)<.1) {rough=.245;gloss=.36; pigment+=vec3(.062,.073,.091)*sky*sky;}
        if (abs(region+10.)<.1) {
            // Corneal U increases to the player's left. Mirror only X for
            // actual gaze, preserving elevation in the head's own frame.
            vec2 gaze=UV-vec2(-look_mm.x,look_mm.y)*(1.-blink);
            float reflection;
            pigment=cornea(gaze,pigment,length(fwidth(UV)),reflection);
            // Upper-lid occlusion and a thin reflection from the tear film.
            float crease=UV.y+.012*UV.x*UV.x-.45*look_mm.y*(1.-blink);
            pigment*=mix(.52,.934,1.-smoothstep(-2.1,3.45,crease));
            float wet=1.-smoothstep(.11,.77,abs(crease+4.25));
            pigment+=vec3(.104,.088,.087)*wet*(1.-smoothstep(.5,1.23,length(fwidth(UV))));
            pigment=mix(pigment,vec3(.88,.9,.96),.75*reflection);
            EMISSION=vec3(.347,.366,.398)*reflection*(1.-blink);
            // Broad cool bounce from the roof moves across the cornea.
            float window=1.-smoothstep(.1,1.81,abs(crease-1.16));
            pigment+=vec3(.045,.052,.064)*window*(1.-smoothstep(3.,6.2,length(gaze)));
            rough=.32;
            gloss=.146;
        }
        if (abs(region+8.)<.1) {
            rough=.86;
            gloss=.04;
            // The upper lip casts a soft shadow across the enamel. Opening
            // the jaw reveals the edge first, then the rest of the crown.
            if (UV.y>.5) {
                float opening=smoothstep(.06,.57,expression.z);
                float shade=.82+.12*opening-.16*(UV.y-1.);
                pigment=mix(vec3(.177,.084,.094),pigment*shade,opening);
                rough=.65;
            }
        }
        if (abs(region+3.)<.1) {rough=.32;gloss=.27;}
        if (abs(region+5.)<.1) {rough=.82;gloss=.13;}
        if (abs(region+6.)<.1) {rough=.40;gloss=.26;}
        if (abs(region+7.)<.1) EMISSION=vec3(.58,.57,.54);
        if (!OUTPUT_IS_SRGB) pigment = pow(pigment,vec3(2.2));
    }
    ALBEDO=clamp(pigment,vec3(.0),vec3(.998));
    ROUGHNESS=rough;
    SPECULAR=gloss;
}
