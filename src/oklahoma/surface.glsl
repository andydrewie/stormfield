float okSquare(float x){return x*x;}
float okFlash(float t) {
    float phase=mod(t+14.8,19.4);
    return .92*exp(-okSquare((phase-18.05)/.38))+.40*exp(-okSquare((phase-18.92)/.28));
}
vec3 okSeed(vec2 cell){
    vec3 h=fract(cell.xyx*vec3(.1031,.1030,.0973));
    h+=dot(h,h.yxz+33.33);
    return fract((h.xxy+h.yzz)*h.zyx);
}
vec4 okWheat(vec3 ro,vec3 rd,float t,float distanceToField) {
    vec4 rowColor=vec4(0.);
    if(distanceToField>100. || rd.y>=-.012) return rowColor;
    bool alongZ=abs(rd.z)>abs(rd.x);
    float axis=alongZ?rd.z:rd.x,across=alongZ?rd.x:rd.z;
    float origin=alongZ?ro.z:ro.x,side=alongZ?ro.x:ro.z;
    float start=(.47-ro.y)/rd.y;
    const float stride=.34;
    float first=floor((origin+axis*start)/stride);
    float footprint=max(.002,fwidth((side+across*distanceToField)));
    for(int j=0;j<13;j++){
        float bed=first+sign(axis)*float(j);
        float bedPos=(bed+.32+.36*fract(bed*.381966))*stride;
        float d=(bedPos-origin)/axis;
        vec3 hit=ro+rd*d;
        float edge=max(abs(hit.x)*.89,hit.z)+1.5*sin(hit.x*.15);
        if(edge<6.8 || hit.y<-.35 || hit.y>.485) continue;
        float y=hit.y+.51;
        float wave=sin(hit.x*.30+hit.z*.143-t*1.70+1.55*sin(hit.z*.09+hit.x*.064-t*.36));
        float surge=smoothstep(-.78,.88,wave+.31*sin(hit.x*.71+hit.z*.32-t*2.6));
        float drift=(alongZ?1.0:.18)*(.066+.24*surge)*y*y;
        float transverse=side+across*d;
        float row=floor((transverse-drift)/.102);
        vec3 plant=okSeed(vec2(bed,row));
        float height=.675+.242*plant.y-.078*surge+.032*sin(bed*.38);
        float tip=height-y;
        if(tip<-.022 || y<.08) continue;
        float stemX=(row+.16+.69*plant.x)*.102+drift+(plant.z-.5)*.051*y*y;
        float off=transverse-stemX;
        float ear=clamp(1.-abs(tip-.050)/.060,0.,1.);
        float radius=.0029+.012*sqrt(ear);
        float alpha=clamp((radius+.5*footprint-abs(off))/footprint,0.,1.)*min(1.,2.*radius/footprint);
        alpha*=smoothstep(-.022,.002,tip)*smoothstep(6.8,7.7,edge)*.91;
        float leaf=clamp(1.-abs(tip-.224)/.084,0.,1.);
        float blade=clamp((.004+.009*leaf+.5*footprint-abs(off-.51*(.26-tip)))/footprint,0.,1.);
        alpha=max(alpha,.58*blade*leaf);
        vec3 stalk=mix(vec3(.124,.161,.153),vec3(.284,.271,.182),plant.z*.87+surge*.13);
        vec3 head=mix(vec3(.242,.247,.201),vec3(.438,.391,.265),plant.z*.72+surge*.28);
        vec3 color=mix(stalk,head,smoothstep(.08,.45,ear))*(.88+.13*surge+.07*plant.x);
        rowColor+=vec4(color,1.)*alpha*(1.-rowColor.a);
    }
    return rowColor*(1.-smoothstep(56.,100.,distanceToField));
}
vec3 land(vec3 ro,vec3 rd,float t,vec3 skyColor) {
    float d=(-.51-ro.y)/min(-.0001,rd.y);
    vec2 p=ro.xz+rd.xz*d;
    vec2 farm=ro.xz+rd.xz*((.30-ro.y)/min(-.0001,rd.y));
    float field=smoothstep(6.8,7.7,max(abs(farm.x)*.89,farm.y)+1.5*sin(farm.x*.15));
    vec2 q=mix(p,farm,field);
    float patchTone=n3(vec3(q*.052,4.8));
    float clump=n3(vec3(q*.85,7.76));
    float broad=sin(q.x*.19+q.y*.128-t*1.65+1.8*sin(q.y*.09+q.x*.061-t*.32));
    float ripple=smoothstep(-.89,.95,broad+.32*sin(q.x*.57+q.y*.207-t*2.65));
    float detail=n3(vec3(q.x*.87+q.y*.116,q.y*3.41+q.x*.21,2.17));
    float phase=(q.x+.096*q.y)*11.+2.7*(patchTone-.5)+.55*ripple;
    float rows=cos(phase)*exp(-min(9.,.68*fwidth(phase)));
    vec3 crop=mix(vec3(.137,.175,.166),vec3(.359,.331,.212),
                 clamp(.23+.28*patchTone+.19*clump+.26*ripple+.18*detail+.055*rows,0.,1.));
    float lane=1.-smoothstep(.63,1.65,abs(q.x-.36-.10*q.y)+.66*(clump-.5));
    vec3 lawn=mix(vec3(.132,.163,.146),vec3(.223,.220,.166),.46*patchTone+.38*clump+.16*detail);
    lawn=mix(lawn,vec3(.216,.201,.17)*(.83+.27*clump),lane*(1.-smoothstep(7.,17.,q.y)));
    vec3 ground=mix(lawn,crop,field);
    float rainShade=fb(vec3(q*.005-vec2(.026*t,.003*t),18.2));
    vec4 ears=okWheat(ro,rd,t,distance(ro.xz,farm));
    ground=ground*(1.-ears.a)+ears.rgb;
    ground*=.85+.23*rainShade;
    ground+=okFlash(t)*vec3(.065,.077,.109)*(.38+.62*field);
    return mix(ground,vec3(.232,.267,.312),.74*(1.-exp(-d*.004)));
}

