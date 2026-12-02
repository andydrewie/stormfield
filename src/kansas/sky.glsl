  float skySquare(float x){return x*x;}
// Updraft condensation is vertically sheared. Sample in a frame that turns
// with height and radius to carry its filaments into the central lowering.
float skyWallDensity(vec3 p,float phase) {
    vec2 offset=vec2(p.x+.018,(p.z-1.)*1.66);
    float radius=length(offset);
    float base=.300+.270*(1.-exp(-3.45*radius*radius))+.041*p.x;
    base+=.077*(1.-exp(-18.6*radius*radius))-.022*sin(3.6*p.x+.9);
    float turn=1.09*radius-.76*p.y+phase;
    float sn=sin(turn),cs=cos(turn);
    vec2 rot=mat2(cs,-sn,sn,cs)*offset;
    vec3 q=vec3(rot*6.7, (p.y-base*.52)*14.);
    float broad=n3(q);
    float v=n3(q*2.07+vec3(1.7*broad,-1.2*broad,.6));
    float density=(p.y-base)*6.9+.76*(broad-.52)+.42*(v-.48);
    if(density>-.21)density+=.20*(n3(q*4.67+v*1.75)-.5)+.064*(n3(q*9.03+v)-.49);
    return density;
}
vec3 skyWall(vec3 under,vec2 p,float t,float flank) {
    float start=.59,stepZ=.035;
    float phase=.034*sin(.015*t);
    vec4 sum=vec4(0.);
    vec3 sun=vec3(-.075,-.008,.057);
    for(int i=0;i<24;i++){
        float z=start+(float(i)+.45)*stepZ;
        vec3 world=vec3(p*z,z);
        float d=skyWallDensity(world,phase);
        if(d>.002){
            float toward=skyWallDensity(world+sun,phase);
            float light=clamp(.19+1.8*(d-toward),0.,1.);
            vec3 dark=vec3(.116,.145,.158);
            vec3 bright=mix(vec3(.480,.514,.509),vec3(.618,.609,.517),flank);
            float thin=exp(-2.20*max(toward,0.));
            vec3 c=mix(dark,bright,.07+.92*light*(.38+.62*thin));
            c+=vec3(.11,.111,.092)*thin*.56;
            float alpha=(1.-exp(-min(d,1.4)*stepZ*33.))*(1.-sum.a);
            sum+=vec4(c,1.)*alpha;
            if(sum.a>.98)break;
        }
    }
    return mix(under,sum.rgb+under*(1.-sum.a),.62);
}
// An elevated precipitation deck beyond the wall cloud. A real depth interval
// keeps the ragged edges of the low cloud bank from reading as parallel bands.
float skyBank(vec3 p) {
    // Uneven flanking towers stack up behind the rotating updraft.
    float deckA=1.-length((p-vec3(-1.48,.82,2.30))*vec3(.57,2.23,1.32));
    float deckB=1.-length((p-vec3(.98,.87,2.75))*vec3(.54,2.32,1.10));
    float deckC=1.-length((p-vec3(-.12,1.12,1.96))*vec3(.41,2.85,1.35));
    float crest=max(max(deckA,deckB),deckC);
    if(crest<-.43)return -.2;
    vec3 n=p*vec3(3.2,4.6,3.26);
    float broad=n3(n);
    float detail=n3(n*2.07+vec3(broad*.91,broad*1.42,-broad));
    float rho=crest*.58+.48*(broad-.50)+.29*(detail-.53);
    if(rho>-.14)rho+=.15*(n3(n*4.77+2.20*detail)-.5)+.075*(n3(n*10.75+detail)-.52);
    return rho;
}

vec3 skyRainDeck(vec3 bg,vec3 rd,float t,float warm) {
    if(rd.z<.10 || rd.y<.035) return bg;
    float h = max(.01,rd.y);
    float a = max(1.18,.25/h);
    float b = min(4.75,1.64/h);
    if (b<=a) return bg;
    float stepD = (b-a)/28.;
    float march=a+.45*stepD;
    vec4 sum=vec4(0.);
    vec3 sun=vec3(-.77,.20,.45);
    for (int i=0;i<28;i++) {
        vec3 p=rd*march+vec3(.084*sin(t*.022),.021*smoothstep(0.,18.,t),.074*sin(t*.016));
        float mass=skyBank(p);
        if(mass>.0) {
            float ao=skyBank(p+sun*.18);
            float lit = clamp(.39+3.4*(mass-ao)+.48*(p.y-.61),.0,1.);
            float transmission = exp(-3.*max(0.,ao));
            vec3 shade=mix(vec3(.193,.239,.265),vec3(.325,.332,.288),warm);
            vec3 rim=mix(vec3(.614,.676,.640),vec3(1.03,.929,.664),warm);
            vec3 cloud=mix(shade,rim,lit*(.32+.68*transmission));
            cloud+=vec3(.14,.14,.115)*transmission*(1.-smoothstep(.012,.145,mass));
            float fog=1.-exp(-mass*stepD*16.5);
            sum+=vec4(cloud,1.)*fog*(1.-sum.a);
            if(sum.a>.975)break;
        }
        march+=stepD;
    }
    return mix(bg,sum.rgb+bg*(1.-sum.a),.93*smoothstep(.015,.13,h));
}

