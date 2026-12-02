float flSquare(float value){return value*value;}
float flBearing(vec2 p) {
    // atan(y,x) is undefined for x=0 on some GLSL backends. Fold the
    // direction into the first octant; even the centerline has a finite angle.
    vec2 q=abs(p);
    float a=atan(min(q.x,q.y)/max(0.000001,max(q.x,q.y)));
    if(q.y>q.x) a=1.57079633-a;
    if(p.x<0.) a=3.14159265-a;
    return p.y<0.?-a:a;
}
float flWaterNoise(vec3 q,float footprint) {
    return mix(n3(q),.5,smoothstep(.22,1.24,footprint));
}
float flCycle(float t) {return mod(t,142.0);}
float flSpray(float t) {
    float life=flCycle(t);
    return (0.42+0.58*smoothstep(0.0,4.8,life))*(1.-0.58*smoothstep(119.,139.,life));
}
void flWave(inout vec3 wave,vec2 p,vec2 dir,float k,float amp,float phase,float footprint) {
    float f=dot(p,dir)*k+phase;
    float keep=1.-smoothstep(0.78,3.15,k*footprint);
    wave.x+=amp*sin(f)*keep;
    wave.yz+=dir*(amp*k*cos(f)*keep);
}
vec3 flSea(vec2 p,float t,float pixel) {
    // Local currents bend each wave train differently across the shallows.
    vec3 bend=vec3(p*.21+vec2(.031,-.019)*t,4.76);
    p+=1.16*(vec2(flWaterNoise(bend,pixel*.21),flWaterNoise(bend+vec3(2.4,7.1,3.7),pixel*.21))-.5);
    vec3 w=vec3(0.);
    flWave(w,p,vec2(0.67,0.741),0.82,0.048,-0.99*t+0.33*sin(p.y*0.14),pixel);
    flWave(w,p,vec2(-0.921,0.39),1.71,0.020,1.55*t+0.39*sin(p.x*0.19),pixel);
    flWave(w,p,vec2(0.93,0.367),3.41,0.011,-2.13*t+1.24*sin(p.y*0.33),pixel);
    flWave(w,p,vec2(0.48,0.877),6.93,0.0044,-3.50*t+1.62*sin(p.x*0.61+p.y*0.11),pixel);
    flWave(w,p,vec2(-0.71,0.704),12.59,0.0021,-4.65*t+2.55*sin(p.y*0.88),pixel);
    return w;
}
float flBankRadius(float theta) {
    float a=max(.008,theta-.26), b=max(.008,4.85-theta);
    return 10.8+3.*sin(theta*2.53)+2.9*cos(theta*4.14)+7.8/a+6.9/b;
}
vec3 flWash(vec3 water,vec2 dir,float distance,float t,float px) {
    float theta=flBearing(vec2(dir.y,-dir.x));
    if(theta<0.) theta+=6.2831853;
    if (theta<0.315 || theta>4.78 || distance>168.) return water;
    float a=theta-.26,b=4.85-theta;
    float bank=flBankRadius(theta);
    // Project horizontal distance onto the local shoreline normal. The arcs
    // keep the same physical width around the receding tips of the island.
    float slope=7.59*cos(theta*2.53)-12.01*sin(theta*4.14)-7.8/(a*a)+6.9/(b*b);
    float crossShore=(bank-distance)*inversesqrt(1.0+slope*slope/(bank*bank));
    if(crossShore < -1.8 || crossShore > 13.) return water;
    float along=4.52*(2.39*theta-.262*cos(theta*2.53)+.155*sin(theta*4.14)+1.73*log(a)-1.53*log(b));
    // Crests bend around roots. Backwash releases broken lace that spreads
    // outward, advects downshore, and loses its bubbles as it thins.
    float wood=n3(vec3(along*.64,3.57,7.3));
    // Broad canopy shadow crosses the bottom beneath the outer boughs, with
    // dappled openings. It fades before the clear offshore channel.
    float canopy=n3(vec3(along*.31,crossShore*.59,16.4));
    float dapple=n3(vec3(along*.91+t*.021,crossShore*1.34,7.2));
    float penumbra=1.-smoothstep(1.1+1.8*wood,5.4+5.6*wood,crossShore);
    float shade=penumbra*smoothstep(.22,.78,.71*canopy+.29*dapple);
    water*=1.-shade*vec3(.28,.24,.15);
    if(crossShore>6.4) return water;
    crossShore+=.26*sin(along*2.08)+.36*(wood-.5);
    float impact=clamp(.5+.5*cos(t*1.66+.69*sin(along*.57)-along*.43+crossShore*4.1),0.,1.);
    float lip=exp(-flSquare((crossShore-.13-.15*impact)/(.20+.048*px)))*pow(impact,2.7);
    float foam=lip*(.26+.60*smoothstep(.24,.68,wood));
    for(int i=0;i<2;i++) {
        float phase=t*.157-along*.023+float(i)*.5+.13*sin(along*.68);
        float age=fract(phase);
        float driftAge=smoothstep(.02,.89,age);
        float down=along-.82*age;
        float packet=n3(vec3(down*.42,floor(phase)+float(i)*9.,8.1));
        float eddy=n3(vec3(down*1.61,crossShore*2.3-age*2.8,5.4));
        float trail=.18+2.95*driftAge+.65*(packet-.5)+(.29+.75*age)*(eddy-.5);
        float width=.12+.36*age;
        float arc=exp(-flSquare((crossShore-trail)/width));
        float pores=n3(vec3(down*7.2,crossShore*8.4-driftAge*18.,11.));
        float holes=mix(smoothstep(.29,.69,.52*pores+.48*eddy),.52,smoothstep(.13,.63,px));
        float alive=smoothstep(.01,.16,age)*(1.-smoothstep(.42,.98,age));
        foam+=arc*alive*(.26+.89*holes)*smoothstep(.23,.64,packet);
    }
    float shelf=exp(-.58*abs(crossShore));
    water*=1.-shelf*(.034+.11*wood)*(1.-impact);
    return mix(water,vec3(.812,.904,.836),clamp(foam,0.,.86));
}
vec3 flFloatingLeaf(vec3 water,vec2 p,float t,float pixel) {
    // Fallen buttonwood leaves follow the channel current in small windrows.
    // Each one turns slowly and bobs with the same swell as the surrounding water.
    if(abs(p.x)>7.4 || p.y<6.4 || p.y>18.) return water;
    for(int i=0;i<2;i++) {
        float life=fract(t/75.+.23+float(i)*.58);
        float id=floor(t/75.+.23+float(i)*.58)+float(i)*8.;
        float seed=n3(vec3(id,19.,3.8));
        vec2 center=vec2(-8.1+16.8*life,7.5+3.9*seed+3.8*life);
        center+=vec2(.16*sin(t*.54+seed*7.),.18*sin(t*.37+seed*11.));
        vec2 delta=p-center;
        if(dot(delta,delta)>.054) continue;
        float angle=.82+seed*2.4+life*2.1+.17*sin(t*.8+seed*4.);
        vec2 q=mat2(cos(angle),sin(angle),-sin(angle),cos(angle))*delta;
        float u=q.x/.119;
        float camber=.008*(1.-u*u);
        float width=.044*max(0.,1.-pow(abs(u),1.55))*(.9+.2*clamp(u,-1.,1.));
        float edge=max(abs(q.x)-.119,abs(q.y-camber)-width);
        float aa=clamp(pixel*.33,.002,.018);
        float mask=1.-smoothstep(-aa,aa,edge);
        float vein=1.-smoothstep(.001,aa+.001,abs(q.y-camber));
        float side=smoothstep(-.008,.018,q.y-camber);
        vec3 leaf=mix(vec3(.331,.264,.131),vec3(.611,.506,.231),.25+.57*side+.14*seed);
        leaf+=vec3(.14,.14,.068)*vein;
        float shadow=exp(-dot(delta-vec2(.025,.018),delta-vec2(.025,.018))/.009);
        water=mix(water*(1.-.24*shadow),leaf,mask);
    }
    return water;
}
vec3 land(vec3 ro,vec3 rd,float t,vec3 skyColor) {
    float d=min(20000.,-ro.y/min(-0.00009,rd.y));
    vec2 p=ro.xz+rd.xz*d;
    // The plane footprint grows with distance twice: a pixel spans more
    // metres in angle and covers a longer strip at a grazing incidence.
    float pixelAngle=max(0.00002,lens*max(abs(dFdx(screen.x))*aspect,abs(dFdy(screen.y))));
    float px=clamp(d*pixelAngle/max(0.0001,-rd.y),0.001,4000.0);
    vec3 wave=flSea(p,t,px);
    // A second intersection pulls the fine wave faces into perspective close to shore.
    if(d<80.) {
        p+=rd.xz*wave.x/min(-0.005,rd.y);
        wave=flSea(p,t,px);
    }
    // Short wind ripples turn independently across each broader swell.
    vec2 drift=vec2(.31,-.19)*t;
    vec2 waterQ=p*vec2(2.8,3.7)+drift+vec2(wave.x*3.4,0.);
    float n=n3(vec3(waterQ,1.8+t*.074));
    vec2 chop=vec2(n3(vec3(waterQ+vec2(.24,0.),1.8+t*.074)),
                   n3(vec3(waterQ+vec2(0.,.26),1.8+t*.074)))-n;
    wave.yz+=chop*0.32*(1.-smoothstep(.19,1.52,px));
    vec2 longQ=p*vec2(.48,.32)-drift*.39;
    float longN=n3(vec3(longQ,9.73+t*.016));
    wave.yz+=0.115*(vec2(n3(vec3(longQ+vec2(.21,0.),9.73+t*.016)),
                        n3(vec3(longQ+vec2(0.,.21),9.73+t*.016)))-longN)*(1.-smoothstep(1.,6.,px));
    vec3 normal=normalize(vec3(-wave.y,1.,-wave.z));
    vec3 reflected=reflect(rd,normal);
    float face=clamp(dot(-rd,normal),0.,1.);
    float fresnel=0.040+0.67*pow(1.-face,4.1);
    float lightPatch=n3(vec3(p*.031,4.1))+0.41*n3(vec3(p*.095,2.1));
    float grass=smoothstep(0.64,1.045,lightPatch);
    float deep=smoothstep(6.,130.,d);
    vec3 sand=mix(vec3(0.325,0.721,0.660),vec3(0.075,0.426,0.415),grass*0.82);
    vec3 water=mix(sand,vec3(0.060,0.477,0.472),deep);
    if(d<42.) {
        // Refracted patches concentrate on sunlit sand between seagrass.
        // Turbulence breaks the focal lines before they close into lattice cells.
        vec2 sandPoint=mat2(.824,.567,-.567,.824)*p;
        vec2 drifted=sandPoint*vec2(1.03,.84)+2.7*wave.yz+1.56*chop+vec2(.054,-.030)*t;
        float warp=n3(vec3(drifted*.56,t*.035+21.2));
        vec3 q=vec3(drifted+vec2(1.33,-.91)*(warp-.5),8.94+.037*t);
        float focus=n3(q)+.24*n3(q*2.17+vec3(1.3,2.7,5.));
        float arc=exp(-flSquare((focus-.635)/.058));
        float sunPatch=smoothstep(.35,.70,lightPatch*.36+warp*.64);
        float spark=arc*sunPatch*(1.-smoothstep(.026,.30,px));
        float shellGrain=flWaterNoise(vec3(sandPoint*4.2,13.4),px*4.2)-.5;
        water+=(vec3(.031,.043,.024)*spark+vec3(.022,.016,.014)*shellGrain)
              *(1.-smoothstep(7.,42.,d))*(1.-.43*grass);
    }
    // A shallow facet samples a lobe of sky above the marine horizon.
    // Sampling below it would reflect the sky-cache clear color as a dark stripe.
    vec3 reflectedAxis=normalize(vec3(reflected.x,max(.027,reflected.y),reflected.z));
    float inFront=dot(reflectedAxis,cacheForward);
    vec2 reflUV=.5+cacheScale*vec2(dot(reflectedAxis,cacheRight),dot(reflectedAxis,cacheUp))/max(0.01,inFront);
    float inside=min(min(reflUV.x,reflUV.y),1.-max(reflUV.x,reflUV.y));
    vec3 reflectedSky=mix(vec3(0.65,0.785,0.809),vec3(0.26,0.54,0.72),clamp(reflected.y*1.75,0.,1.));
    if(inside>0.0 && inFront>0.0) {
        float angularRadius=mix(.017,.041,smoothstep(.08,.51,px));
        vec2 blur=min(vec2(.15),cacheScale*angularRadius/max(.17,inFront));
        vec2 edge=max(vec2(.002),.5/vec2(textureSize(skyMap,0)));
        vec3 skyLobe=.36*textureLod(skyMap,clamp(reflUV,edge,1.-edge),0.).rgb;
        skyLobe+=.16*textureLod(skyMap,clamp(reflUV+blur*vec2(.93,.39),edge,1.-edge),0.).rgb;
        skyLobe+=.16*textureLod(skyMap,clamp(reflUV+blur*vec2(-.93,-.39),edge,1.-edge),0.).rgb;
        skyLobe+=.16*textureLod(skyMap,clamp(reflUV+blur*vec2(-.39,.93),edge,1.-edge),0.).rgb;
        skyLobe+=.16*textureLod(skyMap,clamp(reflUV+blur*vec2(.39,-.93),edge,1.-edge),0.).rgb;
        reflectedSky=mix(reflectedSky,skyLobe,smoothstep(.005,.085,inside)*.88);
    }
    // At grazing angles the unresolved waves reflect the blue-green offshore water.
    vec3 c=mix(water,reflectedSky,mix(fresnel,0.36,smoothstep(65.,420.,d)));
    vec3 sun=normalize(vec3(-0.76,0.49,-0.36));
    float spec=max(dot(reflected,sun),0.);
    c+=vec3(1.,.91,.67)*(0.07*pow(spec,28.)+0.82*pow(spec,610.));
    float wind=n3(vec3(p*vec2(0.15,0.8)-vec2(0.3,0.19)*t,4.));
    c+=vec3(0.044,0.062,0.062)*(wind-0.5)*(1.-smoothstep(45.,150.,d));
    // Unresolved wave slopes reflect a broad sky hemisphere. Short waves
    // progressively merge into irregular, lower-contrast offshore patches.
    float offshore=smoothstep(12.,86.,d)*mix(.57,.94,smoothstep(.10,2.7,px));
    vec2 broad=mat2(.86,.51,-.51,.86)*p;
    float broadWave=flWaterNoise(vec3(broad*vec2(.10,.074)+vec2(-.068,.046)*t,7.23),px*.10);
    float chopPatch=flWaterNoise(vec3(broad*vec2(.43,.24)+vec2(.19,-.083)*t,13.2),px*.43);
    vec3 openWater=mix(vec3(.132,.488,.483),vec3(.396,.651,.659),.35+.33*broadWave+.25*chopPatch);
    openWater+=.19*(reflectedSky-vec3(.65,.77,.80));
    c=mix(c,openWater,offshore);
    if(d<170.) {
        c=flWash(c,rd.xz,length(p-ro.xz),t,px);
        c=flFloatingLeaf(c,p,t,px);
    }
    if(d>650. && d<1310.) {
        vec2 delta=p-(track(t)+vec2(-15.,3.));
        float radius=length(delta);
        float az=flBearing(delta);
        float shock=sin(3.*az-t*1.45+.07*radius);
        float ring=exp(-flSquare((radius-28.-3.2*shock)/8.));
        float ripple=sin(radius*0.48-t*1.81)*exp(-abs(radius-48.)/36.)*(1.-smoothstep(1.2,5.,px));
        c+=vec3(0.19,0.23,0.19)*(ring*0.65+ripple*.25)*flSpray(t);
    }
    if(d>120.) {
        // Distant capillary waves merge into wind streaks below the horizon.
        vec2 dir=normalize(rd.xz);
        vec3 bands=vec3(dir*114.+vec2(0.0,.045*t),log2(d)*5.3-.035*t);
        float footprint=max(pixelAngle*114.,7.65*px/d);
        float sheen=(flWaterNoise(bands,footprint)-.5)*.8
                   +(flWaterNoise(bands*2.29+4.,footprint*2.29)-.5)*.2;
        c+=vec3(.048,.073,.068)*sheen*smoothstep(120.,360.,d);
        float marineHaze=1.-exp(-d*.00048);
        c=mix(c,vec3(.49,.69,.694),marineHaze*.71);
    }
    return c;
}
vec2 flAxis(float h,float t) {
    return vec2(-15.*(1.-h)+12.*sin(3.14159*h)*(0.64+0.36*sin(t*.11)),3.-8.*sin(2.8*h));
}
vec4 tornado(vec3 ro,vec3 rd,float t) {
    // Intersect the spray and funnel's horizontal bounds before sampling the volume.
    vec2 center=track(t);
    float ray2=max(.0001,dot(rd.xz,rd.xz));
    vec2 toward=center-ro.xz;
    float mid=dot(toward,rd.xz)/ray2;
    float miss=length(toward-rd.xz*mid);
    if(mid<0. || miss>79. || rd.y< -0.016 || rd.y>0.48) return vec4(0.);
    // Thin high-altitude condensation needs a shorter, denser sample interval
    // than the wider surface spray. Expand it to allow for the ray's height change.
    float peak=clamp((ro.y+rd.y*mid+79.*abs(rd.y))/315.,0.,1.);
    if (ro.y+rd.y*mid>55.) {
        vec2 bent=center+flAxis(clamp((ro.y+rd.y*mid)/315.,0.,1.),t);
        mid=dot(bent-ro.xz,rd.xz)/ray2;
        miss=length(bent-ro.xz-rd.xz*mid);
    }
    float bound=ro.y+rd.y*mid>55.?15.+47.*pow(peak,6.):79.;
    if(miss>bound) return vec4(0.);
    float halfSpan=sqrt(max(0.,bound*bound-miss*miss)/ray2);
    float nearD=max(0.,mid-halfSpan),farD=mid+halfSpan;
    if(rd.y<0.) farD=min(farD,-ro.y/rd.y);
    if(nearD>=farD) return vec4(0.);
    float ceiling=315.;
    float low=ro.y+rd.y*nearD, high=ro.y+rd.y*farD;
    if(min(low,high)>ceiling+10.) return vec4(0.);
    float life=flCycle(t);
    float growth=smoothstep(5.,16.,life)*(1.-smoothstep(113.,131.,life));
    float tip=ceiling*(1.-growth);
    float spray=flSpray(t);
    if(max(low,high)<tip-12. && min(low,high)>33.) return vec4(0.);
    int samples=lens<0.25 ? 42 : 33;
    float stepD=(farD-nearD)/float(samples);
    vec4 sum=vec4(0.);
    for(int i=0;i<42;i++) {
        if(i>=samples) break;
        vec3 p=ro+rd*(nearD+(float(i)+0.53)*stepD);
        if(p.y<0. || p.y>ceiling+10.) continue;
        float h=clamp(p.y/ceiling,0.,1.);
        vec2 radial=p.xz-center-flAxis(h,t);
        float r=length(radial);
        float theta=flBearing(radial);
        float alpha=0.;
        vec3 rgb=vec3(0.);
        if (p.y>tip-10. && growth>0.001) {
            float radius=4.5+5.25*h+35.*pow(h,6.);
            float taper=smoothstep(tip-11.,tip+32.,p.y);
            radius*=mix(0.22+0.78*taper,1.,growth*growth*growth);
            float rot=-t*(0.48+0.21*(1.-h))+4.8*h+0.39*sin(h*8.0+t*.13);
            vec2 swirl=mat2(cos(rot),sin(rot),-sin(rot),cos(rot))*radial;
            vec3 q=vec3(swirl*0.118,p.y*.044-t*.39);
            float coarse=n3(q*.48+2.1);
            float curls=.58*n3(q+coarse*1.7)+.28*n3(q*2.6+4.)+.14*n3(q*6.19+1.8);
            float strandAngle=8.*theta+9.2*coarse+3.1*curls-0.088*p.y+t*2.4;
            // cos() may slightly overshoot on mobile fast-math paths. Squaring
            // a half-angle cosine avoids a fractional power of a negative base.
            float crest=clamp(flSquare(cos(.5*strandAngle)),0.,1.);
            float threads=crest*crest*(.72+.28*crest);
            float fibrils=n3(vec3(swirl*.71+2.*curls,p.y*.13-t*.95));
            float tearing=smoothstep(.31,.79,.55*curls+.45*fibrils);
            float gauze=r/radius-0.70*(curls-.5)-0.15*threads-0.23*(coarse-.5);
            float density=(1.-smoothstep(.32,1.33,gauze))*(.69+.36*curls+.16*threads);
            density*=.61+.39*tearing;
            float skirt=1.-smoothstep(.12,.69,abs(gauze-1.09));
            density+=skirt*(.33*threads+.16)*smoothstep(.34,.72,curls+.19*(fibrils-.5));
            density*=smoothstep(tip-10.,tip+5.,p.y)*(1.-smoothstep(ceiling-64.+19.*curls,ceiling+9.,p.y));
            float lit=clamp(.53-dot(radial/max(0.3,r),vec2(.79,-.54))*.38+.44*(curls-.5),0.,1.);
            rgb=mix(vec3(.385,.532,.590),vec3(.911,.943,.915),lit+.095*threads);
            rgb+=vec3(.105,.10,.083)*(curls-.5)+vec3(.075,.072,.061)*(fibrils-.5);
            rgb=mix(rgb,vec3(.53,.62,.65),.72*smoothstep(.74,1.,h));
            alpha=1.-exp(-density*stepD*(.080+.092*curls));
        }
        if (p.y<32. && r<60.) {
            float spin=theta-0.78*t;
            float lift=0.5+0.5*sin(5.*spin+.95*sin(3.*theta+.44*t)+p.y*.09);
            vec3 sprayQ=vec3(radial*.16-vec2(.27,-.15)*t,p.y*.28-t*.32);
            float curl=.67*n3(sprayQ)+.33*n3(sprayQ*2.35+2.1);
            float drops=n3(sprayQ*5.2+curl*2.6);
            // Short bursts shed from two rotating crests, then rise and unravel.
            float burst=clamp(.5+.5*cos(2.*theta-t*1.39+p.y*.142),0.,1.);
            float plume=flSquare(flSquare(burst))*burst*(.48+.52*sin(.83*t+theta)*sin(.83*t+theta));
            float mistTop=4.4+spray*(4.9+10.6*lift+7.3*curl+2.1*drops+6.8*plume);
            float ringR=20.8+4.1*lift+0.42*p.y;
            float skirt=exp(-flSquare((r-ringR-5.1*(curl-.5))/(4.6+0.25*p.y)));
            float haze=exp(-r*r/650.)*0.24;
            float density=(skirt+haze)*(1.-smoothstep(1.4,mistTop,p.y))*(.22+.94*curl+.22*drops)*spray;
            float mist=1.-exp(-density*stepD*.123);
            float litSpray=clamp(.19+.31*lift+.45*curl+.29*drops-.10*radial.x/max(1.,r),0.,1.);
            vec3 foam=mix(vec3(.47,.66,.70),vec3(.986,.99,.932),litSpray);
            rgb=mix(rgb*alpha,foam,mist);
            alpha+=mist*(1.-alpha);
        } else {rgb*=alpha;}
        // Discard an invalid sample before it can poison every subsequent
        // transmittance step. An empty sample contributes neither color nor opacity.
        if(!(alpha>0.) || isnan(alpha) || isinf(alpha) || any(isnan(rgb)) || any(isinf(rgb))) continue;
        alpha=min(1.,alpha);
        sum+=vec4(clamp(rgb,vec3(0.),vec3(alpha)),alpha)*(1.-sum.a);
        if(sum.a>.989) break;
    }
    return sum;
}
float flSeed(float id) {return fract(sin(id*91.713+18.11)*4375.23);}
vec4 flTree(vec2 p,float seed,float t,float pixel,float reflected){
    float size=.63+.8*seed;
    p/=size;
    pixel=max(.012,pixel/size);
    if(abs(p.x)>4.6 || p.y<-.05 || p.y>6.4) return vec4(0.);
    float habit=flSeed(seed*37.2+4.);
    float lean=(seed-.50)*(.39+1.04*habit);
    float elbow=(habit-.44)*.47;
    float bend=lean*p.y+elbow*sin(p.y*(.77+.54*seed)+seed*8.)+.08*sin(p.y*2.17+habit*7.);
    float bole=.052+.095*(1.-smoothstep(.35,4.2,p.y))+.021*habit;
    float wood=1.-smoothstep(bole,bole+pixel,abs(p.x-bend));
    wood*=1.-smoothstep(3.6,4.25,p.y);
    float sideLight=clamp((p.x-bend)*4.5+.48,0.,1.);
    float barkShade=.24+.38*n3(vec3(p.x*9.,p.y*1.6,seed*34.));
    if(p.y<3.2) {
        for(int j=0;j<6;j++){
            float k=float(j),v=flSeed(seed*14.+k*1.83);
            // Some trees grow a fan of slender braces. Others carry most
            // of their weight on two broad, seaward prop roots.
            if(j>2 && v<habit*.48) continue;
            float h=.44+(1.41+1.05*habit)*v;
            if(p.y>h+.06) continue;
            float u=clamp(p.y/h,0.,1.);
            float side=flSeed(seed*37.+k*.73)<.24+.50*habit ? -1. : 1.;
            float crown=lean*h+elbow*sin(h*(.77+.54*seed)+seed*8.)+.08*sin(h*2.17+habit*7.);
            float reach=(.18+(1.07+1.61*habit)*flSeed(seed*31.+k*2.11)+.30*v)*side;
            float bow=(.03+.69*v)*(2.*habit-.68);
            float kink=.095+.24*flSeed(seed*15.2+k*1.69);
            float wiggle=sin(u*5.6+v*8.)*sin(3.14159*u);
            float hook=.39+.46*v;
            float profile=mix((1.-u)*(1.+bow*u),1.-u*u*(3.-2.*u),hook);
            float root=crown+reach*profile+kink*wiggle;
            float radius=mix(.018+.026*v,.041+.044*v,u)*(1.+.21*sin(u*10.+k*2.));
            float slope=(reach*mix(bow-1.-2.*bow*u,-6.*u*(1.-u),hook)
                        +kink*(5.6*cos(u*5.6+v*8.)*sin(3.14159*u)
                        +3.14159*sin(u*5.6+v*8.)*cos(3.14159*u)))/h;
            float width=radius*sqrt(1.+min(12.,slope*slope));
            float branch=(1.-smoothstep(width,width+pixel,abs(p.x-root)))*(1.-smoothstep(h-.02,h+.05,p.y));
            if(branch>wood)sideLight=clamp((p.x-root)/max(.035,width)*.5+.48,0.,1.);
            wood=max(wood,branch);
            // Slender offshoots drop vertically from the older curved prop root.
            float attach=.32+.27*v;
            float rootAt=crown+reach*mix((1.-attach)*(1.+bow*attach),1.-attach*attach*(3.-2.*attach),hook)
                        +kink*sin(5.6*attach+v*8.)*sin(3.14159*attach);
            float limb=clamp((attach-u)/attach,0.,1.);
            float dangling=rootAt-side*(.10+.32*v)*limb+.061*sin(limb*2.72+3.*k)*limb;
            float twig=(1.-smoothstep(.009,.020+pixel,abs(p.x-dangling)))*(1.-smoothstep(attach-.02,attach+.02,u));
            // The youngest hanging roots stop above the water and taper to a point.
            float hanging=smoothstep(.32,.84,flSeed(k*2.63+seed*12.1));
            twig*=smoothstep(.025+.19*hanging,.042+.23*hanging,p.y);
            wood=max(wood,twig*.80);
        }
    }
    if(p.y>2.5 && p.y<4.5){
        float u=(p.y-2.5)/2.;
        float diverge=.35*sin(p.y*1.16+seed*9.)-.55;
        float branch=abs(abs(p.x-diverge)-u*(1.15+.56*seed));
        wood=max(wood,(1.-smoothstep(.038,.038+pixel,branch))*(1.-u));
    }
    float wind=(.08*sin(t*.8+seed*12.)+.04*sin(t*1.4+p.y*.8))*smoothstep(2.,5.,p.y);
    vec2 q=vec2(p.x-lean*3.-wind,p.y-3.43-.64*habit);
    q.x*=.83+.38*seed;
    q.y+=.20*(seed-.50)*q.x;
    vec2 leafPt=p-vec2(wind,0.);
    float clump=n3(vec3(leafPt*1.8,seed*49.));
    float grain=n3(vec3(leafPt*7.3,seed*19.));
    float leaf=n3(vec3(leafPt*vec2(20.,32.),seed*31.));
    float west=1.-length((q+vec2(.88+.49*habit,.01+.48*seed))/vec2(1.56+.60*seed,.90+.45*habit));
    float center=1.-length((q-vec2(.11-.43*habit,.25+.45*seed))/vec2(1.49+.44*habit,1.14+.53*seed));
    float east=1.-length((q-vec2(1.19+.73*seed,-.26+.53*habit))/vec2(1.37+.55*habit,.86+.31*seed));
    // Lower interlocking boughs interrupt the open root line in irregular clumps.
    float side=seed<.55?-1.:1.;
    float lowH=1.27+1.04*flSeed(seed*91.);
    float under=1.-length((leafPt-vec2(side*(.86+1.10*seed),lowH))/vec2(1.25+.55*seed,.59+.48*seed));
    float mid=1.-length((leafPt-vec2(lean*2.6+side*.64,2.76))/vec2(1.32,.96));
    float upper=max(west,max(center,east));
    float canopy=max(upper,max(mid,under));
    float young=flSeed(seed*23.73);
    vec2 lowTwig=leafPt-vec2(-side*(.48+1.14*young),1.05+.72*young);
    float sprig=1.-length(lowTwig/vec2(.43+.37*young,.26+.32*seed));
    canopy=max(canopy,sprig*(.70+.25*young)-.17);
    float contour=canopy+.53*(clump-.51)+.33*(grain-.50)+.14*(leaf-.48);
    float foliage=smoothstep(-pixel*.4,pixel*.55+.012,contour);
    float openings=smoothstep(.32,.54,.34*clump+.42*grain+.24*leaf);
    foliage*=mix(.53+.47*openings,1.,smoothstep(.02,.26,canopy));
    float mottle=n3(vec3(leafPt*vec2(.7,.9),seed*12.));
    float litHeight=max(q.y,(p.y-lowH)*.68-.37);
    float leafLit=clamp(.08+.33*clump+.31*grain+.20*leaf+.126*litHeight
                    -.046*q.x+.23*mottle+.12*(1.-clamp(canopy*1.4,0.,1.)),0.,1.);
    float shade=.74+.26*smoothstep(.32,.78,.67*mottle+.33*clump);
    vec3 leaves=mix(vec3(.054,.104,.069),vec3(.377,.453,.224),leafLit)*shade;
    float glint=smoothstep(.67,.86,leaf)*smoothstep(.49,.77,grain)*smoothstep(.33,.72,mottle);
    leaves+=vec3(.117,.112,.057)*glint;
    vec3 bark=mix(vec3(.135,.111,.086),vec3(.35,.287,.20),barkShade+.49*sideLight)*(.70+.16*smoothstep(.0,1.4,p.y));
    float moss=(1.-smoothstep(.24,1.08,p.y))*(.28+.46*clump);
    bark=mix(bark,vec3(.114,.157,.098)*(0.73+.42*grain),moss);
    float barkGrain=n3(vec3(p.x*27.+1.17*sin(p.y*5.3+seed*9.),p.y*6.2,seed*43.));
    float lenticels=smoothstep(.68,.90,n3(vec3(p.x*46.,p.y*52.,seed*32.)))*smoothstep(.44,.75,barkGrain);
    bark*=.71+.43*barkGrain;
    bark+=vec3(.087,.076,.048)*lenticels*(1.-moss);
    vec4 layer=vec4(bark*wood,wood);
    layer=vec4(leaves*foliage,foliage)+layer*(1.-foliage);
    if(reflected>.5) layer=vec4((layer.rgb*.55+vec3(.075,.155,.137)*layer.a)*.37,layer.a*.37);
    return layer;
}
vec4 flMangroves(vec3 ro,vec3 rd,float t){
    // Radial banks curve away on both ends. The opening faces the waterspout.
    float theta=flBearing(vec2(rd.z,-rd.x));
    if(theta<0.)theta+=6.2831853;
    if(theta<.27 || theta>4.84 || rd.y>.66 || rd.y<-.76)return vec4(0.);
    float a=max(.008,theta-.26), b=max(.008,4.85-theta);
    float fade=smoothstep(.008,.032,min(a,b));
    float dist=flBankRadius(theta);
    // Integrate angular spacing along the bank so trees recede into the distance at a point.
    float shore=2.39*theta-.262*cos(theta*2.53)+.155*sin(theta*4.14)+1.73*log(a)-1.53*log(b);
    float reach=max(.03,length(rd.xz));
    float vertical=rd.y/reach;
    float pixel=clamp(.0018*dist/reach,.018,.5);
    vec4 outColor=vec4(0.);
    float backH=ro.y+(dist+21.)*vertical;
    float detail=n3(vec3(shore*4.7,4.1,2.));
    float crownHeight=2.6+1.4*n3(vec3(shore*1.15,8.3,5.))+.58*detail;
    float dapple=n3(vec3(shore*19.,abs(backH)*3.8,9.7));
    crownHeight+=.35*(dapple-.5);
    float backA=fade*(1.-smoothstep(crownHeight-pixel,crownHeight+pixel,abs(backH)));
    vec3 deepGreen=mix(vec3(.063,.119,.094),vec3(.215,.266,.163),.09+.26*detail+.45*dapple+.08*abs(backH));
    if(backH<0.){backA*=.41;deepGreen=mix(deepGreen,vec3(.079,.236,.213),.55);}
    outColor=vec4(deepGreen*backA,backA);
    for(int i=0;i<2;i++){
        float row=float(i);
        float depth=dist+6.7*(1.-row);
        float height=ro.y+depth*vertical;
        if(height>8.7 || height< -8.1)continue;
        float s=shore+(1.-row)*theta*1.48+1.3*row;
        vec2 atRoot=ro.xz+rd.xz*(depth/reach);
        float tide=.046*sin(dot(atRoot,vec2(.55,.608))-.99*t+.33*sin(atRoot.y*.14))
                  +.021*sin(dot(atRoot,vec2(-1.575,.667))+1.55*t+.39*sin(atRoot.x*.19));
        float wetLine=height-tide;
        float reflectFlag=float(wetLine<0.);
        float waterBend=n3(vec3(shore*1.4,height*2.8-.14*t,12.4));
        float surfaceRip=sin(t*1.38+height*25.+theta*51.+waterBend*3.8)
                        +.41*sin(t*2.06+height*39.-theta*61.+waterBend*5.7);
        height=tide+abs(wetLine);
        if(reflectFlag>.5){
            float spread=min(1.,abs(wetLine)*1.03);
            s+=surfaceRip*.062*spread;
            height+=surfaceRip*.10*spread;
        }
        if(i==0 && height<.64){
            float bank=.23+.23*n3(vec3(theta*28.,6.7,5.));
            float a=(1.-smoothstep(bank-pixel,bank+pixel,height))*fade;
            vec3 mud=mix(vec3(.155,.153,.104),vec3(.216,.213,.145),n3(vec3(theta*61.,height*8.,4.)));
            if(reflectFlag>.5){a*=.62;mud=mix(mud,vec3(.10,.24,.215),.48);}
            outColor=vec4(mud*a,a)+outColor*(1.-a);
        }
        float cell=floor(s);
        for(int j=-1;j<=1;j++){
            float id=cell+float(j), seed=flSeed(id+row*53.);
            float center=id+.08+.85*flSeed(id*1.8+row*17.);
            float lateral=(s-center)*4.52;
            float crest=(.17*seed+.10)*smoothstep(.12,1.6,height);
            vec4 tree=flTree(vec2(lateral,height-crest),seed,t,pixel,reflectFlag);
            float wetWood=exp(-7.0*abs(wetLine));
            tree.rgb*=1.-.17*wetWood;
            float lip=(1.-smoothstep(.012,.032+pixel,abs(wetLine)))*(.37+.25*sin(t*1.65+theta*19.));
            tree.rgb=mix(tree.rgb,vec3(.46,.61,.55)*tree.a,lip);
            tree.rgb=mix(tree.rgb,vec3(.53,.65,.64)*tree.a,1.-exp(-.0023*depth));
            tree*=fade;
            if(i==0)tree.rgb=mix(tree.rgb,vec3(.198,.272,.212)*tree.a,.20);
            outColor=tree+outColor*(1.-tree.a);
        }
    }
    return outColor;
}

vec4 skyline(vec3 ro,vec3 rd,float t) {return flMangroves(ro,rd,t);}
