vec3 sky(vec3 rd,float t) {
    float e=rd.y;
    float angle=atan(rd.x,rd.z);
    vec3 direction=vec3(rd.x,0.0,rd.z);
    float dusk=pow(max(0.,dot(normalize(direction+vec3(.00001,0.,0.)),normalize(vec3(-.90,0.,.43)))),3.);
    vec3 horizon=mix(vec3(.339,.397,.482),vec3(.552,.443,.414),dusk*.76);
    vec3 air=mix(horizon,vec3(.135,.193,.297),smoothstep(-.015,.51,e));
    // An eroded low deck, viewed on a curved layer to avoid a singularity at the horizon.
    vec2 p=rd.xz*(1.1/(max(-.03,e)+.105));
    vec2 drift=vec2(t*.012,t*.0015);
    float macro=fb(vec3(p*.54-drift,12.81));
    float folds=fb(vec3(p*1.52+vec2(2.8*macro,2.4*macro)-drift*1.83,5.29));
    float scud=fb(vec3(p*3.45+2.6*vec2(folds,macro)-drift*2.8,21.04));
    float density=.52*macro+.32*folds+.16*scud;
    float shelfLevel=.118+.046*sin(angle*2.+.4)+.037*macro;
    float shelf=smoothstep(shelfLevel-.06,shelfLevel+.13,e+(density-.49)*.23);
    float apron=1.-smoothstep(.01,.108,abs(e-shelfLevel*.8+(density-.49)*.17));
    float trough=smoothstep(.44,.68,density)*.94;
    vec3 base=mix(vec3(.14,.176,.245),vec3(.058,.078,.128),shelf);
    base+=vec3(.18,.20,.237)*(folds-.45)+vec3(.075,.080,.105)*(scud-.5);
    base+=vec3(.038,.051,.072)*apron*(1.-trough);
    base+=dusk*vec3(.098,.047,.030)*(1.-shelf);
    float cover=clamp(.22 + .71*shelf + .56*trough,0.,.99);
    air=mix(air,base,cover*smoothstep(-.022,.074,e+(density-.49)*.13));
    // Low laminae and scattered scud pick up the last western light.
    float lamina=exp(-abs(e-shelfLevel-.046*(macro-.5)-.015*(scud-.5))*39.);
    air+=lamina*vec3(.026,.039,.050)*(1.-trough)*(.4+.6*dusk);
    vec3 rainP=vec3(rd.xz*vec2(4.3,3.2)-vec2(t*.013,0),e*1.82);
    float rain=fb(rainP+12.8)*.67+n3(rainP*3.2+5.6)*.33;
    air=mix(air,vec3(.235,.280,.351),smoothstep(.34,.66,rain)*(1.-smoothstep(.012,.24,e))*.59);
    return max(air,vec3(.018));
}