// The porch is in metres. Keep the closest hit so the rafters, rails and lamp
// occlude one another when the observer looks to the side or walks their view around.
void okBox(vec3 ro,vec3 invRay,vec3 center,vec3 halfSize,float material,
           inout float depth,inout float id,inout vec3 normal) {
    vec3 da=(center-halfSize-ro)*invRay, db=(center+halfSize-ro)*invRay;
    vec3 nearSide=min(da,db), farSide=max(da,db);
    float d=max(nearSide.x,max(nearSide.y,nearSide.z));
    if(d<.006 || d>depth || d>min(farSide.x,min(farSide.y,farSide.z))) return;
    depth=d;id=material;
    normal=-sign(invRay)*(d==nearSide.x?vec3(1,0,0):d==nearSide.y?vec3(0,1,0):vec3(0,0,1));
}
void okEllipsoid(vec3 ro,vec3 rd,vec3 center,vec3 size,float material,
                 inout float depth,inout float id,inout vec3 normal) {
    vec3 a=(ro-center)/size,b=rd/size;
    float bb=dot(b,b),ab=dot(a,b),disc=ab*ab-bb*(dot(a,a)-1.);
    if(disc<=0.) return;
    float d=(-ab-sqrt(disc))/bb;
    if(d<.006 || d>depth) return;
    depth=d;id=material;normal=normalize((ro+rd*d-center)/(size*size));
}
float okLine(float dist,float width,float px) {
    return 1.-smoothstep(width-.5*px,width+.5*px,abs(dist));
}
vec4 skyline(vec3 ro,vec3 rd,float t) {
    float depth=10000.,id=0.;vec3 nor=vec3(0.);
    vec3 invRay=sign(rd+vec3(1.e-9))/max(abs(rd),vec3(1.e-6));
    vec4 back=vec4(0.);
    if(abs(rd.y)<.034) {
        vec2 dir=normalize(rd.xz);
        float woodland=fb(vec3(dir*9.7,20.5));
        float crown=n3(vec3(dir*153.,3.8));
        float twig=n3(vec3(dir*677.,13.8));
        float h=.001+smoothstep(.33,.63,woodland)*(.0021+.0063*crown+.0021*twig);
        float px=max(fwidth(rd.y),.00019);
        float a=(1.-smoothstep(h-px,h+px,rd.y))*smoothstep(-.005,-.001,rd.y);
        back=vec4((vec3(.114,.141,.166)+.021*crown)*a,a);
    }
    vec3 deck=vec3(0.,.12,.64);
    okBox(ro,invRay,deck,vec3(4.38,.14,2.69),1.,depth,id,nor);
    okBox(ro,invRay,vec3(0.,3.21,.62),vec3(4.57,.105,2.88),2.,depth,id,nor);
    okBox(ro,invRay,vec3(0.,3.00,3.22),vec3(4.48,.115,.105),3.2,depth,id,nor);
    okBox(ro,invRay,vec3(0.,1.61,-1.97),vec3(4.46,1.55,.15),4.,depth,id,nor);
    // Outer columns and simple Craftsman square capitals.
    if(rd.z>.02) {
        float atFront=ro.x+rd.x*((3.22-ro.z)*invRay.z);
        float column=atFront<-.03 ? (atFront< -3.15 ? -4.31:-2.04) : (atFront>3.12 ? 4.31:1.88);
        okBox(ro,invRay,vec3(column,1.61,3.22),vec3(.079,1.37,.079),3.,depth,id,nor);
        okBox(ro,invRay,vec3(column,2.84,3.22),vec3(.116,.048,.116),3.,depth,id,nor);
        okBox(ro,invRay,vec3(column,.424,3.22),vec3(.100,.174,.100),3.,depth,id,nor);
        for(int side=0;side<2;side++){
            float cx=side==0?-2.57:2.55;
            okBox(ro,invRay,vec3(cx,1.145,3.22),vec3(1.77,.043,.064),5.,depth,id,nor);
            okBox(ro,invRay,vec3(cx,.475,3.22),vec3(1.77,.032,.044),5.,depth,id,nor);
        }
        float rung=floor(atFront/.228+.5)*.228;
        if(abs(rung)>.8 && abs(rung)<4.34)
            okBox(ro,invRay,vec3(rung,.81,3.22),vec3(.021,.31,.021),3.,depth,id,nor);
        for(int stepIndex=0;stepIndex<3;stepIndex++){
            float j=float(stepIndex);
            okBox(ro,invRay,vec3(0.,.08-.185*j,3.52+j*.285),vec3(.84,.035,.155),1.,depth,id,nor);
        }
    }
    if(abs(rd.x)>.18) {
        float x=sign(rd.x)*4.31;
        okBox(ro,invRay,vec3(x,1.145,.66),vec3(.057,.043,2.56),5.,depth,id,nor);
        okBox(ro,invRay,vec3(x,.475,.66),vec3(.043,.032,2.56),5.,depth,id,nor);
        float rung=floor((ro.z+rd.z*((x-ro.x)*invRay.x))/.228+.5)*.228;
        if(rung>-1.9 && rung<3.2)
            okBox(ro,invRay,vec3(x,.81,rung),vec3(.021,.31,.021),3.,depth,id,nor);
    }
    // A short jointed pendant hangs under the eave. Its cast pool moves over the painted timber.
    vec3 hook=vec3(.71,3.105,2.19);
    vec2 sway=vec2(.097*sin(t*1.61+.48*sin(t*.35))+.023*sin(t*.74),.049*sin(t*1.43+.7));
    vec3 bulb=hook+vec3(sway.x,-.54+.6*dot(sway,sway),sway.y);
    vec3 mid=bulb+vec3(0.,.112,0.);
    if(rd.y>.07 && rd.z>.36 && rd.x>-.15) {
        vec3 axis=normalize(mid-hook);
        vec3 delta=ro-hook;vec3 u=rd-axis*dot(rd,axis),v=delta-axis*dot(delta,axis);
        float along=clamp(-dot(u,v)/max(.00001,dot(u,u)),0.,depth);
        vec3 toAxis=ro+rd*along-hook;float progress=dot(toAxis,axis);
        if(progress>0. && progress<length(mid-hook) && length(toAxis-axis*progress)<.0075) {
            depth=along;id=6.;nor=normalize(toAxis-axis*progress+vec3(.0001));
        }
        okEllipsoid(ro,rd,bulb+vec3(0,.084,0),vec3(.032,.054,.032),6.,depth,id,nor);
        okEllipsoid(ro,rd,bulb+vec3(0,.062,0),vec3(.109,.026,.109),7.,depth,id,nor);
        okEllipsoid(ro,rd,bulb+vec3(0,.030,0),vec3(.021,.037,.021),8.,depth,id,nor);
        okEllipsoid(ro,rd,bulb,vec3(.042,.052,.042),8.,depth,id,nor);
    }
    float flash=okFlash(t);
    if(id>.5){
        vec3 p=ro+rd*depth;
        vec2 uv=abs(nor.z)>.5?p.xy:abs(nor.x)>.5?p.zy:p.xz;
        vec3 color=vec3(.20,.228,.248);
        float warp=n3(vec3(uv*.8,2.2));
        float grain=n3(vec3(uv*vec2(32.,1.6)+.85*warp,7.6));
        float seams=0.,edge=0.;
        if(id==1. || id==2.) {
            float board=id==1.? .139:.107;
            float line=(fract((p.z+.011)/board)-.5)*board;
            seams=okLine(line,id==1.?.003:.0017,max(fwidth(p.z),.0007));
            float tree=n3(vec3(p.x*1.8,p.z*30.+warp*2.4,6.4));
            float plank=n3(vec3(floor((p.z+.011)/board),4.3,2.1));
            color=id==1.?mix(vec3(.153,.132,.121),vec3(.252,.209,.167),plank*.42+tree*.58):
                         mix(vec3(.160,.192,.210),vec3(.228,.243,.251),plank*.48+tree*.52);
            color*=1.-seams*.58;
            float pores=n3(vec3(p.x*3.2,p.z*114.+6.*tree,15.2));
            float woodRing=sin(p.z*179.+9.3*n3(vec3(p.x*.54,p.z*4.9,3.3))+tree*1.8);
            color*=.98+.072*(pores-.5)+.042*woodRing;
            if(id==2.) {
                float gap=abs(fract(.5+p.x/1.38+floor(p.z/board)*.412)-.5)*1.38;
                color*=1.-.28*okLine(gap,.0018,max(fwidth(p.x),.0008));
            }
            if(id==1.) {
                float split=abs(fract(p.x/2.35+plank)-.5);
                color*=1.-.30*okLine(split,.0018,max(fwidth(p.x)/2.35,.001));
            }
        } else if(id==4.) {
            float clap=fract((p.y-.05)/.158);
            color=mix(vec3(.191,.219,.220),vec3(.294,.306,.268),.28+clap*.40+.22*grain);
            color*=.65+.35*smoothstep(.002,.12,clap);
            float door=abs(p.x-.60);
            if(door<.557 && p.y<2.43) {
                color=vec3(.293,.264,.205)*(.91+.15*grain);
                if(door<.473 && p.y<2.35) {
                    color=vec3(.166,.192,.171)*(.89+.15*grain);
                    vec2 panel=abs(vec2(abs(p.x-.60)-.205,p.y-1.33));
                    float border=max(panel.x-.151,abs(fract((p.y-.35)/.91)-.49)*.91-.353);
                    if(border<.018)color*=.81+.26*smoothstep(-.025,.018,border);
                    if(length((p.xy-vec2(.235,1.19))*vec2(1.,.92))<.034)color=vec3(.397,.329,.191);
                }
            }
            float wx=p.x<-.35?-1.54:2.79;
            vec2 windowPos=p.xy-vec2(wx,1.55),bounds=abs(windowPos);
            if(bounds.x<.69 && bounds.y<.65) {
                color=vec3(.330,.321,.270)*(.87+.13*grain);
                if(bounds.x<.615 && bounds.y<.57) {
                    float curtain=.4+.4*sin(38.*windowPos.x+1.4*warp);
                    color=mix(vec3(.082,.115,.157),vec3(.344,.277,.182),(.20+.42*curtain)*smoothstep(.15,.37,bounds.x));
                    if(bounds.x<.009 || abs(windowPos.y)<.016)color=vec3(.204,.204,.183);
                }
            }
        } else if(id==3.2) {
            float knot=length((p.xy-vec2(.38,2.978))*vec2(3.7,19.));
            float knotWarp=exp(-knot*knot)*sin(knot*10.2);
            float ridge=n3(vec3(p.x*.79,p.y*54.+4.*warp+1.54*knotWarp,9.76));
            float pores=n3(vec3(p.x*3.3,p.y*99.+5.*ridge,6.31));
            color=mix(vec3(.176,.184,.176),vec3(.285,.288,.258),.51*ridge+.33*pores+.16*warp);
            color*=1.-.20*exp(-knot*2.);
            float seam=abs(fract((p.x+.79)/2.46)-.50)*2.46;
            color*=1.-.47*okLine(seam,.0023,max(fwidth(p.x),.0009));
            vec2 nail=vec2(abs(fract((p.x+.067)/1.24)-.5)*1.24,abs(abs(p.y-3.)-.065));
            color*=1.-.44*(1.-smoothstep(.002,.006+fwidth(p.x)*.5,length(nail)));
        } else if(id<5.5) {
            color=mix(vec3(.196,.213,.218),vec3(.293,.304,.281),.26+.56*grain+.13*warp);
        } else if(id<7.5) {
            color=id<6.5?vec3(.076,.077,.069):mix(vec3(.101,.147,.144),vec3(.410,.334,.217),smoothstep(.05,.94,-nor.y));
            color*=.75+.25*max(0.,-nor.z);
        } else {
            color=mix(vec3(1.,.664,.286),vec3(1.,.929,.731),.52+.46*max(0.,-dot(rd,nor)));
        }
        if(id<7.5) {
            vec3 toLight=bulb-p;float ds=max(.026,dot(toLight,toLight));
            float diffuse=.13+.87*max(0.,dot(normalize(toLight),nor));
            vec3 warm=vec3(.467,.237,.077)*diffuse/(.31+ds*.75);
            float exposure=.73+.14*max(0.,nor.y)+.08*max(0.,nor.z);
            color=color*exposure+warm*(.44+color);
            color+=flash*vec3(.044,.062,.110)*(.33+.59*max(0.,nor.z));
        }
        back=vec4(color,1.);
    }
    vec3 eyeBulb=bulb-ro;
    float dLamp=dot(eyeBulb,rd);
    if(dLamp>.05 && dLamp<depth+.06) {
        vec3 off=eyeBulb-rd*dLamp;float ds=dot(off,off);
        float halo=.20*exp(-ds/.0075)+.046*exp(-ds/.043);
        back.rgb+=vec3(1.,.542,.201)*halo;
    }
    return back;
}
vec4 tornado(vec3 ro,vec3 rd,float t) {
    if(rd.y<-.006) return vec4(0.);
    float flash=okFlash(t);
    vec2 axis=track(t);
    vec2 ground=axis+vec2(-21.+6.*sin(t*.063),0.);
    vec2 dx=ro.xz-ground;float aa=max(.0001,dot(rd.xz,rd.xz));
    float bb=dot(dx,rd.xz),rad=337.;
    float disc=bb*bb-aa*(dot(dx,dx)-rad*rad);
    vec4 sum=vec4(0.);
    // Integrate a broad, low condensation wedge. A rotating scalloped skin
    // gives way to a dusty asymmetric skirt close to the field.
    if(disc>0. && rd.y<.49 && bb<0.) {
        float entry=max(0.,(-bb-sqrt(disc))/aa);
        float end=(-bb+sqrt(disc))/aa;
        if(rd.y>1.e-5)end=min(end,(268.-ro.y)/rd.y);
        else if(rd.y< -1.e-5)end=min(end,(-1.-ro.y)/rd.y);
        float dt=max(0.,end-entry)/30.;
        for(int j=0;j<30;j++){
            if(dt<.01 || sum.a>.98) break;
            vec3 p=ro+rd*(entry+(float(j)+.5)*dt);
            float h=clamp(p.y/237.,0.,1.);
            vec2 c=ground+vec2(25.*h+13.*sin(2.8*h),-12.*h);
            vec2 q=(p.xz-c)*vec2(.95,1.23);
            float theta=atan(q.y,q.x);
            float windward=smoothstep(-.23,.85,q.x/max(1.,length(q)));
            float width=138.+55.*pow(h,.57)+58.*h*h-16.*windward*(1.-h);
            float base=exp(-p.y*.055);
            width+=17.*base;
            float spin=theta-.43*t+3.6*h;
            vec3 pattern=vec3(4.8*cos(spin),4.8*sin(spin),p.y*.032-t*.17);
            float ribs=fb(pattern);
            float wisps=n3(vec3(q*.026-vec2(t*.027,0.),p.y*.029-t*.066));
            float cell=fb(vec3(q*.047+vec2(2.7*ribs,1.9*wisps),p.y*.063-t*.18));
            float fibre=n3(vec3(q.x*.113+q.y*.051+p.y*.036-t*.142,q.y*.079,p.y*.112-t*.31));
            float edge=length(q)-width-(ribs-.48)*73.-(wisps-.5)*25.-(cell-.49)*46.;
            edge+=9.*sin(spin*2.1+p.y*.022)*sin(p.y*.035+.7);
            float fill=(1.-smoothstep(-19.,22.,edge))*smoothstep(-2.,3.,p.y);
            fill*=smoothstep(.13,.62,cell+.17*fibre+clamp(-edge*.018,0.,.58));
            fill*=1.-smoothstep(199.+33.*ribs,266.,p.y);
            float optical=fill*(.020+.034*wisps);
            float opacity=1.-exp(-dt*optical);
            float left=clamp(.47-.47*q.x/max(1.,length(q)),0.,1.);
            float relief=smoothstep(-54.,20.,edge);
            vec3 vapor=mix(vec3(.040,.052,.078),vec3(.160,.186,.222),.21*left+.26*ribs+.33*relief+.23*cell+.11*fibre);
            vapor+=vec3(.035,.030,.016)*base*(.54+.46*wisps);
            vapor+=flash*vec3(.102,.125,.181)*(.16+.63*left*relief+.29*ribs);
            sum+=vec4(vapor,1.)*opacity*(1.-sum.a);
        }
    }
    float elev=max(0.,rd.y);
    float theta=atan(rd.x,rd.z);
    float opening=exp(-okSquare((theta+.22)/.41)-okSquare((elev-.171)/.16));
    float clouds=n3(vec3(rd*12.3+t*.014));
    float light=flash*opening*(.58+.42*clouds);
    float channel=.137+.039*sin(theta*9.1)+.014*sin(theta*24.7)+.007*sin(theta*53.2);
    float cloudPulse=flash*exp(-abs(elev-channel)/.029-okSquare((theta+.245)/.294));
    sum.rgb+=(1.-sum.a)*(vec3(.366,.393,.469)*light+vec3(.144,.169,.217)*cloudPulse*(.56+.44*clouds));
    // Slanted rain curtains cross in front of the parent circulation with slow gaps.
    vec2 sheet=vec2(theta*6.7+1.9*elev-t*.11,elev*2.1-t*.016);
    float coarse=fb(vec3(sheet,8.13));
    float ribs=n3(vec3(sheet*vec2(5.71,.64),5.2));
    float veil=smoothstep(.34,.72,coarse*.81+ribs*.19);
    float low=1.-smoothstep(.051,.258,elev+(coarse-.5)*.06);
    float nearStorm=exp(-okSquare((theta-.042)/.40));
    float trailing=fb(vec3(theta*19.+elev*3.8-t*.105,elev*3.91-.036*t,17.1));
    float wrap=smoothstep(.36,.72,trailing)*nearStorm*(.47+.53*ribs);
    float alpha=low*(veil*(.19+.27*veil)+.43*wrap)*smoothstep(-.005,.003,rd.y);
    vec3 rain=mix(vec3(.209,.255,.321),vec3(.301,.341,.411),.38*ribs+.46*light);
    return vec4(rain*alpha+sum.rgb*(1.-alpha),alpha+sum.a*(1.-alpha));
}
