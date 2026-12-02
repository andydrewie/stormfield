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
float okLine(float offset,float halfWidth,float footprint) {
    float px=max(footprint,.00015);
    return clamp((halfWidth+.5*px-abs(offset))/px,0.,1.)*min(1.,2.*halfWidth/px);
}
float okPaintNoise(vec3 uv){
    vec3 filterWidth=fwidth(uv);
    return mix(n3(uv),.5,smoothstep(.48,1.8,max(filterWidth.x,max(filterWidth.y,filterWidth.z))));
}
// In a fielded panel the ogee, small bead and raised centre meet at a mitre.
float okDoorProfile(float d) {
    return .0027*smoothstep(0.,.004,d)-.0115*smoothstep(.006,.016,d)
          +.0033*smoothstep(.016,.019,d)-.0090*smoothstep(.020,.024,d)
          +.0116*smoothstep(.025,.048,d);
}
float okPanelEdge(vec2 p,out vec2 inward) {
    bool upper=p.y>1.25;
    vec2 c=vec2(p.x<.60?.406:.794,upper?1.802:.827);
    vec2 hw=vec2(.152,upper?.384:.283);
    vec2 delta=p-c,edge=hw-abs(delta);
    inward=edge.x<edge.y?vec2(-sign(delta.x),0.):vec2(0.,-sign(delta.y));
    return min(edge.x,edge.y);
}
void okJoinery(vec3 ro,vec3 rd,vec3 invRay,inout float depth,inout float id,inout vec3 normal) {
    const float front=-1.874;
    vec2 wallPoint=ro.xy+rd.xy*((-1.82-ro.z)*invRay.z);
    if(abs(wallPoint.x-.60)<.71 && wallPoint.y<2.58){
        // Frame the assembly with a rebated jamb, side casings, head and drip cap.
        float side=wallPoint.x>.60?1.:-1.;
        float x=.60+side*.502;
        okBox(ro,invRay,vec3(x,1.295,-1.866),vec3(.045,1.019,.048),10.,depth,id,normal);
        okBox(ro,invRay,vec3(x+side*.012,1.30,-1.806),vec3(.035,1.030,.018),10.,depth,id,normal);
        okBox(ro,invRay,vec3(x+side*.043,1.30,-1.807),vec3(.006,1.030,.022),10.,depth,id,normal);
        okBox(ro,invRay,vec3(.60,2.357,-1.811),vec3(.556,.044,.024),10.,depth,id,normal);
        okBox(ro,invRay,vec3(.60,2.409,-1.807),vec3(.573,.009,.033),10.,depth,id,normal);
        okBox(ro,invRay,vec3(.60,.271,-1.808),vec3(.478,.010,.106),14.,depth,id,normal);
        float baseDepth=(front-ro.z)*invRay.z;
        vec2 atDoor=ro.xy+rd.xy*baseDepth;
        if(abs(atDoor.x-.60)<.4568 && atDoor.y>.280 && atDoor.y<2.314) {
            vec2 inward;float d=okPanelEdge(atDoor,inward);
            for(int k=0;k<2;k++) {
                baseDepth=(front+okDoorProfile(d)-ro.z)*invRay.z;
                atDoor=ro.xy+rd.xy*baseDepth;
                d=okPanelEdge(atDoor,inward);
            }
            if(baseDepth<depth) {
                depth=baseDepth;id=9.;
                float delta=clamp(.65*max(fwidth(atDoor.x),fwidth(atDoor.y)),.0005,.005);
                float slope=(okDoorProfile(d+delta)-okDoorProfile(d-delta))/(2.*delta);
                normal=normalize(vec3(-inward*slope,1.));
            }
        }
        // The escutcheon, collar, spindle and hand-polished knob are separate castings.
        const vec2 lock=vec2(.212,1.240);
        if(abs(atDoor.x-lock.x)<.13 && abs(atDoor.y-lock.y)<.20){
            okBox(ro,invRay,vec3(lock+vec2(0.,-.030),front+.0038),vec3(.020,.062,.0042),11.,depth,id,normal);
            okEllipsoid(ro,rd,vec3(lock+vec2(0.,.031),front+.0035),vec3(.020,.020,.005),11.,depth,id,normal);
            okEllipsoid(ro,rd,vec3(lock+vec2(0.,-.092),front+.0035),vec3(.020,.019,.005),11.,depth,id,normal);
            okEllipsoid(ro,rd,vec3(lock,front+.009),vec3(.027,.027,.0095),12.,depth,id,normal);
            okEllipsoid(ro,rd,vec3(lock,front+.026),vec3(.013,.013,.025),12.,depth,id,normal);
            okEllipsoid(ro,rd,vec3(lock,front+.057),vec3(.0295,.0285,.023),12.,depth,id,normal);
        }
        float hingeY=atDoor.y>1.31?2.047:.594;
        okEllipsoid(ro,rd,vec3(1.061,hingeY,front+.006),vec3(.0055,.047,.0065),12.,depth,id,normal);
    }
    float wx=wallPoint.x<-.35?-1.54:2.79;
    if(abs(wallPoint.x-wx)<.82 && abs(wallPoint.y-1.55)<.81) {
        float side=wallPoint.x>wx?1.:-1.;
        // The glass sits behind a real sash and putty line. A window sill
        // projects beyond its side casings so the lower reveal catches the sky.
        okBox(ro,invRay,vec3(wx,1.55,-1.922),vec3(.644,.628,.030),16.,depth,id,normal);
        okBox(ro,invRay,vec3(wx+side*.607,1.55,-1.852),vec3(.029,.611,.042),10.,depth,id,normal);
        float sashY=wallPoint.y>1.55?2.14:.955;
        okBox(ro,invRay,vec3(wx,sashY,-1.850),vec3(.622,.030,.040),10.,depth,id,normal);
        okBox(ro,invRay,vec3(wx,1.55,-1.870),vec3(.010,.593,.018),17.,depth,id,normal);
        okBox(ro,invRay,vec3(wx,1.531,-1.857),vec3(.603,.014,.022),17.,depth,id,normal);
        okBox(ro,invRay,vec3(wx+side*.663,1.55,-1.802),vec3(.039,.625,.021),10.,depth,id,normal);
        okBox(ro,invRay,vec3(wx,2.204,-1.801),vec3(.700,.036,.022),10.,depth,id,normal);
        okBox(ro,invRay,vec3(wx,.906,-1.795),vec3(.717,.025,.064),10.,depth,id,normal);
        okBox(ro,invRay,vec3(wx,.853,-1.800),vec3(.648,.028,.019),10.,depth,id,normal);
    }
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
    if(rd.z<-.01) {
        vec2 atWall=ro.xy+rd.xy*((-1.82-ro.z)*invRay.z);
        bool doorOpening=abs(atWall.x-.60)<.465 && atWall.y>.261 && atWall.y<2.320;
        float wx=atWall.x<-.35?-1.54:2.79;
        bool windowOpening=abs(atWall.x-wx)<.625 && abs(atWall.y-1.55)<.609;
        if(!doorOpening && !windowOpening)okBox(ro,invRay,vec3(0.,1.61,-1.97),vec3(4.46,1.55,.15),4.,depth,id,nor);
        else if(doorOpening)okBox(ro,invRay,vec3(.60,1.30,-1.942),vec3(.493,1.056,.025),15.,depth,id,nor);
        okJoinery(ro,rd,invRay,depth,id,nor);
    }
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
            float board=id==1.?.139:.107;
            float across=abs(nor.y)>.5?p.z:p.y;
            float course=(across+.011)/board;
            float index=floor(course),v=fract(course),foot=max(fwidth(across),.00035);
            float jointDistance=min(v,1.-v)*board;
            float joint=okLine(jointDistance,id==1.?.0016:.0011,foot);
            vec3 chosen=okSeed(vec2(index,15.7));
            float lumber=.40*chosen.y+.60*n3(vec3(index,4.3,2.1));
            float endOffset=p.x/2.23+chosen.z;
            vec2 knot=vec2((fract(endOffset+.23)-.5)*2.23,(v-.23-.52*chosen.x)*board);
            float radius=length(knot*vec2(17.,69.));
            float knotMask=exp(-.5*radius*radius);
            float broad=n3(vec3(p.x*1.43,across*6.9,8.13));
            float bent=across+.008*broad+.007*knotMask*sin(radius*2.9)+.004*sin(.9*p.x+index);
            float fiber=okPaintNoise(vec3(p.x*4.7,bent*127.,3.+chosen.z));
            float pores=okPaintNoise(vec3(p.x*26.3,bent*347.+fiber*4.,3.96));
            float late=okPaintNoise(vec3(p.x*1.36,bent*51.+broad*5.,7.16));
            float grainTone=.29*lumber+.22*broad+.24*late+.17*fiber+.08*pores;
            color=id==1.?mix(vec3(.139,.123,.110),vec3(.329,.289,.242),grainTone):
                          mix(vec3(.152,.179,.192),vec3(.262,.275,.270),grainTone);
            color*=1.-.24*joint-.105*knotMask-.101*smoothstep(.51,.81,pores)*smoothstep(.46,.72,late);
            float butt=abs(fract(endOffset)-.5)*2.23;
            color*=1.-.20*okLine(butt,id==1.?.00165:.0011,max(fwidth(p.x),.00045));
            if(id==1.) {
                // Battered edges and oxidized nail heads straddle each supporting joist.
                float wear=exp(-jointDistance*192.)*(.32+.68*fiber);
                color=mix(color,vec3(.395,.336,.268),wear*.22);
                vec2 nail=vec2((fract(p.x/.456+chosen.x*.027)-.5)*.456,
                               (abs(v-.5)-.285)*board);
                float iron=okLine(length(nail),.0025,max(foot,fwidth(p.x)));
                color=mix(color,vec3(.111,.111,.102),iron*.67);
            }
        } else if(id==4.) {
            float twist=n3(vec3(p.x*.81,p.y*2.21,1.9));
            float height=p.y+.0029*(twist-.5)+.0013*(warp-.5);
            float course=floor((height-.05)/.143),clap=fract((height-.05)/.143);
            float boardTone=n3(vec3(course,5.13,7.8));
            float wood=okPaintNoise(vec3(p.x*2.03,p.y*35.+3.2*twist,8.1));
            float pigment=okPaintNoise(vec3(p.xy*25.3,13.6));
            float feet=smoothstep(.27,.81,p.y);
            float chalk=.20*boardTone+.31*twist+.30*wood+.19*pigment;
            color=mix(vec3(.286,.298,.273),vec3(.423,.422,.371),chalk)*(.95+.05*feet);
            float underlap=okLine((clap-.017)*.143,.0024,max(fwidth(height),.0004));
            color*=1.-.071*underlap-.035*exp(-clap*16.);
            float weather=okPaintNoise(vec3(p.x*87.,p.y*25.,9.28));
            float dust=okPaintNoise(vec3(p.xy*176.,2.48));
            color*=.97+.044*weather+.023*dust;
            float trimDistance=abs(p.x-.60)-.556;
            float alongTrim=smoothstep(.245,.335,p.y)*(1.-smoothstep(2.38,2.45,p.y));
            color*=1.-.165*exp(-max(0.,trimDistance)*28.)*alongTrim;
            nor=normalize(vec3(0.,.042-.14*underlap,1.));
            float wx=p.x<-.35?-1.54:2.79;
            float sillWidth=abs(p.x-wx);
            float underSill=exp(-max(.0,.86-p.y)*19.)*step(p.y,.87)*(1.-smoothstep(.65,.72,sillWidth));
            float runoff=exp(-okSquare((sillWidth-.596)/.039))*smoothstep(.47,.85,p.y)*step(p.y,.86);
            color*=1.-.15*underSill-.071*runoff*(.49+.51*wood);
        } else if(id==16.) {
            float wx=p.x<-.35?-1.54:2.79;
            vec2 w=p.xy-vec2(wx,1.55);
            vec2 paneID=step(vec2(0.),w);
            vec2 distortion=vec2(n3(vec3(w*4.3,6.2)),n3(vec3(w*5.1,15.36)))-.50;
            vec3 refl=reflect(rd,normalize(vec3(.023*distortion+.004*(paneID-.5),1.)));
            vec3 gate=p+refl*((3.22-p.z)/max(.04,refl.z));
            float sky=smoothstep(-.035,.023,refl.y-.009*n3(vec3(refl.x*157.,5.8,6.7)));
            float thunderhead=fb(vec3(refl.x*2.8,refl.y*7.4-t*.005,5.87));
            vec3 reflected=mix(vec3(.146,.159,.156),mix(vec3(.209,.250,.319),vec3(.317,.351,.399),thunderhead),sky);
            float porchColumn=min(min(abs(gate.x-1.88),abs(gate.x+2.04)),abs(abs(gate.x)-4.31));
            float frameReflection=1.-smoothstep(.066,.109,porchColumn);
            float ceiling=smoothstep(2.89,3.10,gate.y)*(1.-smoothstep(4.3,4.7,abs(gate.x)));
            reflected=mix(reflected,vec3(.141,.153,.157),max(frameReflection,ceiling)*.79);
            vec3 mirrorLamp=normalize(bulb-p);
            reflected+=vec3(.42,.255,.103)*exp(-max(0.,1.-dot(refl,mirrorLamp))*6200.);
            // Sheer curtains are further inside. Their parallax is independent of the exterior reflection.
            vec2 inside=w+.19*rd.xy/max(.05,-rd.z);
            float clothEdge=.333+.021*sin(inside.y*4.7)+.010*sin(inside.y*13.2+2.);
            float curtain=smoothstep(clothEdge-.009,clothEdge+.002,abs(inside.x));
            float pleat=n3(vec3(inside.x*26.+1.7*sin(inside.y*2.4),inside.y*1.4,4.55));
            float weave=okPaintNoise(vec3(inside*vec2(199.,126.),11.58));
            vec3 room=mix(vec3(.047,.063,.076),vec3(.309,.251,.178)*(.64+.46*pleat+.09*weave),curtain);
            float fresnel=.30+.21*pow(1.-abs(rd.z),2.);
            float dust=.025*okPaintNoise(vec3(w*124.,19.1));
            color=mix(room,reflected,fresnel+.096*(1.-curtain))+dust;
            vec2 distanceToSash=vec2(.60,.60)-abs(w);
            color*=1.-.15*exp(-max(0.,min(distanceToSash.x,distanceToSash.y))*72.);
        } else if(id==17.) {
            color=mix(vec3(.191,.211,.201),vec3(.290,.291,.253),.20+.41*grain+.23*warp);
        } else if(id==9.) {
            vec2 inward;float d=okPanelEdge(p.xy,inward);
            float acrossDoor=abs(p.x-.60);
            bool rail=acrossDoor<.347 && (p.y<.544 || p.y>2.186 || (p.y>1.110 && p.y<1.418));
            vec2 along=rail?p.xy:p.yx;
            float piece=rail?(p.y<.544?2.:p.y>2.186?6.:4.):
                        (acrossDoor>.346?7.:acrossDoor<.042?3.:p.y>1.25?8.:10.)+step(.60,p.x);
            float plank=n3(vec3(piece,11.28,8.61));
            float broad=n3(vec3(along*.94+vec2(.39*plank,.88*plank),11.3));
            float porePath=along.y+.0038*broad+.004*n3(vec3(along.xy*4.31,piece));
            float latewood=okPaintNoise(vec3(along.x*4.1,porePath*79.+3.1*broad,16.+.75*plank));
            float pores=okPaintNoise(vec3(along.x*25.,porePath*214.+3.*latewood,4.15));
            float fleck=okPaintNoise(vec3(p.xy*184.,plank));
            float chalk=.27*plank+.29*broad+.31*latewood+.13*pores;
            color=mix(vec3(.137,.209,.201),vec3(.329,.362,.294),chalk);
            // Exposed moulding rims and the lock stile are polished where hands touch them.
            float raised=exp(-okSquare((d-.006)/.0029))+.50*exp(-okSquare((d-.048)/.004));
            float handled=exp(-dot((p.xy-vec2(.214,1.244))*vec2(13.,9.),(p.xy-vec2(.214,1.244))*vec2(13.,9.)));
            float lower=smoothstep(.33,.95,1.16-p.y);
            float flakeNoise=.47*okPaintNoise(vec3(along*vec2(29.,105.),plank+3.1))+.31*pores+.22*fleck;
            float wear=smoothstep(.52,.65,flakeNoise)*(.43*raised+.54*handled+.16*lower);
            color=mix(color,vec3(.406,.343,.257),clamp(wear,0.,.9));
            float scuff=okPaintNoise(vec3(along.x*11.,porePath*208.+pores*1.7,4.3));
            color*=1.-.10*smoothstep(.62,.80,scuff)*(.57+.43*broad);
            vec2 gritCell=p.xy*vec2(37.,29.);
            vec3 gritSeed=okSeed(floor(gritCell));
            vec2 scratch=fract(gritCell)-vec2(.30+.4*gritSeed.x,.5);
            float slash=okLine((scratch.x-.49*scratch.y)/37.,.0006,fwidth(p.x))
                       *exp(-okSquare(scratch.y*4.7))*smoothstep(.53,.88,gritSeed.z);
            color=mix(color,vec3(.484,.403,.295),slash*(.55*handled+.16*lower));
            float mouldShadow=.15*exp(-okSquare((d-.021)/.0055))+.041*exp(-okSquare((d-.038)/.015));
            float edgeDoor=min(.457-abs(p.x-.60),min(p.y-.28,2.314-p.y));
            color*=1.-mouldShadow-.11*exp(-max(0.,edgeDoor)*83.);
            float joint=okLine(abs(p.x-.60)-.347,.00072,fwidth(p.x));
            color*=1.-.13*joint*(1.-smoothstep(-.018,.002,d));
        } else if(id==10. || id==14.) {
            float nearWindow=p.x<-.35?-1.54:2.79;
            bool upright=(abs(p.x-.60)<.60 && abs(p.x-.60)>.470 && p.y<2.327) ||
                         (abs(p.x-nearWindow)>.62 && abs(p.x-nearWindow)<.71 && abs(p.y-1.55)<.61);
            vec2 woodUV=upright?p.yx:p.xy;
            float fiber=okPaintNoise(vec3(woodUV*vec2(2.6,57.)+vec2(0.,warp*3.),1.7));
            float stipple=okPaintNoise(vec3(p.xy*113.,1.2));
            color=mix(vec3(.328,.306,.254),vec3(.449,.420,.345),.38*warp+.42*fiber+.20*stipple);
            float worn=smoothstep(.62,.79,fiber*.58+stipple*.42);
            color=mix(color,vec3(.309,.276,.205),.20*worn*(.45+.55*(1.-smoothstep(.4,1.75,p.y))));
            if(id==10.) {
                // Shallow routed stock, with a rounded outer bead and sloping quirk.
                // Smooth each return through a few millimetres of paint roundover.
                if(nor.z>.8) {
                    bool casing=abs(p.x-.60)<.59 && p.y<2.43;
                    float center=casing?.60:nearWindow;
                    float xEdge=abs(p.x-center)-(casing?.457:.580);
                    float topEdge=p.y-(casing?2.314:2.109);
                    float lowEdge=casing?-5.:.988-p.y;
                    float s=max(xEdge,max(topEdge,lowEdge));
                    vec2 across=xEdge==s?vec2(sign(p.x-center),0.):vec2(0.,topEdge==s?1.:-1.);
                    float bead=(s-(casing?.061:.071))/.0052;
                    float slope=-.88*bead*exp(-bead*bead)+.14*exp(-okSquare((s-.029)/.011));
                    nor=normalize(vec3(-slope*across,1.));
                    color*=1.-.038*exp(-okSquare((s-(casing?.071:.081))/.0047));
                } else if(nor.z==0.) nor=normalize(.73*nor+vec3(0.,0.,.46));
            } else color*=vec3(.80,.74,.68);
        } else if(id==11. || id==12.) {
            vec3 r=reflect(rd,nor);
            float sky=smoothstep(-.27,.35,r.y);
            float buff=okPaintNoise(vec3(p*476.));
            float bronze=.73+.24*buff;
            color=mix(vec3(.164,.118,.076),vec3(.489,.380,.222),sky)*bronze;
            vec3 shine=normalize(bulb-p);
            float reflectBulb=max(0.,dot(r,shine));
            color+=vec3(.52,.411,.256)*pow(reflectBulb,19.)+vec3(.25,.20,.13)*pow(reflectBulb,95.);
            color+=vec3(.084,.095,.109)*pow(max(0.,dot(r,normalize(vec3(-.4,.22,1.)))),5.);
            if(id==11.) {
                vec2 u=p.xy-vec2(.212,1.240);
                color=mix(color,vec3(.243,.188,.121)*(.77+.25*buff),.56);
                float px=max(fwidth(p.x),fwidth(p.y));
                float screw=min(length(u-vec2(0.,.036)),length(u-vec2(0.,-.092)));
                float screwHead=1.-smoothstep(.0029,.0039+px,screw);
                float slot=okLine(u.x-.29*(u.y-(u.y>0.?.036:-.092)),.00052,px);
                color=mix(color,vec3(.362,.289,.183)*(1.-.71*slot),screwHead);
                float keyRound=length(u-vec2(0.,-.052));
                float slotShape=min(keyRound-.0038,max(abs(u.x)-.0017,abs(u.y+.059)-.0057));
                color*=.26+.74*smoothstep(-px*.4,px*.6,slotShape);
            }
        } else if(id==15.) {
            color=vec3(.102,.108,.090);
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
        if(id<7.5 || id>8.5) {
            vec3 toLight=bulb-p;float ds=max(.026,dot(toLight,toLight));
            float diffuse=.13+.87*max(0.,dot(normalize(toLight),nor));
            vec3 warm=vec3(.467,.237,.077)*diffuse/(.31+ds*.75);
            float exposure=.73+.14*max(0.,nor.y)+.08*max(0.,nor.z);
            if(id==4. || id>8.5) {
                vec3 skyDir=normalize(vec3(-.61,.52,.84));
                float sideLight=dot(nor,skyDir);
                float occlusion=.96-.17*exp(-max(.0,p.y-.27)*2.9)-.069*smoothstep(2.44,3.13,p.y);
                if(id==9.) occlusion*=1.-.12*exp(-max(.0,2.315-p.y)*21.);
                vec3 indirect=vec3(.084,.112,.147)*(.40+.60*max(0.,sideLight));
                float lambert=max(0.,dot(nor,normalize(toLight)));
                float reflectedLight=pow(max(0.,dot(reflect(rd,nor),normalize(toLight))),15.);
                vec3 tungsten=vec3(1.,.654,.362)*(2.15/(2.3+ds))*(.23+.77*lambert);
                float jambSky=smoothstep(-2.8,2.1,p.x)+.18*sin(.8*p.x+.4*p.y);
                indirect+=vec3(.031,.023,.011)*(1.-jambSky);
                color=color*(.58+.33*max(0.,sideLight))*occlusion+indirect*.24+
                      tungsten*(color+vec3(.079))*(.96+.04*sin(t*1.61));
                if(id==9.)color+=vec3(.035,.026,.015)*reflectedLight;
                if(id==9.) {
                    vec2 uv=p.xy-vec2(.212,1.240);
                    vec2 shift=.068*normalize(toLight).xy;
                    float shadow=exp(-dot((uv+shift)*vec2(25.,25.),(uv+shift)*vec2(25.,25.)));
                    color*=1.-.28*shadow;
                }
            } else color=color*exposure+warm*(.44+color);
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
