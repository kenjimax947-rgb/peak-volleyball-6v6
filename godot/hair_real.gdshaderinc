// Fibre detail in each curved ribbon's local frame. Suppress unresolved
// frequencies independently so the hair stays stable in motion at court range.
vec3 groom_color(vec3 base,vec2 uv,float edge,float sky) {
    bool buzz=uv.x>1.5;
    if (buzz) uv.x-=2.;
    float t=uv.y;
    float u=uv.x+.013*sin(7.3*t+uv.x*4.)+.006*cos(11.1*t-uv.x*8.);
    float footprint=fwidth(u);
    float coarse=sin(37.7*u+1.8*t)*(1.-smoothstep(.035,.088,footprint));
    float mid=sin(82.1*u+.91*sin(36.3*u)+t)*(1.-smoothstep(.015,.042,footprint));
    float fine=cos(175.*u+.9*sin(76.*u)+.61*t)*(1.-smoothstep(.006,.019,footprint));
    float strand=.255*coarse+.247*mid+.206*fine;
    // Roll the broad ribbon's sides into its neighbours. On fine tufts
    // attenuate the contrast before it turns into sparkling outlines.
    float roll=1.-smoothstep(.1,.54,abs(uv.x-.5));
    float resolved=1.-smoothstep(.07,.34,footprint);
    float body=1.-.17*(1.-roll)*resolved;
    // Stagger the highlight across the ribbon so neighboring locks do
    // not read as a single polished cap.
    float lobe=max(0.,1.-abs(t-.49-.055*coarse-.074*sin(5.8*u))*4.1);
    float highlight=lobe*lobe*(.74+.37*roll);
    vec3 silk=vec3(.064,.071,.081)*(.25+.75*sky);
    if (buzz) return base*(1.05+strand*.78)+silk*(.18*highlight+.19*edge+.31*sky);
    return base*(.94+strand)*body+silk*(highlight+.55*edge+.22*sky);
}
