float coRoad(float z){return -.204*z+1.28*sin(z*.032)+.33*sin(z*.073);}
float coSoil(vec2 p){
    return mix(n3(vec3(p,13.7)),.50,smoothstep(.44,1.82,max(length(dFdx(p)),length(dFdy(p)))));
}
float rangeGust(vec2 p,float t) {
    // Nested gust fronts have longer crests than widths and propagate downwind.
    vec2 w=vec2(dot(p,vec2(.90,.43)),dot(p,vec2(-.43,.90)));
    float broad=sin(w.x*.063-t*.52+.96*sin(w.y*.031+w.x*.009)+.43*sin(w.y*.075-t*.13));
    float line=sin(w.x*.337-t*2.13+1.77*sin(w.y*.078+t*.16)+.57*sin(w.x*.051-w.y*.027));
    return clamp(.44+.31*broad+.27*line,0.,1.);
}
vec3 land(vec3 ro,vec3 rd,float t,vec3 skyColor){
    float farD=min(15000.,-ro.y/min(-.0001,rd.y));
    vec2 p=ro.xz+rd.xz*farD;
    float road=abs(p.x-coRoad(p.y));
    float mac=coSoil(p*.122),groundPatch=coSoil(p*.69),grit=coSoil(p*43.3),clod=coSoil(p*7.7);
    float rut=abs(road-.94-.108*sin(.36*p.y));
    float trackBurn=(1.-smoothstep(.11,.49,rut))*(.59+.41*coSoil(vec2(p.x*4.6,p.y*.47)));
    vec3 clay=vec3(.461,.330,.247)*(.65+.27*mac+.14*groundPatch+.17*clod);
    float pebbles=smoothstep(.57,.80,grit);
    clay+=vec3(.135,.120,.108)*(pebbles+.46*(clod-.5)) - .057*trackBurn;
    float gravel=coSoil(p*18.3);
    clay+=vec3(.112,.09,.072)*(gravel-.5);
    float canopy=.22+.10*(mac-.5);
    vec2 turf=ro.xz+rd.xz*(farD*(1.-canopy/ro.y));
    float gust=rangeGust(turf,t);
    // Heterogeneous shortgrass, reflected light and bands of bent straw remain
    // visible below the resolution of a single leaf.
    float pasture=n3(vec3(turf*.047,38.3));
    float meadow=n3(vec3(turf*.173+vec2(.52*pasture,-.39*pasture),9.72));
    float extent=min(130.,max(length(dFdx(turf)),length(dFdy(turf))));
    float fiber=coSoil(vec2(turf.x*4.4-turf.y*2.5,turf.x*2.4+turf.y*4.1)+
        vec2(.55*meadow-.86*gust,.57*pasture));
    float stems=coSoil(vec2(turf.x*13.4-turf.y*7.7,turf.x*1.95+turf.y*3.4)+fiber);
    float cover=clamp(.52*meadow+.37*pasture+.11*fiber,.0,1.);
    vec3 range=mix(vec3(.300,.277,.189),vec3(.436,.395,.263),cover);
    range+=vec3(.128,.113,.070)*(fiber-.48)+vec3(.096,.080,.049)*(stems-.48);
    float ripple=1.-smoothstep(2.5,29.,extent);
    float flash=mix(.44,smoothstep(.19,.89,gust),ripple);
    float reach=clamp(rd.x*.35+rd.z*.38+.50,.19,1.);
    range+=vec3(.191,.152,.093)*(flash-.38)*(.67+.33*reach);
    // Wider weather bands cross even the most distant fields without requiring
    // thousands of faraway stems or introducing a cutoff at a particular zoom.
    vec2 broad=turf*.21;
    float broadLight=rangeGust(broad,t*.70);
    range+=vec3(.091,.074,.042)*(broadLight-.44)*smoothstep(21.,165.,farD)*(1.-smoothstep(41.,125.,extent));
    float gravelEdge=2.96+.57*(groundPatch-.5)+.33*(mac-.5);
    // Western light casts long, diffuse contact shadows across patchy shortgrass.
    vec2 shadowKey=floor((p-vec2(.42,-.83))/3.85);
    float bush=n3(vec3(shadowKey,7.3));
    vec2 bushRoot=(shadowKey+vec2(.14+.72*n3(vec3(shadowKey,19.)),.14+.72*n3(vec3(shadowKey,25.))))*3.85;
    vec2 d=p-bushRoot;
    float along=dot(d,vec2(.5,-.866));
    float across=dot(d,vec2(.866,.5));
    float width=.27+.46*bush;
    float shadow=exp(-across*across/(width*width*.88)-pow(abs(along-.45)/1.53,2.));
    if(bush>.54&&abs(bushRoot.x-coRoad(bushRoot.y))>3.15)
        range*=1.-.20*shadow*(1.-smoothstep(38.,115.,farD));
    vec3 c=mix(clay,range,smoothstep(gravelEdge-.18,gravelEdge+.33,road));
    // A shallow wind-driven layer of loose soil occasionally leaves the track.
    vec2 veilPoint=ro.xz+rd.xz*farD*(1.-.095/ro.y);
    float wind=rangeGust(veilPoint,t);
    float lateral=veilPoint.x-coRoad(veilPoint.y);
    float dustStrip=exp(-.17*(lateral-1.85)*(lateral-1.85));
    float loose=n3(vec3(veilPoint.x*.64-t*.86,veilPoint.y*.29-t*.32,4.6));
    float powder=dustStrip*smoothstep(.55,.92,wind)*smoothstep(.31,.76,loose)
                 *(1.-smoothstep(45.,170.,farD));
    c=mix(c,vec3(.620,.478,.342),powder*.145);
    vec3 haze=mix(vec3(.337,.285,.293),vec3(.534,.378,.262),pow(max(dot(rd,normalize(vec3(-.499,.083,.865))),0.),3.9));
    // The horizontal sightline grazes a shallow layer of warm suspended soil.
    // Match the distant piedmont near the geometric plane change.
    vec2 bearing=normalize(rd.xz);
    float skylineRelief=fb(vec3(bearing*31.,4.82));
    haze+=vec3(.054,.042,.032)*(skylineRelief-.49);
    return mix(c,haze,.985*(1.-exp(-farD*.00215)));
}
float coRectangle(vec2 p,vec2 halfSize,vec2 aa){
    vec2 a=clamp((halfSize+.5*aa-abs(p))/max(aa,vec2(.0001)),0.,1.);
    return a.x*a.y;
}
vec4 coBrush(vec3 ro,vec3 rd,float t){
    // Ray traversal visits only cells between the soil surface and shrub tops.
    if(rd.y>=-.003||rd.y<-.80)return vec4(0.);
    float cell=3.85;
    float lo=rd.y<-.001?max(0.,(.84-ro.y)/rd.y):0.;
    float hi=rd.y<-.001?min(138.,-ro.y/rd.y):138.;
    if(hi<lo||lo>138.)return vec4(0.);
    vec2 pos=ro.xz+rd.xz*(lo+.0008);
    vec2 key=floor(pos/cell),side=sign(rd.xz);
    vec2 inv=1./max(abs(rd.xz),vec2(.000001));
    vec2 next=(mix(fract(pos/cell),1.-fract(pos/cell),step(vec2(0.),rd.xz))*cell)*inv+lo;
    vec2 jump=cell*inv;
    vec4 sum=vec4(0.);
    vec2 right=normalize(vec2(rd.z,-rd.x));
    for(int i=0;i<27;i++) {
        float id=n3(vec3(key,7.3));
        vec2 root=(key+vec2(.14+.72*n3(vec3(key,19.)),.14+.72*n3(vec3(key,25.))))*cell;
        float s=dot(root-ro.xz,rd.xz)/max(dot(rd.xz,rd.xz),.01);
        if(s>0.&&s<hi+1.&&id>.54&&abs(root.x-coRoad(root.y))>3.15){
            float w=.21+.65*id;
            float h=.11+.61*id;
            vec2 q=vec2(dot(root-ro.xz,right),ro.y+rd.y*s);
            if(abs(q.x)<w*1.25&&q.y>0.&&q.y<h*1.22) {
                q.x+=.046*sin(1.8*t+id*32.+key.x)*q.y;
                vec2 shape=vec2(q.x/w,(q.y-.29*h)/(.64*h));
                float g=n3(vec3(q*8.7,4.7+id*11.)),tw=n3(vec3(q*26.,id*87.));
                float upper=1.-length((shape-vec2(.10,.14))/vec2(.65,.92));
                float branch=max(upper,1.-length((shape+vec2(.45,.05))/vec2(.53,.66)));
                branch=max(branch,1.-length((shape-vec2(.44,.01))/vec2(.59,.68)));
                float fine=n3(vec3(q*73.,id*48.2));
                float envelope=branch+.62*(g-.5)+.48*(tw-.5)+.28*(fine-.50);
                float aa=max(.036,s*.0015);
                float a=smoothstep(-aa,.095+aa,envelope)*(.64+.32*tw)*(1.-smoothstep(54.,103.,s));
                float rim=clamp(.48-.37*shape.x+.21*shape.y+.85*(g-.5)+.37*(tw-.5),0.,1.);
                vec3 c=mix(vec3(.180,.156,.134),vec3(.481,.409,.307),rim);
                float stems=smoothstep(.52,.78,tw)*smoothstep(.30,.85,q.y/h);
                c+=vec3(.086,.064,.035)*stems+.047*(fine-.47);
                float woody=1.-smoothstep(.08,.29,q.y/h);
                c=mix(c,vec3(.255,.191,.139)+.091*(g-.45),woody*.73);
                sum+=vec4(c,1.)*a*(1.-sum.a);
                if(sum.a>.97)break;
            }
        }
        if(min(next.x,next.y)>hi)break;
        if(next.x<next.y){next.x+=jump.x;key.x+=side.x;}
        else{next.y+=jump.y;key.y+=side.y;}
    }
    return sum;
}
vec4 skyline(vec3 ro,vec3 rd,float t){
    vec4 c=coBrush(ro,rd,t);
    // The right-hand wire fence diverges from the curve in the ranch track.
    float denom=rd.x+.105*rd.z;
    if(abs(denom)<.00001)return c;
    float d=(5.15-ro.x-.105*ro.z)/denom;
    if(d<0.||d>510.)return c;
    vec3 q=ro+d*rd;
    if(q.y<-.01||q.y>1.79)return c;
    float stepP=6.28;
    float idx=floor(q.z/stepP+.5);
    float id=n3(vec3(idx,8.,11.));
    float local=q.z-idx*stepP-(id-.5)*.28;
    float lean=(id-.47)*.115;
    vec2 aa=clamp(fwidth(vec2(q.z,q.y)),vec2(.002),vec2(1.24));
    float h=1.45+.27*id;
    float post=coRectangle(vec2(local-lean*q.y,q.y-h*.5),vec2(.082+.052*id,h*.50),aa);
    float streak=n3(vec3(local*91.,q.y*5.8,id*34.5));
    vec3 cedar=mix(vec3(.157,.122,.105),vec3(.409,.296,.209),
       clamp(.31+.85*streak-.37*local/max(.07,.11*id),0.,1.));
    cedar*=1.-.16*smoothstep(1.3,1.62,q.y);
    float span=fract(q.z/stepP),sag=span*(1.-span)*.067;
    float yw=q.y+sag;
    float wireD=min(abs(yw-.44),min(abs(yw-.79),abs(yw-1.17)));
    float soft=max(.0041,.57*aa.y);
    float wire=exp(-wireD*wireD/(soft*soft))*min(1.,.012/max(.002,aa.y));
    float tie=coRectangle(vec2(local-lean*q.y,q.y-1.168),vec2(.12,.014),aa);
    float longFade=1.-smoothstep(225.,510.,d);
    post*=longFade;
    wire=max(wire,.48*tie)*longFade;
    vec3 metal=mix(vec3(.231,.196,.178),vec3(.642,.461,.312),.20+.52*streak);
    c=vec4(metal*wire,wire)+c*(1.-wire);
    return vec4(cedar*post,post)+c*(1.-post);
}
vec2 coRopeBend(float h,float t){
    float k=clamp(h,0.,1.12);
    float wave=sin(k*7.57-.44+.17*sin(t*.17));
    float sway=sin(t*.33+k*9.);
    float neck=sin(k*21.4-.79+t*.18)+.47*sin(k*37.1+t*.28);
    float jitter=n3(vec3(k*11.6,.105*t,19.7))-.5;
    vec2 bend=vec2(10.+36.*wave+7.2*sway+4.15*neck+5.7*jitter+17.*k*k,
           9.*sin(k*6.08+.08*t)+5.7*sin(k*17.9+.14*t)+4.5*k);
    return mix(bend,vec2(10.4,3.5),smoothstep(.77,1.04,k));
}
vec4 tornado(vec3 ro,vec3 rd,float t){
    vec2 ctr=track(t);
    float rr=dot(rd.xz,rd.xz);
    if(rr<.045)return vec4(0.);
    float along=dot(ctr-ro.xz,rd.xz)/rr;
    if(along<0.)return vec4(0.);
    float sectionY=ro.y+rd.y*along;
    if(sectionY< -68.||sectionY>452.)return vec4(0.);
    float dx=length((ro.xz+rd.xz*along)-ctr);
    if(dx>164.)return vec4(0.);
    // A narrow optical tube with a changing centreline and separate,
    // translucent windings along its edge.
    float h=clamp(sectionY/340.,0.,1.12);
    vec2 bend=coRopeBend(h,t);
    vec2 rel=ro.xz-ctr-bend;
    float closest=-dot(rel,rd.xz)/rr;
    float impact2=dot(rel+rd.xz*closest,rel+rd.xz*closest);
    float band=32.+19.*h+55.*pow(h,7.);
    if(sectionY<75.)band=max(band,112.);
    if(impact2>band*band)return vec4(0.);
    float chord=sqrt((band*band-impact2)/rr);
    float lo=closest-chord,hi=closest+chord;
    if(abs(rd.y)>.00001){
        float a=(-.32-ro.y)/rd.y,b=(349.-ro.y)/rd.y;
        lo=max(lo,min(a,b));hi=min(hi,max(a,b));
    }
    if(hi<=lo)return vec4(0.);
    float stepD=(hi-lo)/40.;
    float foot=167.*(1.-smoothstep(.3,8.8,t));
    float zoomDetail=1.-smoothstep(.13,.275,lens);
    float onset=smoothstep(3.15,9.65,t);
    vec4 result=vec4(0.);
    vec2 sampleDepth=vec2(0.);
    for(int i=0;i<40;i++){
        vec3 p=ro+rd*(lo+(float(i)+.43)*stepD);
        float y=clamp(p.y/340.,0.,1.09);
        vec2 v=p.xz-ctr-coRopeBend(y,t);
        float r=length(v);
        float irregular=n3(vec3(14.4*y,.091*t,7.28));
        float rad=(4.4+5.4*sqrt(y)+4.35*y+43.*pow(y,7.1))*(.74+.55*irregular);
        float spin=t*.65-19.1*y+2.31*sin(y*9.5+.12*t);
        float sn=sin(spin),cs=cos(spin);
        vec2 tw=mat2(cs,sn,-sn,cs)*v;
        float core=0.,fil=0.,dust=0.;
        vec3 steam=vec3(0.),soil=vec3(0.);
        if(p.y>foot-12.&&r<2.36*rad+6.){
            vec3 n=vec3(tw*.126,p.y*.060-.53*t);
            float bowl=n3(n*.60),wr=n3(n*1.76+1.65*bowl),strand=n3(n*4.5+wr);
            float radius=rad*(.85+.60*(bowl-.5)+.30*(wr-.5));
            float asym=length(tw*vec2(.91,1.11)+.16*rad*vec2(bowl-.52,wr-.50));
            float form=1.-smoothstep(-.33,.47,(asym-radius)/max(rad,1.));
            float cut=smoothstep(foot-12.,foot+14.,p.y)*(1.-smoothstep(270.,343.,p.y));
            float shredded=.61+.36*bowl+.20*wr;
            core=form*(.047+.106*bowl)*cut*shredded;
            // Sparse vapor lifts from the downwind flank. Keep its light and
            // optical depth tied to the surrounding condensation.
            float drift=n3(vec3(y*5.67,.105*t,9.15));
            vec2 lee=vec2(1.,.19*sin(y*8.1+.18*t));
            vec2 fleck=v-lee*rad*(1.22+.49*drift);
            vec2 trailer=v+vec2(.93,-.24)*rad*(1.14+.31*wr);
            float wisp=exp(-dot(fleck,fleck)/max(2.,rad*rad*(.18+.16*bowl)));
            float thread=exp(-dot(trailer,trailer)/max(2.,rad*rad*.22));
            float eroded=smoothstep(.37,.70,.55*bowl+.45*wr+.16*(drift-.5));
            fil=(.021*wisp+.008*thread)*eroded*cut*(1.-smoothstep(.61,.86,y));
            float lateral=dot(v/max(.01,r),normalize(vec2(-.94,.33)));
            float glint=smoothstep(-.43,.83,lateral+.54*(bowl-.5)+.28*(wr-.5));
            steam=mix(vec3(.205,.173,.204),vec3(.718,.550,.443),glint);
            steam+=vec3(.072,.063,.059)*(wr-.49)+.049*(strand-.5);
            steam=mix(steam,vec3(.373,.291,.306)+.11*(bowl-.5),smoothstep(244.,319.,p.y)*.91);
        }
        if(p.y<56.&&onset>.0){
            vec2 base=p.xz-ctr-coRopeBend(.0,t);
            vec2 dl=base-vec2(.71*p.y+3.*sin(.16*p.y+.43*t),-.21*p.y);
            float a=.31*t-.037*p.y;
            vec2 swirl=mat2(cos(a),sin(a),-sin(a),cos(a))*dl;
            vec3 dustUV=vec3(swirl*.067,p.y*.128-.40*t);
            float roll=n3(dustUV*.54),fray=n3(dustUV*1.59+roll*1.8);
            float mass=1.-length(vec3(dl.x/44.,dl.y/32.,(p.y-9.)/27.))+.69*(roll-.48)+.33*(fray-.52);
            float tail=1.-length(vec3((base.x-26.)/56.,(base.y-4.)/24.,(p.y-2.)/10.))+.55*(roll-.5);
            dust=onset*(.104*smoothstep(-.16,.60,mass)+.037*smoothstep(-.12,.70,tail))*(.43+.79*roll);
            // Low grass, scattering and furrow relief dissolve the foot of
            // the lofted dust into the tawny field at grazing angles.
            dust*=smoothstep(-.32,3.1+4.7*fray,p.y);
            float bright=clamp(.54-dl.x*.009+.68*(roll-.5)+.51*(fray-.5),.0,1.);
            soil=mix(vec3(.316,.197,.170),vec3(.745,.507,.341),bright);
        }
        float total=core+fil+dust;
        if(total>.00003){
            vec3 flanks=mix(steam,vec3(.589,.488,.439),.38);
            vec3 c=(core*steam+fil*flanks+dust*soil)/total;
            float a=(1.-exp(-total*stepD))*(1.-result.a);
            sampleDepth+=vec2(lo+(float(i)+.43)*stepD,1.)*a*(core+fil)/total;
            result+=vec4(c,1.)*a;
            if(result.a>.985)break;
        }
    }
    // A ray through the narrow rope crosses both its lit and shaded faces.
    // Resolve the fine vapor sheets at their opacity-weighted surface.
    if(sampleDepth.y>.012){
        vec3 p=ro+rd*(sampleDepth.x/sampleDepth.y);
        float y=clamp(p.y/340.,0.,1.);
        vec2 v=p.xz-ctr-coRopeBend(y,t);
        float spin=.63*t-24.*y+2.6*sin(9.6*y+.12*t);
        vec2 dir=mat2(cos(spin),sin(spin),-sin(spin),cos(spin))*v/max(4.6,length(v));
        float rise=p.y-4.62*t;
        float rough=n3(vec3(dir*2.79,rise*.075));
        float vane=n3(vec3(dir*4.89+vec2(rough*1.73,-rough*1.38),rise*.109));
        float filament=n3(vec3(dir*9.45+vec2(1.34*vane,.83*rough),rise*.116));
        float sheet=1.-smoothstep(.024,.205,abs(filament-.52));
        float shadow=(rough-.53)*.125+(vane-.48)*.125+(sheet-.39)*.034;
        float opacity=sampleDepth.y*(.46+.54*zoomDetail)*(1.-smoothstep(242.,318.,p.y));
        result.rgb+=vec3(1.,.85,.77)*shadow*opacity;
    }
    return result;
}
