shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform float wipe = 0.;
uniform float width = 1.;
uniform float hold = 0.;
float band(float r, float d, float e) {
    return 1.-smoothstep(d-e,d+e,abs(r));
}
void fragment() {
    vec2 p = (UV-.5)*vec2(2.35,1.0);
    p.y = -p.y;
    vec4 fibres0 = texture(fibres,UV * vec2(.63,.39));
    vec4 wash = texture(fibres,UV * vec2(.29,.14)+.51)-.5;
    float grit = .021*(fibres0.g-.5)+.011*wash.b;
    vec2 q = p+vec2(.02,-.058)+grit*.45;
    float r = length(q);
    float ang = atan(q.y,q.x);
    float aa = clamp(fwidth(r)*.65,.002,.023);
    float ring = band(r-.286,.022,aa)+band(r-.217,.009,aa);
    float spoke = band(sin(ang*4.)*r,.049,aa*3.)*step(r,.278);
    float stud = 1.-smoothstep(.087,.087+aa,r);
    float core = 1.-smoothstep(.045,.045+aa,r);
    float bucket = band(r-.354,.052,aa)*band(sin(ang*4.+.39),.37,aa*6.);
    float line = q.y+.16-.029*sin(12.*q.x);
    float river = (band(line,.012,aa)+band(line+.078,.018,aa))*(1.-smoothstep(.44,.76,abs(q.x)));
    float low = smoothstep(-.215,-.04,q.y);
    float cutout = max(max(max(ring,spoke),bucket)*low,river);
    float lit = max(stud-core,.9*bucket);
    float u = (p.x*.349+.482)/.956;
    float y = .843+.149*u+.083*4.*u*(1.-u);
    float d = (.967+p.y*.349)-y;
    float haze = wash.b*.17+(fibres0.g-.5)*.045;
    float edge = smoothstep(-.12,.01,wipe-u+.056*wash.r+.04*wash.b+.015*fibres0.r);
    float scoured = 1.-smoothstep(.071*width,.126*width,abs(d)+haze*.18);
    float clean = mix(scoured,1.,hold);
    float reveal = edge*clean;
    float wear = clamp(.92+wash.b*.41+.43*(fibres0.g-.5),0.,1.);
    float top = smoothstep(.0,.13,wipe);
    float residue = .25*(1.-reveal)*(1.-smoothstep(.24,.75,length(p*vec2(.94,1.34))+.42*wash.b));
    float shape = min(1.,cutout)*wear*max(.044,reveal*top);
    vec3 col = mix(vec3(.131,.283,.275),vec3(.69,.225,.083),lit);
    col = mix(vec3(.62,.44,.28),col,shape/(max(.001,residue+shape)));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
    col = mix(col / 12.92, pow((col + .055) / 1.055,vec3(2.4)), step(vec3(.04045),col));
#endif
    ALBEDO = col;
    ALPHA = clamp(shape+residue,0.,1.);
}
