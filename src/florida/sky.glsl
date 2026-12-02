float flSquare(float value){return value*value;}
float flPuff(vec3 p,vec3 center,vec3 radii) {
    return (1.0-length((p-center)/radii))*min(radii.x,min(radii.y,radii.z));
}
float flCloudShape(vec3 p,vec2 anchor) {
    // A low, flat-bottomed rain cloud in front of sunlit towers out over the strait.
    float anvil=flPuff(p,vec3(0.89,0.62,1.49),vec3(1.02,0.34,0.49));
    float base=flPuff(p,vec3(anchor.x+0.07,0.341,anchor.y+0.13),vec3(0.44,0.093,0.24));
    float a=flPuff(p,vec3(-0.86,0.47,2.20),vec3(0.44,0.28,0.34));
    float b=flPuff(p,vec3(-0.81,0.69,2.19),vec3(0.24,0.255,0.28));
    float c=flPuff(p,vec3(-1.15,0.43,2.13),vec3(0.35,0.24,0.31));
    float turrets=flPuff(p,vec3(-0.67,0.62,2.13),vec3(0.17,0.20,0.18));
    turrets=max(turrets,flPuff(p,vec3(-0.92,0.78,2.18),vec3(0.16,0.22,0.22)));
    turrets=max(turrets,flPuff(p,vec3(-1.12,0.60,2.14),vec3(0.15,0.23,0.17)));
    float farTower=flPuff(p,vec3(0.97,0.78,2.35),vec3(0.64,0.63,0.47));
    float towers=min(max(max(max(a,b),max(c,farTower)),turrets),p.y-0.225);
    return max(towers,max(anvil,base));
}
float flCloudDetail(vec3 p,float t) {
    vec3 q=p*8.0+vec3(-t*0.012,-t*0.0054,1.9);
    float rough=n3(q)*0.52+n3(q*2.14+4.)*0.26+n3(q*4.37+0.6)*0.14+n3(q*9.07+7.)*0.08;
    return (rough-0.48)*0.265;
}
vec3 sky(vec3 rd,float t) {
    float elev=max(rd.y,0.0);
    vec3 sun=normalize(vec3(-0.76,0.49,-0.36));
    float mu=clamp(dot(rd,sun),0.,1.);
    vec3 horizon=mix(vec3(0.69,0.81,0.81),vec3(0.90,0.90,0.79),pow(mu,5.));
    vec3 skyBlue=mix(horizon,vec3(0.215,0.492,0.700),1.-exp(-elev*3.75));
    skyBlue+=vec3(0.35,0.33,0.23)*(0.13*pow(mu,19.)+0.29*pow(mu,260.)
             +0.65*smoothstep(0.99984,0.99997,mu));
    // Scattered tradewind cumulus near the marine horizon, including astern.
    vec2 dome=rd.xz/(0.12+elev);
    float trade=fb(vec3(dome*1.33+vec2(-0.0025*t,0.),6.7));
    float flecks=smoothstep(0.50,0.66,trade)*smoothstep(-0.01,0.05,elev)*(1.-smoothstep(0.09,0.38,elev));
    skyBlue=mix(skyBlue,mix(vec3(0.69,0.75,0.76),vec3(0.89,0.90,0.85),smoothstep(0.52,0.67,trade)),flecks*0.87);
    if(rd.z<-0.08 || elev>0.97) return skyBlue;
    vec2 anchor=track(t)*0.001;
    float nearZ=max(0.38,0.53/max(rd.z,0.01));
    float farZ=min(4.2,2.96/max(rd.z,0.01));
    if(nearZ>=farZ) return skyBlue;
    float stride=(farZ-nearZ)/32.0;
    vec4 sum=vec4(0.);
    for(int i=0;i<32;i++) {
        float travel=nearZ+(float(i)+0.43)*stride;
        vec3 p=rd*travel;
        float form=flCloudShape(p,anchor);
        if(form< -0.14) continue;
        float density=form+flCloudDetail(p,t);
        if(density < -0.016) continue;
        float a=1.-exp(-smoothstep(-0.016,0.085,density)*stride*17.);
        vec3 litAt=p+sun*0.094;
        float litForm=flCloudShape(litAt,anchor)+flCloudDetail(litAt,t);
        float light=clamp(0.54+(density-litForm)*6.6,0.,1.);
        float underneath=smoothstep(0.18,0.70,p.y);
        vec3 shadow=mix(vec3(0.255,0.348,0.394),vec3(0.51,0.60,0.64),underneath);
        vec3 white=mix(vec3(0.82,0.85,0.82),vec3(0.98,0.975,0.91),underneath);
        vec3 cloud=mix(shadow,white,light*(0.61+0.39*underneath));
        cloud+=vec3(0.032,0.030,0.023)*smoothstep(-0.012,0.018,density)*(1.-smoothstep(0.018,0.063,density));
        sum+=vec4(cloud*a,a)*(1.-sum.a);
        if(sum.a>0.985) break;
    }
    vec3 color=sum.rgb+(1.-sum.a)*skyBlue;
    // An offshore shower, visible through the light-filled spray.
    // The offshore shower only contributes when the ray points seaward.
    // The accepted rays here have rd.z>0 (the cloud interval was nonempty).
    float az=atan(rd.x/max(.0001,rd.z));
    float veil=exp(-flSquare((az-0.28+0.25*elev)/0.43))*smoothstep(-0.012,0.024,elev)*(1.-smoothstep(0.19,0.43,elev));
    float rain=n3(vec3((az-elev*0.14)*17.-t*0.021,elev*2.,8.3));
    float filaments=n3(vec3((az-elev*0.13)*61.-t*0.053,elev*3.3,14.));
    return mix(color,vec3(0.42,0.531,0.566),veil*(0.28+0.34*rain+0.17*filaments));
}