// Low-angle light filtering under the precipitation core.
vec3 sky(vec3 rd, float t) {
    float h = max(rd.y, 0.0);
    vec2 front = normalize(track(t));
    vec2 right = vec2(front.y, -front.x);
    float fw = dot(rd.xz, front);
    float side = dot(rd.xz, right);
    vec3 sunlight = normalize(vec3(-0.72,0.082,0.82));
    float sunward = clamp(dot(rd, sunlight),0.0,1.0);
    float warm = pow(sunward,4.0);
    float horizon = exp(-h*4.6);
    vec3 upper = mix(vec3(.210,.264,.291),vec3(.470,.496,.430),warm);
    vec3 lower = mix(vec3(.424,.458,.452),vec3(.948,.843,.586),warm);
    vec3 col = mix(upper,lower,horizon);
    col += vec3(.123,.108,.058)*pow(sunward,48.0)*exp(-h*2.7);

    // The overhead deck lies on a broad curved shell, so its texture gets
    // compressed into deep horizontal strata toward the horizon.
    vec2 deck = rd.xz/(0.17+h)*1.9+vec2(-t*.003,t*.001);
    float big = n3(vec3(deck*0.61,3.7));
    float billows = fb(vec3(deck.x*2.1,deck.y*3.4,1.8+big*2.5));
    float relief = fb(vec3(deck.x*2.1-.061,deck.y*3.4+.105,1.8+big*2.5));
    float solid = smoothstep(.19,.80,big*.54+billows*.46+h*.38-warm*.22);
    vec3 roof = mix(vec3(.142,.175,.183),vec3(.432,.458,.447),billows);
    roof+= vec3(.30,.29,.24)*(relief-billows) + warm*vec3(.090,.078,.044);
    col = mix(col,roof,solid*.95*smoothstep(.013,.25,h));



    // Project the asymmetric, layered mesocyclone onto its tangent plane.
    // The rounded bases and swept wings create its foreshortened underside.
    if (fw > .18) {
        vec2 p = vec2(side,h)/fw;
        float scale = 950./max(length(track(t)),400.);
        p/=scale;
        vec3 churn = vec3(p*vec2(2.45,4.6),27.0+t*.0027);
        float macro = n3(churn);
        vec2 distortion=vec2(macro-.5,n3(churn+vec3(4.3,-5.7,.7))-.5);
        vec2 swirl=p+distortion*vec2(.16,.068);
        float q=fb(vec3(swirl*vec2(7.2,14.),5.3+t*.010));
        float ridges=n3(vec3(swirl*vec2(20.,34.),15.+q*2.3));
        float grain= n3(vec3(swirl*vec2(43.,82.),4.+q*3.+t*.007));
        float rag = (macro-.5)*.040 + (q-.5)*.065
                  + (ridges-.5)*.012+(grain-.5)*.006;
        float warmSide = .15+.75*(1.0-smoothstep(-1.00,.65,p.x));
        // Three scales of cloud lowering: broad shelf, rotating collar,
        // and a compact central wall. The base rises away from the vortex.
        float wing = p.x + .08 + .18*p.y;
        float off = p.x+.025+(macro-.5)*.14;
        float collar = .39+.245*(1.-exp(-wing*wing*2.7))+.058*p.x;
        float drop = exp(-pow(abs(off)/.31,2.7));
        float deep = collar - .102*drop;
        float deckRag = rag*(.7+min(abs(p.x),1.0));
        float arc = p.y - (deep+deckRag+.009*(1.-smoothstep(0.,14.,t)));
        if(arc<.031 || fw<.44)col=skyRainDeck(col,rd,t,warm);
        float curtain=(1.-smoothstep(.29,.63,p.y))*smoothstep(.22,.73,fw);
        float trailing = smoothstep(-.17,.30,p.x+.12*(macro-.5));
        float shaftBody = smoothstep(.08,.53,p.x+.036*p.y+.09*(macro-.5));
        // Wind shear bends successive precipitation shafts by different amounts.
        float shear=.17*p.y+.045*p.y*sin(4.8*p.x+.043*t)+.013*(macro-.5)+.009*(q-.5);
        float rainX=p.x-shear;
        float shafts = fb(vec3(rainX*7.8,p.y*2.1,9.+t*.008));
        float finePhase=(rainX-.095*p.y)*69.;
        float threads=mix(n3(vec3(finePhase,p.y*3.2,8.2+t*.018)),.5,
                          smoothstep(.25,1.0,fwidth(finePhase)));
        float narrowShaft = .6*n3(vec3((rainX-.12*p.y)*16.,p.y*2.2,3.4))
                          +.4*n3(vec3((rainX-.12*p.y)*34.,p.y*2.1,7.5));
        float stalk=rainX-.11*p.y;
        float ribbon = .16+.84*exp(-skySquare((stalk-.46-.029*(macro-.5))/.155));
        float streak=trailing*curtain*ribbon*(narrowShaft-.48+.40*(threads-.5));
        float rain = curtain*trailing*(.28*shaftBody+
                  .78*smoothstep(.18,.72,shafts*.84+threads*.16+.09*p.x));
        vec3 rainCol = mix(vec3(.230,.268,.292),vec3(.389,.432,.430),shafts);
        col = mix(col,rainCol,rain*.86);
        col += vec3(.107,.119,.118)*streak*(.74+.26*smoothstep(0.,12.,t));

        float edgeMask=smoothstep(-.014,.024,arc);
        float frontMask=smoothstep(.18,.44,fw);
        float rootShade = .14+.58*smoothstep(.06,.65,abs(wing));
        float crease=p.y-collar-deckRag+(q-.5)*.070+.014*sin(p.x*7.+q*4.);
        // Perspective sweeps the base filaments around the near side of the
        // updraft. A shifted sample puts soft shadows under each anvil lobe.
        vec2 rollP=vec2(swirl.x*4.8, (p.y-deep*.64)*12.5)+distortion.yx*.95;
        float churnA=fb(vec3(rollP+q*.46,2.5+t*.009));
        float churnB=fb(vec3(rollP+q*.46+vec2(.19,-.21),2.5+t*.009));
        float volume=churnA-churnB;
        vec3 fibers=vec3(rollP*vec2(3.95,5.1)+vec2(churnA*4.5,2.9*q),8.72+t*.025);
        float fiberA=n3(fibers);
        float fiberB=n3(fibers+vec3(-.23,.31,0.));
        float wispLight=(fiberA-fiberB)*.090+.056*(fiberA-.50);
        float cloudEdge=smoothstep(-.065,.058,crease);
        float wallEdge = exp(-skySquare((p.y-collar+.016-deckRag)/.038)) * drop;
        float smallRoll=exp(-skySquare((crease-.021)/.030));
        float litRoll=exp(-skySquare((crease-.115)/.048));
        float nextRoll=exp(-skySquare((crease-.227)/.066));
        float deepRoll=exp(-skySquare((crease-.190)/.032));
        vec3 under=mix(vec3(.142,.169,.177),vec3(.309,.332,.320),rootShade);
        float modeling=(q-.5)*.20+(ridges-.5)*.043+(grain-.5)*.025+(macro-.5)*.145
             + .30*volume + .19*(churnA-.5) + wispLight;
        under+=vec3(.089,.091,.079)*wallEdge*(.35+.65*warmSide);
        under+=vec3(.105,.102,.084)*smoothstep(.25,.80,churnA)*cloudEdge;
        under+=vec3(.97,1.,.94)*modeling;
        under += vec3(.151,.147,.122)*smallRoll*(.20+.8*warmSide);
        under += vec3(.102,.096,.081)*litRoll*warmSide;
        under += vec3(.064,.069,.065)*nextRoll;
        under -= vec3(.042,.040,.033)*deepRoll;
        float shelf=collar+.230+.055*sin(.9+p.x*2.4)+(macro-.5)*.11;
        float sheen=exp(-skySquare((p.y-shelf-deckRag)/.055));
        under+=vec3(.117,.118,.104)*sheen*(.32+.8*warmSide);
        under=mix(under,roof+.01,smoothstep(.48,.96,arc)*.60);
        if(arc>-.018 && arc<.98)under=mix(skyWall(under,p,t,warmSide),under,smoothstep(.65,.98,arc));
        col=mix(col,under,edgeMask*frontMask);

        // Frayed tendrils close to the cloud base with a small amount of
        // transmitted horizon light in their optically thin edges.
        float fil = (q*.70+ridges*.30-.46)*.069;
        float scud = smoothstep(-.028,.014,arc+fil)*(.25+q*.35);
        col=mix(col,under*.89,scud*(1.-edgeMask)*frontMask);
    }
    else col=skyRainDeck(col,rd,t,warm);
    return max(vec3(.015),col);
}
