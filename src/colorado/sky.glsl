float coCloudDensity(vec3 p, vec2 center,float t){
    vec2 v=p.xz-center;
    float lower=1.-length(vec3((v.x+.025)*2.08,(p.y-.473)*5.60,v.y*3.25));
    float tower=1.-length(vec3((v.x+.14)*.87,(p.y-.822)*2.85,(v.y-.28)*1.28));
    float cap=1.-length(vec3((v.x+.30)*.49,(p.y-1.032)*3.05,(v.y-.47)*.86));
    float flank=1.-length(vec3((v.x-1.02)*.72,(p.y-.677)*2.48,(v.y-1.12)*.94));
    float body=max(max(lower,tower),max(cap,flank));
    if (body < -.38) return -.2;
    float turn=.44*p.y-.51*length(v)+.055*sin(t*.031);
    float sn=sin(turn),cs=cos(turn);
    vec2 rot=mat2(cs,sn,-sn,cs)*v;
    vec3 q=vec3(rot*4.18,p.y*8.55)+vec3(.021*t,0.,-.015*t);
    float a=n3(q);
    float b=n3(q*2.08+vec3(1.59,-1.12,.9)*a);
    float d=.68*body+.53*(a-.52)+.31*(b-.49);
    if(d>-.16) d+=.17*(n3(q*4.38+1.97*b)-.50)+.078*(n3(q*10.02+b)-.52);
    return d;
}
vec3 coCloudVolume(vec3 bg,vec3 rd,vec2 center,float t,vec3 sun){
    if(rd.z<.04||rd.y<.056)return bg;
    float lo=max(.32,.223/max(.04,rd.y));
    float hi=min(3.87,1.57/max(.04,rd.y));
    float stride=(hi-lo)/39.;
    if(stride<=0.)return bg;
    vec4 fog=vec4(0.);
    for(int i=0;i<39;i++){
        vec3 p=rd*(lo+(float(i)+.37)*stride);
        float d=coCloudDensity(p,center,t);
        if(d>.0){
            float front=coCloudDensity(p+sun*.104,center,t);
            float back=coCloudDensity(p+sun*.337,center,t);
            float facing=clamp(.33+1.98*(d-front),.0,1.);
            float T=exp(-2.8*max(front,0.)-2.1*max(back,0.));
            float outer=exp(-2.45*d);
            float hot=smoothstep(-.62,1.07,-p.x+.12*p.z);
            vec3 shadow=mix(vec3(.178,.173,.247),vec3(.332,.250,.267),hot);
            vec3 silver=mix(vec3(.679,.581,.616),vec3(1.07,.697,.424),hot);
            vec3 cloud=mix(shadow,silver,facing*(.31+.69*T));
            cloud+=vec3(.134,.083,.043)*T*outer;
            float a=(1.-exp(-d*stride*17.))*(1.-fog.a);
            fog+=vec4(cloud,1.)*a;
            if(fog.a>.983)break;
        }
    }
    return fog.rgb+bg*(1.-fog.a);
}
vec3 sky(vec3 rd,float t){
    float h=max(rd.y,0.);
    vec3 sun=normalize(vec3(-.499,.083,.865));
    float light=max(dot(rd,sun),0.);
    float heat=pow(light,3.9);
    vec3 zenith=mix(vec3(.215,.245,.353),vec3(.482,.382,.450),heat);
    vec3 horizon=mix(vec3(.573,.508,.556),vec3(1.01,.681,.397),heat);
    vec3 col=mix(zenith,horizon,exp(-h*5.7));
    col+=vec3(.223,.181,.099)*pow(light,43.)+vec3(.250,.238,.149)*pow(light,820.);
    // Narrow high cirrus catch the late light above the rain-free western horizon.
    vec2 cloudUV=rd.xz/(h+.122);
    float wave=n3(vec3(cloudUV*.74+vec2(.001*t,0.),7.2));
    float silk=fb(vec3(cloudUV.x*1.28,cloudUV.y*5.6+wave*3.75,3.25+.0018*t));
    float plume=smoothstep(.37,.79,.62*silk+.38*wave);
    col=mix(col,mix(vec3(.322,.324,.426),vec3(.913,.658,.488),heat)+.15*(silk-.5),
            smoothstep(.046,.182,h)*plume*.76);
    float rayDist=length(rd-sun);
    col=mix(col,vec3(1.13,.993,.717),1.-smoothstep(.0094,.0119,rayDist));
    vec2 center=track(t)*.001;
    if (rd.z>.1){
        vec2 slope=rd.xy/rd.z;
        float slant=slope.x-.27*slope.y;
        float str=n3(vec3(slant*12.2,slope.y*1.55,1.7+.019*t));
        float hair=n3(vec3(slant*58.,slope.y*3.43,9.83+.026*t));
        float shaft=smoothstep(-.11,.47,slope.x+.14*str)*(1.-smoothstep(.03,.48,slope.y));
        float rain=clamp((.46+.45*str+.12*hair)*shaft*smoothstep(.1,.49,rd.z),0.,.86);
        col=mix(col,vec3(.353,.314,.382)+.13*(str-.48)+.055*(hair-.5),rain);
    }
    col=coCloudVolume(col,rd,center,t,sun);
    // Three distinct ranges. Red sedimentary ledges sit in front of the blue Front Range.
    if(rd.y<.195) {
        vec2 dir=normalize(rd.xz);
        float cliff=n3(vec3(dir*6.50,11.8));
        float ridge=fb(vec3(dir*13.4,4.2));
        float strata=n3(vec3(dir*52.,1.88));
        float west=.42+.58*smoothstep(-.25,.91,dir.y*.79-dir.x*.44);
        float farH=.009+west*(.013+.072*ridge+.041*cliff);
        float nearH=.005+west*(.009+.038*n3(vec3(dir*7.39,7.1))+.023*strata);
        float table=smoothstep(.43,.69,cliff);
        nearH+=.027*table*table*(.45+.55*ridge);
        nearH+=.004*(fb(vec3(dir*103.,17.23))-.5);
        farH+=.004*strata+.003*(n3(vec3(dir*114.7,9.38))-.5);
        float apron=.007+.015*n3(vec3(dir*9.1,13.18))+.005*strata;
        float px=max(fwidth(rd.y),.00019);
        float fade=clamp(rd.y/max(.001,nearH),0.,1.);
        vec2 eroded=dir*31.+vec2(rd.y*9.6,rd.y*3.4);
        float gulch=fb(vec3(eroded,3.76+2.35*strata));
        float g2=fb(vec3(dir*83.+vec2(rd.y*32.,rd.y*12.),6.64+2.74*gulch));
        float shaded=n3(vec3(dir*26.+vec2(.52,.20),8.9))-n3(vec3(dir*26.,8.9));
        shaded*=smoothstep(-.01,.065,rd.y)*.65;
        float lamina=n3(vec3(dir*52.,rd.y*183.+1.31*gulch));
        float strataEdge = smoothstep(.58,.82,lamina)*smoothstep(.23,.83,fade);
        float farDetail=fb(vec3(dir*32.+vec2(rd.y*11.,rd.y*4.),4.7));
        vec3 farRange=mix(vec3(.430,.400,.464),vec3(.691,.490,.412),heat);
        vec3 ledge=mix(vec3(.316,.266,.304),vec3(.515,.358,.292),heat);
        ledge+=vec3(.139,.102,.078)*(gulch-.45)+vec3(.118,.096,.079)*(g2-.5)+.107*shaded;
        ledge+=vec3(.043,.034,.027)*strataEdge*(.4+.6*heat);
        col=mix(col,farRange+.078*(ridge-.50)+.089*(farDetail-.5),1.-smoothstep(farH-px,farH+px,rd.y));
        col=mix(col,ledge,1.-smoothstep(nearH-px,nearH+px,rd.y));
        vec3 piedmont=mix(vec3(.337,.285,.293),vec3(.534,.378,.262),heat)+.070*(gulch-.48)+.063*(g2-.5);
        col=mix(col,piedmont,1.-smoothstep(apron-px,apron+px,rd.y));
    }
    float lum=dot(col,vec3(.27,.60,.13));
    return mix(vec3(lum),col,.87);
}
