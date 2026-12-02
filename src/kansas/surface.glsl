  // Surface distances in metres. The wheel tracks follow the crown of the road.
float roadX(float z) {
    return 0.16*z + 0.65*sin(z*0.044) + 0.22*sin(z*0.138);
}

float soilNoise(vec2 p, float footprint) {
    if (footprint >= 2.3) return 0.5;
    p = mat2(0.857,0.515,-0.515,0.857) * p;
    // An oblique cut through the noise volume avoids broad aligned lattice faces.
    return mix(n3(vec3(p,18.7+dot(p,vec2(.31,-.47)))),.5,smoothstep(.40,1.85,footprint));
}

float soilFootprint(vec2 dx, vec2 dy) {
    return sqrt(max(dot(dx,dx),dot(dy,dy)));
}

// In a grazing view a pixel may cross many metres of ground while still
// resolving narrow, upright clusters of ears across its width. Integrate the
// uppermost heads on small vertical sections of canopy before atmospheric haze.
vec3 wheatHeads(vec3 color,vec3 ro,vec3 rd,float t,float guide,float angularPixel,float sunward) {
    if(guide<22. || guide>3000.) return color;
    vec2 dir=normalize(rd.xz);
    float angular=atan(dir.x,abs(dir.y)<.000001?.000001:dir.y);
    float baseRing=floor(log(max(guide,1.))/log(1.21));
    vec3 grain=color*(1.055+.042*sunward)+vec3(.010,.009,.004);
    float broadShape=n3(vec3(dir*9.7,4.17));
    float crossShape=n3(vec3(dir*27.4,17.81));
    for(int i=3;i>=0;i--) {
        float radius=exp((baseRing+float(i))*log(1.21));
        // These sample sections are fixed in world space. Neighboring sections
        // overlap and their ears have staggered heights and independent lean.
        vec2 section=dir*radius;
        float clusterBed=n3(vec3(section*.021+vec2(2.74,5.49),baseRing+float(i)+11.6));
        // Irregular sweeps of standing grain do not share a single radial front.
        // The modulation is fixed to the meadow and continuous in azimuth.
        radius*=1.+.104*(clusterBed-.5)+.11*(broadShape-.5)+.064*(crossShape-.5);
        float dist=radius-dot(ro.xz,dir);
        float y=ro.y+dist*rd.y/max(.05,length(rd.xz));
        float px=max(.02,angularPixel*radius);
        if(y<.53-px || y>1.13+px) continue;
        vec2 p=ro.xz+dir*dist;
        float verge=abs(p.x-roadX(p.y));
        if(verge<3.40) continue;
        float patchTone=n3(vec3(p*.24,23.7));
        float phase=dot(p,vec2(.31,.125))-t*1.47;
        float gust=smoothstep(-.70,.88,sin(phase)+.43*sin(dot(p,vec2(.151,-.21))-.83*t));
        // Integer count keeps adjacent seed clusters continuous at the azimuth seam.
        float count=floor(6.2831853*radius/.285);
        float k=(angular/6.2831853+.5)*count;
        float id=floor(k);
        float seed=n3(vec3(mod(id,61.),floor(id/61.),baseRing+float(i)));
        float top=.82+.19*seed+.14*(patchTone-.5)+.14*(clusterBed-.5)-.082*gust;
        float bend=(.12+.45*gust)*(y-.59);
        float side=fract(k)-.18-.57*seed-bend;
        float crown=1.-smoothstep(.035,.27+px/.285,abs(side));
        float stalk=mix(.32+.68*crown,.63,smoothstep(.09,.31,px));
        float cover=(1.-smoothstep(top-.059-px*.45,top+.014+px*.45,y))*
                    smoothstep(.53-px*.25,.72+px*.25,y);
        float light=.87+.15*patchTone+.09*seed+.062*gust;
        float edge=smoothstep(3.40,3.83,verge);
        float alpha=.56*stalk*cover*edge*smoothstep(22.,48.,guide)*(1.-smoothstep(.42,1.28,px));
        color=mix(color,grain*light,alpha);
    }
    return color;
}

vec3 land(vec3 ro, vec3 rd, float t, vec3 skyColor) {
    float dist = min(12000.0, -ro.y/min(-0.0001, rd.y));
    vec2 p = ro.xz + rd.xz*dist;
    float lateral = p.x - roadX(p.y);
    float crossRoad = abs(lateral);

    // Compute ground-space footprints before branching at material boundaries.
    vec2 dx=dFdx(p), dy=dFdy(p);
    float width=soilFootprint(dx,dy);
    vec2 bedScale=vec2(.30,.105);
    float base=soilNoise(p*bedScale,soilFootprint(dx*bedScale,dy*bedScale));
    vec2 clumpScale=vec2(2.15,.84);
    float clumps=soilNoise(p*clumpScale+vec2(2.4*base,-1.1*base),soilFootprint(dx*clumpScale,dy*clumpScale));
    float fine=soilNoise(p*13.0,width*13.0);
    float field=smoothstep(3.16+0.17*base,3.72+0.2*clumps,crossRoad);
    vec2 rutDx=vec2(dFdx(lateral),dx.y), rutDy=vec2(dFdy(lateral),dy.y);
    float washCoordinate=lateral+.13*base+.18*(clumps-.5);
    vec2 washDx=vec2(dFdx(washCoordinate)*3.3,dx.y*.79);
    vec2 washDy=vec2(dFdy(washCoordinate)*3.3,dy.y*.79);
    // Shade the top of the stand, not the dirt underneath it. The crown layer
    // meets the foreground wheat at ear height and projects into the road margin.
    float crownDist=min(12000.,(.84-ro.y)/min(-.0001,rd.y));
    vec2 canopy=ro.xz+rd.xz*crownDist;
    vec2 capDx=dFdx(canopy),capDy=dFdy(canopy);
    float capWidth=soilFootprint(capDx,capDy);
    float windPhase=dot(canopy,vec2(.31,.125))-1.47*t;
    float crossPhase=dot(canopy,vec2(.151,-.21))-.83*t;
    float oscillation=sin(windPhase)*exp(-.20*min(40.,fwidth(windPhase)))
                +.43*sin(crossPhase)*exp(-.20*min(40.,fwidth(crossPhase)));
    float gust=smoothstep(-.70,.88,oscillation);
    float cropEdge=abs(canopy.x-roadX(canopy.y));
    float capMask=smoothstep(3.44,3.84,cropEdge);
    float angularPixel=max(.00001,lens*max(fwidth(screen.x)*aspect,fwidth(screen.y)));
    float furrow=canopy.x-.16*canopy.y;
    float rowWidth=fwidth(furrow);
    vec2 parcelCell=vec2(p.x*.0051,(p.y+p.x*.14)*.0076)+4.;
    float parcelWidth=soilFootprint(dFdx(parcelCell),dFdy(parcelCell));
    float sunward=smoothstep(-0.2,0.9,-0.87*rd.x+0.15*rd.z);
    vec3 c=vec3(0.0);
    if (field < 1.0) {
        float grit = soilNoise(p*57.0,width*57.0);
        float ruts = abs(crossRoad - 0.91 - 0.04*sin(p.y*0.7) - 0.05*sin(p.y*1.17));
        float rut = 1.0 - smoothstep(0.12, 0.38, ruts + 0.12*(clumps-0.5));
        float bankStrength = soilNoise(vec2(lateral*2.2,p.y*0.35)+13.0,soilFootprint(rutDx*vec2(2.2,0.35),rutDy*vec2(2.2,0.35)));
        float trackBank = (1.0-smoothstep(0.035,0.16,abs(ruts-0.30)))*(0.011+0.035*bankStrength);
        float pack = soilNoise(vec2(lateral*4.4+clumps*.4,p.y*.66),soilFootprint(rutDx*vec2(4.4,.66),rutDy*vec2(4.4,.66)));
        vec3 mud = vec3(0.345,0.286,0.213) * (0.57 + 0.44*base + 0.34*clumps + 0.20*fine + 0.14*grit);
        mud *= 1.0 - rut*(0.03+0.22*pack);
        mud += vec3(0.7,0.62,0.46)*(trackBank+0.145*(fine-0.5)+0.15*(grit-0.48));
        // Small smooth patches of damp earth catch the opening under the cloud deck.
        // Scattered stones sit proud of the packed earth, with a soft shadow on the lee side.
        if (dist < 34.0 && crossRoad < 3.0) {
            vec2 stones = p * 6.8;
            vec2 cell = floor(stones);
            float s0 = n3(vec3(cell,32.));
            vec2 q = fract(stones) - vec2(0.17+0.68*s0,0.16+0.68*n3(vec3(cell,39.)));
            q.x *= 0.70+0.23*s0;
            float rock = 0.047+0.10*s0*s0;
            float fw = max(0.021,soilFootprint(dx*vec2(0.70+0.23*s0,1.0),dy*vec2(0.70+0.23*s0,1.0))*6.8);
            float face = (1.-smoothstep(rock-fw*0.4,rock+fw*0.6,length(q)));
            float shadow = 1.-smoothstep(rock*0.7,rock+fw,length(q-vec2(0.025,-0.023)));
            float fade = (1.-smoothstep(.19,.68,fw))*(1.-smoothstep(16.,34.,dist))*(1.-rut*.53);
            mud *= 1.0-0.21*fade*shadow;
            mud += fade*face*vec3(0.108,0.096,0.072)*(0.45+0.7*s0);
        }
        float slick = smoothstep(0.57,0.85,base*0.45+pack*0.4+clumps*0.15)*rut;
        mud = mix(mud, vec3(0.41,0.405,0.328), slick*0.47);
        float dustyWeeds = (1.0 - smoothstep(0.0,0.52,abs(lateral + 0.13*sin(p.y*0.8)))) *
                           smoothstep(0.47,0.79,clumps*0.7 + base*0.30);
        mud = mix(mud,vec3(0.265,0.264,0.147)*(0.72+0.65*fine),0.58*dustyWeeds);
        // Irregular gravel banks collect between the wheel lanes. Washed-out grooves
        // follow the direction of travel and cut obliquely across the shoulders.
        float wash = soilNoise(vec2(washCoordinate*3.3,p.y*.79),soilFootprint(washDx,washDy));
        float aggregate = soilNoise(p*5.1 + 8.73,width*5.1);
        float shoulder = smoothstep(1.2,2.7,crossRoad);
        // Gravel settles in short grooves inside the wheel lanes. Their narrow
        // transverse dimension remains visible at grazing angles.
        vec2 granules=vec2(29.*lateral+1.6*clumps,3.3*p.y+.73*base);
        float grainSize=soilFootprint(rutDx*vec2(29.,3.3),rutDy*vec2(29.,3.3));
        float gravel=soilNoise(granules,grainSize);
        mud+=vec3(.087,.078,.064)*(gravel-.5)*(.72+.28*shoulder);
        float erosion = smoothstep(0.41,0.69,aggregate*.60+wash*.40);
        mud *= 0.90 + 0.16*aggregate + (erosion-0.43)*(.08+.10*shoulder);
        float narrowGrass = smoothstep(0.47,0.78,0.55*clumps+0.45*bankStrength);
        float vergeBlend = 0.40+0.71*narrowGrass;
        float edge = 2.51 + 0.63*(clumps-0.5) + 0.61*(base-0.5)+0.15*(aggregate-0.5);
        vec3 verge = mix(vec3(0.134,0.135,0.078),vec3(0.36,0.319,0.157),
                         clamp(clumps*0.66+fine*0.36+base*0.16,0.0,1.0));
        c = mix(mud,verge,smoothstep(edge-0.25,edge+0.20,crossRoad)*min(1.,vergeBlend+smoothstep(edge,edge+0.29,crossRoad)));
    }
    float stand=max(field,capMask);
    if (stand > 0.0) {
        // Lodged patches and broad wind fronts remain visible after individual
        // ears become subpixel. Each scale is filtered in its own world units.
        float broad=soilNoise(canopy*.011+vec2(-.017*t,.004*t),capWidth*.011);
        mat2 swathMap=mat2(.066,.012,-.026,.103);
        float swath=soilNoise(swathMap*canopy+vec2(-.145*t,.024*t),
                              soilFootprint(swathMap*capDx,swathMap*capDy));
        mat2 tillerMap=mat2(1.16,-.082,-.216,.29);
        float tillers=soilNoise(tillerMap*canopy+vec2(.59*gust+1.1*swath,-.18*gust),
                                soilFootprint(tillerMap*capDx,tillerMap*capDy));
        float lodging=soilNoise(canopy*.0028+vec2(19.3,-3.7),capWidth*.0028);
        float rowPhase=19.4*furrow+2.1*broad+.83*swath;
        float rows=sin(rowPhase)*(1.-smoothstep(.07,.32,rowWidth));
        float seedTint=clamp(.15+.24*broad+.28*swath+.18*tillers+.21*gust+.075*rows,0.,1.);
        vec3 heads=mix(vec3(.257,.238,.150),vec3(.555,.469,.287),seedTint);
        heads*=.82+.17*sunward+.14*lodging;
        heads=wheatHeads(heads,ro,rd,t,crownDist,angularPixel,sunward);
        c=mix(c,heads,stand);
    }
    // Broad differences in ripeness cross the far acreage without exposing bare soil.
    float distant = smoothstep(130.0,480.0,dist);
    if (distant > 0.0) {
        float parcel=soilNoise(parcelCell,parcelWidth);
        c *= 1.0+distant*(parcel-.5)*.13;
    }
    vec3 haze = mix(vec3(0.285,0.301,0.267),vec3(0.518,0.493,0.36),sunward);
    float extinction = 1.0-exp(-dist*(0.0017+0.0004*(1.0-sunward)));
    // Golden, side-lit seed heads keep their warm reflectance through the haze.
    // Use their optical distance instead of that of the obscured ground.
    float cropExtinction=.72*(1.-exp(-crownDist*(.00113+.00027*(1.-sunward))));
    extinction=mix(extinction,cropExtinction,stand);
    if (dist<125. && crossRoad<12.) {
        vec2 nearAir=ro.xz+rd.xz*((.32-ro.y)/rd.y);
        float push=sin(dot(nearAir,vec2(.31,.125))-1.47*t)
                     +.43*sin(dot(nearAir,vec2(.151,-.21))-.83*t);
        float dust=n3(vec3(nearAir*vec2(.23,.75)-vec2(t*.93,t*.20),.22*t));
        float lane=roadX(nearAir.y);
        float source=1.-smoothstep(1.5,6.5,abs(nearAir.x-lane-1.8));
        float stream=smoothstep(.33,.76,dust)*smoothstep(.42,1.23,push);
        float fineDust=n3(vec3(nearAir*vec2(.81,2.6)-vec2(2.7*t,t*.20),dust));
        float veil=source*stream*(.045+.19*fineDust)*(1.-smoothstep(48.,125.,dist));
        c=mix(c,vec3(.57,.51,.374),veil);
    }
    return mix(c,haze,extinction*0.86);
}

float farmRect(vec2 p,vec2 hw,vec2 pixel) {
    vec2 a = min(clamp((hw+0.5*pixel-abs(p))/pixel,0.0,1.0), min(vec2(1.0),2.0*hw/pixel));
    return a.x*a.y;
}

vec4 skyline(vec3 ro,vec3 rd,float t) {
    vec2 raySlope=rd.xy/max(abs(rd.z),0.12);
    vec2 slopeWidth=fwidth(raySlope);
    float horizonWidth=max(fwidth(rd.y),0.00009);
    if(rd.y>0.58 || rd.y< -0.55) return vec4(0.0);
    vec4 c = vec4(0.0);
    float sunward = smoothstep(-0.2,0.9,-0.87*rd.x+0.15*rd.z);
    // Distant cottonwood shelterbelts break the line of the prairie.
    if(rd.y > -0.0052 && rd.y < 0.019+horizonWidth) {
        vec2 horizon = normalize(rd.xz);
        float islands = n3(vec3(horizon*10.3,2.13));
        float crowns = n3(vec3(horizon*137.,13.));
        float twigs = n3(vec3(horizon*710.,0.9));
        float belt = smoothstep(0.36,0.69,islands);
        float forks = n3(vec3(horizon*326.,8.0));
        float fineTwigs = n3(vec3(horizon*1362.,6.2));
        float height = 0.0006 + 0.0011*islands + belt*
            (0.0037 + 0.0064*crowns + 0.0025*forks + twigs*0.0019+fineTwigs*0.0009);
        float px = horizonWidth;
        float a = (1.0-smoothstep(height-px*0.65,height+px*0.65,rd.y)) *
                    smoothstep((.78-ro.y)/(950.+650.*islands)+.00050*(twigs-.5)-.00024-.52*px,
                               (.92-ro.y)/(950.+650.*islands)+.00050*(twigs-.5)+.00024+.52*px,rd.y);
        vec3 leaves = mix(vec3(0.164,0.188,0.167),vec3(0.313,0.32,0.244), sunward)
                       *(0.85+crowns*0.15+twigs*0.055+0.10*clamp(rd.y*125.0,0.0,1.0));
        vec3 canopy=vec3(horizon*264.+vec2(56.,-70.)*rd.y,rd.y*325.);
        float foliage=n3(canopy);
        leaves*=1.+.26*(foliage-.5)*(1.-smoothstep(.0015,.0035,horizonWidth));
        float fringe = smoothstep(height-0.002,height,rd.y);
        a *= 1.0-fringe*0.48*smoothstep(0.49,0.76,fineTwigs);
        c = vec4(leaves*a,a);
    }
    // A corrugated grain bin and a low implement shed at the edge of a distant field.
    if(rd.z>0.2 && rd.x<0.0 && abs(rd.y)<0.07) {
        vec2 q = ro.xy + raySlope*(292.0-ro.z);
        vec2 px = max(slopeWidth*(292.0-ro.z),vec2(0.015));
        // A pair of wind-bent cottonwoods stand beside the farm buildings.
        if (q.x > -132.0 && q.x < -99.0) {
            for (int i=0;i<2;i++) {
                float k=float(i);
                vec2 tree=(q-vec2(-116.0-8.1*k,0.0))/(1.0-0.33*k);
                float bark=farmRect(tree-vec2(0.14+0.075*tree.y,2.8),vec2(0.24,2.84),px);
                float forks=farmRect(vec2(abs(tree.x-0.45)*0.97-(tree.y-3.05)*0.56,
                                          tree.y-4.65),vec2(0.14,1.55),px);
                vec2 crown=(tree-vec2(0.25,7.0))/vec2(4.3,3.3);
                float lobes=n3(vec3(tree*0.47,47.));
                float leaves=n3(vec3(tree*2.1,12.));
                float west=1.0-length((crown-vec2(-0.42,-0.12))/vec2(0.70,0.74));
                float leader=1.0-length((crown-vec2(0.09,0.43))/vec2(0.57,0.79));
                float east=1.0-length((crown-vec2(0.57,0.0))/vec2(0.64,0.70));
                float mass=max(max(west,east),leader)+0.65*(lobes-0.5)+0.34*(leaves-0.5);
                float a=smoothstep(-0.11,0.10,mass)*(0.67+0.32*smoothstep(0.,0.43,mass));
                float wood=max(bark,forks);
                vec3 foliage=mix(vec3(0.18,0.19,0.145),vec3(0.29,0.29,0.20),
                    clamp(lobes*.5+leaves*.28-crown.x*.16,0.,1.));
                c=vec4(vec3(0.19,0.185,0.145)*wood,wood)+c*(1.-wood);
                c=vec4(foliage*a,a)+c*(1.-a);
            }
        }
        if (q.x > -104.0-px.x && q.x < -74.0+px.x && q.y > -px.y && q.y < 8.2+px.y) {
            vec2 b = q-vec2(-79.0,0.0);
            float bin = farmRect(b-vec2(0.0,3.1),vec2(3.9,3.1),px);
            float top = 6.2 + 1.85*max(0.0,1.0-abs(b.x)/3.95);
            float cap = farmRect(b-vec2(0.0,(6.1+top)*0.5),vec2(3.95,(top-6.1)*0.5),px);
            float body = max(bin,cap);
            vec2 shed = q-vec2(-96.0,0.);
            float gable = max(0.,1.-abs(shed.x+3.8)/3.6);
            float roof = 4.0+max(1.56*gable, clamp((shed.x+2.8)/2.3,0.,1.)*(1.33-0.072*max(shed.x,0.)));
            float barn = farmRect(shed-vec2(0.,roof*0.5),vec2(7.4,roof*0.5),px);
            float mask = max(body,barn);
            vec3 metal = mix(vec3(0.235,0.251,0.224),vec3(0.371,0.374,0.314),(1.0-smoothstep(-4.,4.,b.x)));
            float binRibs = sin(b.y*13.)*exp(-min(10.,px.y*10.));
            metal *= 0.97+0.045*binRibs+0.095*cap;
            float door = farmRect(shed-vec2(-3.8,1.75),vec2(2.1,1.75),px);
            float eave = smoothstep(4.15-px.y*0.5,4.3+px.y*0.5,shed.y);
            vec3 siding = mix(vec3(0.256,0.24,0.18),vec3(0.168,0.177,0.149),door);
            siding *= mix(1.09,0.87,smoothstep(-0.6,0.,shed.x));
            vec3 roofSteel = mix(vec3(0.278,0.262,0.214),vec3(0.310,0.314,0.269),smoothstep(-1.,-0.1,shed.x));
            vec3 building = mix(mix(siding,roofSteel,eave),metal,body);
            c = vec4(building*mask,mask) + c*(1.0-mask);
        }
    }
    // The wires share a vertical plane parallel to the road. Intersecting this
    // plane gives each span its own sag, including in the rearward view.
    float slope = 0.16;
    float denom = rd.x - rd.z*slope;
    vec3 rayDx=dFdx(rd), rayDy=dFdy(rd);
    if(denom>0.001 && rd.y>0.0) {
        for(int j=0;j<2;j++) {
            float off = (j==0 ? -0.86 : 0.86)+0.063;
            float d=(5.1+off+ro.z*slope-ro.x)/denom;
            if(d>0.1 && d<470.0) {
                vec3 p = ro+rd*d;
                float f = fract((p.z-18.0)/43.0);
                float y = 8.63-0.91*4.0*f*(1.0-f);
                float delta = p.y-y;
                vec2 planeDx=d*(rayDx.yz-rd.yz*(rayDx.x-slope*rayDx.z)/denom);
                vec2 planeDy=d*(rayDy.yz-rd.yz*(rayDy.x-slope*rayDy.z)/denom);
                float lineSlope=(0.91*4.0/43.0)*(2.0*f-1.0);
                float px=max(abs(planeDx.x-lineSlope*planeDx.y)+abs(planeDy.x-lineSlope*planeDy.y),0.006);
                float a = clamp((0.011+0.45*px-abs(delta))/px,0.,1.) *
                          min(1.0,0.042/px)*(1.0-smoothstep(175.0,450.0,d))*0.81;
                c = vec4(vec3(0.117,0.133,0.115)*a,a)+c*(1.0-a);
            }
        }
    }
    // Project the ray onto the pole line. Intersect its horizontal and vertical
    // extent first, then shade only the numbered posts that fall in that interval.
    if (abs(rd.z)>0.13) {
        float direction=sign(rd.z);
        float first=(rd.z>0.0 ? 18.0-ro.z : 25.0+ro.z);
        float last=first+387.0;
        vec2 origin=vec2(ro.x-5.1-slope*ro.z,ro.y);
        vec2 advance=raySlope-vec2(direction*slope,0.0);
        vec2 pad=max(slopeWidth*last,vec2(0.008));
        vec2 lo=vec2(-1.59,0.0)-pad;
        vec2 hi=vec2(1.59,9.0)+pad;
        vec2 invAdvance=vec2(
            (advance.x<0.0?-1.0:1.0)/max(abs(advance.x),1e-8),
            (advance.y<0.0?-1.0:1.0)/max(abs(advance.y),1e-8));
        vec2 t0=(lo-origin)*invAdvance, t1=(hi-origin)*invAdvance;
        vec2 nearEdge=min(t0,t1), farEdge=max(t0,t1);
        float nearZ=max(first,max(nearEdge.x,nearEdge.y));
        float farZ=min(last,min(farEdge.x,farEdge.y));
        if (nearZ>farZ) return c;
        int start=int(ceil((nearZ-first)/43.0));
        int stop=int(floor((farZ-first)/43.0));
        for (int i=start; i<=stop; i++) {
            float travel=first+43.0*float(i);
            float z=ro.z+travel*direction;
            float d=travel/abs(rd.z);
            vec2 p=origin+advance*travel;
            vec2 px=max(slopeWidth*travel,vec2(0.008));
            if(abs(p.x)>1.59+px.x || p.y< -px.y || p.y>9.0+px.y) continue;
            p.x -= 0.0073*p.y;
            float shaft=farmRect(p-vec2(0.,4.44),vec2(0.116-0.0036*p.y,4.44),px);
            float arm=farmRect(p-vec2(0.,8.34),vec2(1.09,0.072),px);
            float ix=abs(p.x)-0.86;
            float capProfile=1.0-smoothstep(0.05,0.075+px.x*0.5,abs(ix));
            float pin=farmRect(vec2(ix,p.y-8.43),vec2(0.032,0.080),px);
            float glass=farmRect(vec2(ix,p.y-8.55),vec2(0.083,0.068+0.035*capProfile),px);
            float ins=max(pin,glass);
            float brace=farmRect(vec2(p.x,p.y-7.75-abs(p.x)*0.72),vec2(0.83,0.035),px);
            float a = max(max(shaft,arm),max(ins,brace));
            vec3 wood=mix(vec3(0.106,0.101,0.074),vec3(0.284,0.269,0.198),(1.0-smoothstep(-0.13,0.08,p.x)));
            wood *= 0.84+0.29*n3(vec3(p.x*36.,p.y*0.82,z));
            float reflection = (1.-smoothstep(-0.06,0.08,ix));
            wood=mix(wood,mix(vec3(0.122,0.163,0.141),vec3(0.365,0.377,0.293),reflection),glass);
            wood+=vec3(0.056,0.052,0.037)*arm*(smoothstep(8.34,8.41,p.y));
            wood=mix(wood,vec3(0.293,0.304,0.254),1.0-exp(-d*0.002));
            c = vec4(wood*a,a)+c*(1.0-a);
        }
    }
    return c;
}


// The core bows with height while its upper end stays inside the wall cloud.
vec2 vortexBend(float h, float t) {
    h=clamp(h,0.,1.);
    float lean=1.-h;
    return vec2(-42.*lean + 32.*sin(6.1*h+.2*sin(t*.13))*lean
                          + 4.*sin(.27*t+4.*h)*lean,
                 6.*sin(5.*h-.15*t)*lean);
}

float vortexRadius(float h) {
    h=clamp(h,0.,1.16);
    float root=sqrt(h), h2=h*h, h4=h2*h2;
    return 6.+17.*root+11.*h+64.*h2*h*root*sqrt(root)+16.*h4*h4;
}

// Two intersections with the rotating debris shell replace a search over each clod.
// Cell phase follows the wind. Its wrapping azimuth keeps a continuous distribution.
float debrisSpecks(vec3 point, vec2 footPos, float t, float size, float footprint) {
    vec2 rel=(point.xz-footPos)/size;
    float y=point.y/size;
    float phase=atan(rel.y,rel.x)*.15915494-.04*t+.00073*y;
    vec2 sheet=vec2(phase*19.,(y-6.*t)/10.);
    vec2 id=floor(sheet);
    id.x=mod(id.x,19.);
    vec3 seed=fract(sin(dot(id,vec2(29.47,107.383))+vec3(.19,1.71,4.77))*2153.73);
    vec2 delta=(fract(sheet)-(.15+.70*seed.xy))*vec2(6.283*length(rel)/19.,10.)*size;
    float radial=.073+.18*seed.z;
    float area=radial*radial+.30*footprint*footprint;
    delta.x-=delta.y*(seed.y-.5)*1.2;
    delta.y*=1.28;
    float heightFade=smoothstep(2.,10.,y)*(1.-smoothstep(22.+11.*seed.y,52.,y));
    float sparse=smoothstep(.46,.87,seed.x)*smoothstep(.13,.80,radial/max(footprint,.01));
    return .55*sparse*heightFade*exp(-dot(delta,delta)/area)*radial*radial/area;
}

vec4 tornadoBody(vec3 ro, vec3 rd, float t) {
    float rayFootprint=max(length(dFdx(rd)),length(dFdy(rd)));
    vec2 origin=track(t);
    vec2 ray=rd.xz;
    float rr=dot(ray,ray);
    if(rr<.0001) return vec4(0.);
    float ca=dot(origin-ro.xz,ray)/rr;
    if(ca<0.) return vec4(0.);
    float planeY=ro.y+rd.y*ca;
    if(planeY < -25. || planeY>470.) return vec4(0.);
    vec2 bend=vortexBend(planeY/300.,t);
    vec2 rel=ro.xz-origin-bend;
    float closest=-dot(ray,rel)/rr;
    float offset2=dot(rel+closest*ray,rel+closest*ray);
    float foot=115.*(1.-smoothstep(0.,9.,t));
    float impact=.16+.84*smoothstep(3.,11.5,t);
    float dustSize=.42+.58*impact;
    vec2 footPos=origin+vortexBend(0.,t);
    // A fresh outbreak accelerates outward, lofts, expands and loses opacity.
    float burstTime=max(t-4.,0.)*.105+.085*sin(.24*t);
    float burst=fract(burstTime), burstID=floor(burstTime);
    float burstSeed=fract(sin(7.39+burstID*91.7)*1371.57);
    float burstEnvelope=smoothstep(.04,.29,burst)*(1.-smoothstep(.67,1.,burst));
    float bearing=(burstSeed>.47?2.74:.19)+(burstSeed-.5)*.78+.79*burst;
    float travel=burst*(2.-burst);
    vec2 outbreak=vec2(cos(bearing),sin(bearing))*(5.+(50.+23.*burstSeed)*travel);
    vec3 burstScale=1./vec3(7.+22.*burst,8.+14.*burst,6.+13.*burst);
    // Tight ray intervals for the two overlapping media preserve small density features.
    // The dust fan is broad from east to west and shallow along the sightline.
    float slope=abs(rd.y)*inversesqrt(rr);
    float hMax=(planeY+210.*slope-foot)/(300.-foot);
    float farRad=min(228.,vortexRadius(hMax)*1.43+10.);
    hMax=(planeY+farRad*slope-foot)/(300.-foot);
    float bound=min(228.,vortexRadius(hMax)*1.43+8.);
    float nearV=1.e6,farV=-1.;
    float chord2=bound*bound-offset2;
    if(chord2>0. && planeY+slope*bound>foot-7.) {
        float halfSpan=sqrt(chord2/rr);
        nearV=closest-halfSpan;
        farV=closest+halfSpan;
    }
    if(planeY<103.*dustSize) {
        vec2 invShape=1./(vec2(112.,63.)*dustSize);
        vec2 dr=ray*invShape, delta=(ro.xz-footPos-vec2(17.,1.)*dustSize)*invShape;
        float dd=dot(dr,dr), mid=-dot(dr,delta)/dd;
        vec2 midOff=delta+mid*dr;
        float d=1.-dot(midOff,midOff);
        if(d>0.) {
            float width=sqrt(d/dd);
            nearV=min(nearV,mid-width);
            farV=max(farV,mid+width);
        }
    }
    nearV=max(0.,nearV);
    if(abs(rd.y)>.00001) {
        float y0=(-.3-ro.y)/rd.y, y1=(343.-ro.y)/rd.y;
        nearV=max(nearV,min(y0,y1));
        farV=min(farV,max(y0,y1));
    }
    if(farV<=nearV) return vec4(0.);
    float detail=1.-smoothstep(.135,.31,lens);
    int steps=int(clamp(ceil((farV-nearV)/(lens<.22?3.8:5.3)),9.,lens<.22?32.:25.));
    float stepSize=(farV-nearV)/float(steps);
    float jitter=fract(dot(floor(gl_FragCoord.xy),vec2(.75488,.56984)));
    float s=nearV+stepSize*(.47+.06*jitter);
    vec4 sum=vec4(0.);
    vec2 condMoment=vec2(0.);
    float totalDepth=0.;
    for(int i=0;i<steps;i++) {
        vec3 p=ro+s*rd;
        float h=p.y/300.;
        vec2 v=p.xz-origin-vortexBend(h,t);
        float r=length(v);
        vec2 normal=v/max(r,.01);
        float rad=vortexRadius((p.y-foot)/(300.-foot));
        rad*=mix(1.,smoothstep(-6.,21.,p.y-foot),clamp(foot*.045,0.,1.));
        float core=0., dust=0.;
        vec3 fogColor=vec3(0.),dustColor=vec3(0.);
        if(r<rad*1.43+3. && p.y>foot-6.) {
            // Noise is sampled in a twisting, rising local coordinate frame.
            float twist=.27*t + h*2.1 + .35*sin(h*5.8-t*.22);
            vec2 rot=vec2(cos(twist),sin(twist));
            vec2 vrot=vec2(dot(v,rot),dot(v,vec2(-rot.y,rot.x)));
            vec3 swirl=vec3(vrot.x*.079,p.y*.047-t*.38,vrot.y*.079);
            float billow=n3(swirl*.47);
            float ripple=n3(swirl+vec3(2.8*billow,-.5,1.8*billow));
            float wisps=n3(vec3(vrot*.27,p.y*.07-t*.77)+vec3(2.9*ripple));
            // Long torn ribbons of condensation rotate around the central updraft.
            float cork=p.y*.027+.69*billow+.19*ripple;
            vec2 ribDir=vec2(cos(cork)*vrot.x-sin(cork)*vrot.y,
                             sin(cork)*vrot.x+cos(cork)*vrot.y)/max(.1,r);
            float ribbon=n3(vec3(ribDir*3.1,p.y*.012-t*.078));
            // Fine strands live on the same rising helical coordinates as the broad
            // ribbons. Stretching the noise along the flow lets each strand persist.
            float relief=.54*ribbon+.46*wisps;
            if(detail>.015) relief=mix(relief,n3(vec3(ribDir*7.+vec2(.9*ribbon,1.1*ripple),
                                                  p.y*.025-t*.16)),detail*.75);
            float braid=smoothstep(.22,.78,relief);
            float rag=.33*(billow-.5)+.22*(ripple-.5)+.11*(wisps-.5)+.23*(ribbon-.5);
            float shape=rad*(.96+rag+.105*(braid-.4));
            float gap=(r-shape)/max(2.7,rad*.20);
            float bulk=clamp(.58-gap,0.,1.);
            // An optically thin outer sheath sheds intermittent ribbons of vapor.
            float sheath=max(0.,1.-abs(gap-.75)*1.6)*
                        smoothstep(.35,.69,.55*ribbon+.45*braid)*(.095+.13*braid);
            core=(bulk*bulk*(.49+.47*ripple+.35*ribbon)+sheath)*
                smoothstep(foot-6.,foot+max(8.,foot*.37),p.y)*(1.-smoothstep(280.,343.,p.y));
            float facing=dot(normal,vec2(-.948,-.319));
            float lit=smoothstep(-.76,.98,facing+.40*(billow-.5)+.25*(ripple-.5));
            float striation=.125*(billow-.5)+.083*(ripple-.5)+.058*(wisps-.5)+.133*(ribbon-.5);
            float outer=smoothstep(.46,1.,r/max(rad,.1));
            striation+=outer*(.049*(braid-.39)+.15*sheath);
            fogColor=mix(vec3(.093,.117,.119),vec3(.337,.349,.304),lit)+striation;
            // Incoming cloud and condensation share the same light at their junction.
            fogColor=mix(fogColor,vec3(.21,.235,.225)+striation*.56,smoothstep(239.,326.,p.y)*.87);
        }
        if(p.y<93.*dustSize && r<124.*dustSize) {
            float y=max(p.y,0.)/(1.73*dustSize);
            float spin=.28*t-y*.029;
            vec2 dv=(p.xz-footPos)/dustSize-vec2(.57*y,.06*y);
            vec2 dustRot=vec2(cos(spin)*dv.x-sin(spin)*dv.y,sin(spin)*dv.x+cos(spin)*dv.y);
            vec3 q=vec3(dustRot.x*.054,y*.10-t*.35,dustRot.y*.054);
            float broad=n3(q*.68);
            vec2 roll=vec2(q.x+.47*sin(q.z*1.75),q.y);
            float curl=1.9*broad+.55*sin(1.5*roll.x-t*.21);
            vec2 eddy=vec2(roll.x+.66*sin(curl+roll.y),roll.y+.78*cos(curl+roll.x));
            vec3 cell=vec3(eddy,q.z+.57*broad);
            float broken=n3(cell*1.75+1.4*broad);
            float crumbs=broken;
            if(detail>.015) crumbs=n3(cell*4.15+2.26*broken);
            float dScale=.79+.42*broad;
            // Dust erupts at the ground and spills downwind into a shallow fan.
            float crown=length(vec3(dv.x*.019,dv.y*.024,(y-9.)*.048))/dScale;
            // Torqued clumps briefly rise clear of the main surface layer.
            float lobe1=length(vec3((dustRot.x+19.)*.043,(dustRot.y-9.)*.042,(y-20.)*.055));
            vec2 localBurst=(p.xz-footPos)/dustSize-outbreak;
            float lobe2=length(vec3(localBurst,y-3.-23.*travel)*burstScale);
            float along=clamp(dot(localBurst+outbreak,outbreak)/max(dot(outbreak,outbreak),1.),0.,1.);
            vec2 behind=localBurst+outbreak*(1.-along);
            float skirt=length(vec3(behind/(12.+8.*along),(y-3.-16.*travel*along)/(8.+5.*along)));
            lobe2=min(lobe2,skirt+.21)+1.45*(1.-burstEnvelope);
            crown=min(crown,min(lobe1,lobe2)/dScale);
            vec2 tail=(p.xz-footPos)/dustSize-vec2(31.,4.);
            float fan=length(vec3(tail.x*.012,tail.y*.034,(y-1.)*.087))/dScale;
            float erosion=.43*broad+.34*broken+.23*crumbs;
            // Crenellated sunward edges and shadow pockets on rolling, rising dust.
            float scallop=.18*(1.-abs(2.*crumbs-1.))+.13*(broken-.5);
            crown-=scallop-.075;
            float c=smoothstep(0.,.62,1.1-crown+(erosion-.5)*.90);
            float f=smoothstep(0.,.65,1.-fan+(erosion-.5)*.8);
            dust=(c*.087+f*.024)*impact*(.40+.96*erosion);
            float light=clamp(.38-.40*dv.x/48.+1.06*(broad-.5)+.81*(broken-.5)+
                              .57*(crumbs-.5)+.29*y/28.+.09*smoothstep(.68,1.02,crown),0.,1.);
            dustColor=mix(vec3(.126,.116,.095),vec3(.449,.390,.279),light);
            dustColor+=vec3(.034,.024,.012)*burstEnvelope*(1.-smoothstep(.68,1.24,lobe2));
        }
        float cond=core*.111;
        float extinction=cond+dust;
        if(extinction>.00001) {
            vec3 color=(cond*fogColor+dust*dustColor)/extinction;
            float a=(1.-exp(-stepSize*extinction))*(1.-sum.a);
            condMoment+=vec2(s,1.)*(a*cond/extinction);
            totalDepth+=a*s;
            sum+=vec4(color,1.)*a;
            if(sum.a>.987) break;
        }
        s+=stepSize;
    }
    // Evaluate the finest filaments at the optical surface. They keep their material
    // coordinates as the camera moves without aliasing between ray-march slices.
    if(detail>.015 && condMoment.y>.018) {
        // Anchor the fine texture to the curving near surface. The weighted depth
        // alone jumps between integration slices at low optical depth.
        float hPlane=(planeY-foot)/(300.-foot);
        float skinR=vortexRadius(hPlane);
        float shellDepth=closest-.87*sqrt(max(0.,skinR*skinR-offset2)/rr);
        float depth=mix(shellDepth,condMoment.x/condMoment.y,.24);
        vec3 p=ro+rd*depth;
        float h=p.y/300.;
        vec2 v=p.xz-origin-vortexBend(h,t);
        float spin=p.y*.022-.27*t-h*2.1-.32*sin(5.8*h-.22*t);
        vec2 rdir=vec2(cos(spin)*v.x-sin(spin)*v.y,sin(spin)*v.x+cos(spin)*v.y)/max(.1,length(v));
        float rise=p.y-6.7*t;
        float w=n3(vec3(rdir*3.7,rise*.032));
        float b=n3(vec3(rdir*8.3+vec2(1.7*w,-.72*w),rise*.036));
        float angularPixel=rayFootprint*depth/max(3.,length(v));
        float resolve=1.-smoothstep(.22,.82,angularPixel*17.);
        float thin=n3(vec3(rdir*17.+vec2(1.3*b+w,2.*w-b),rise*.061));
        float streaming=(.054*(b-.5)+.047*(thin-.5)*resolve)*(.40+.58*w);
        float strength=detail*condMoment.y*smoothstep(.01,.22,sum.a)*
                       (1.-smoothstep(263.,320.,p.y));
        sum.rgb+=vec3(1.,1.,.94)*streaming*strength;
    }
    float dustAlpha=sum.a-condMoment.y;
    if(detail>.015 && dustAlpha>.035) {
        vec3 p=ro+rd*((totalDepth-condMoment.x)/dustAlpha);
        vec2 rel=(p.xz-footPos)/dustSize;
        float spin=.28*t-p.y*.017/dustSize;
        vec2 curl=vec2(rel.x*cos(spin)-rel.y*sin(spin),rel.x*sin(spin)+rel.y*cos(spin));
        vec3 q=vec3(curl.x,p.y/dustSize-3.1*t,curl.y)*.11;
        float w=n3(q*.50);
        vec3 rolled=q*1.12+vec3(1.65*w,.69*sin(2.1*w+q.x),1.12*w);
        float mound=n3(rolled), lit=n3(rolled+vec3(-.42,.52,-.13));
        float grit=n3(rolled*2.6+vec3(1.3*mound,-1.6*mound,mound));
        float illumination=(mound-lit)*.085+(grit-.50)*.041;
        sum.rgb+=vec3(1.,.92,.74)*illumination*detail*dustAlpha;
    }
    if(planeY<94.*dustSize && t>3.) {
        float column=clamp(planeY/dustSize,0.,90.);
        float shell=dustSize*(32.+.50*column);
        vec2 sep=ro.xz-footPos-vec2(.34*column,0.)*dustSize;
        float mid=-dot(sep,ray)/rr;
        vec2 lateral=sep+mid*ray;
        float chord=shell*shell-dot(lateral,lateral);
        if(chord>0.) {
            float halfSpan=sqrt(chord/rr);
            vec2 center=footPos+vec2(.34*column,0.)*dustSize;
            float footprint=max(.12,closest*rayFootprint);
            float fleck=debrisSpecks(ro+rd*(mid-halfSpan),center,t,dustSize,footprint);
            if(sum.a<.85) fleck+=(1.-sum.a)*debrisSpecks(ro+rd*(mid+halfSpan),center,t,dustSize,footprint);
            fleck=clamp(fleck*impact,0.,.86);
            sum=vec4(vec3(.15,.13,.09)*fleck,fleck)+sum*(1.-fleck);
        }
    }
    return sum;
}

// Small sheets detach on the shear boundary. Their orbital and vertical speeds
// differ from the core. A short depth integral is confined to each sheet.
vec4 shedVapor(vec3 ro, vec3 rd, float t, vec2 origin, float lifeClock, float side) {
    float life=fract(lifeClock);
    if(life<.04 || life>.95) return vec4(0.);
    float seed=fract(sin(floor(lifeClock)*72.67+side*83.32)*3271.85);
    float rise=smoothstep(.035,1.,life);
    float low=side<0.?68.:123.;
    float cy=low+seed*44.+rise*(57.+25.*seed);
    float hy=19.+13.*seed+13.*rise;
    float apex=115.*(1.-smoothstep(0.,9.,t));
    if(cy+hy<apex+3.) return vec4(0.);
    float angle=(side<0.?3.08:-.31)+(seed-.5)*.69+(.61-.16*seed)*rise;
    vec2 outDir=vec2(cos(angle),sin(angle)), tangent=vec2(-outDir.y,outDir.x);
    float rad=vortexRadius((cy-apex)/(300.-apex));
    float peel=smoothstep(.10,.84,life);
    float liftOff=.83+.54*peel;
    float drift=(16.+9.*seed)*peel;
    vec2 line=origin+vortexBend(cy/300.,t)+outDir*(rad*liftOff+drift);
    vec3 ctr=vec3(line.x,cy,line.y);
    float centerDist=dot(ctr-ro,rd);
    if(centerDist<0.) return vec4(0.);
    vec3 mid=ro+rd*centerDist;
    // Keep the extra texture reads within a few dozen metres of the exterior.
    if(abs(mid.y-cy)>hy*1.23+6. || length(mid.xz-line)>hy*.72+20.) return vec4(0.);
    float fade=smoothstep(.04,.23,life)*(1.-smoothstep(.50,.95,life));
    float w=(5.7+2.9*seed)*(1.-.40*rise);
    float maxDepth=14.+5.*seed+4.*rise;
    vec4 vapor=vec4(0.);
    for(int j=0;j<5;j++) {
        vec3 pos=mid+rd*(float(j)-2.)*(maxDepth*.47);
        float y=(pos.y-cy)/hy;
        if(abs(y)>1.20) continue;
        vec2 rel=pos.xz-line;
        float across=dot(rel,outDir), deep=dot(rel,tangent);
        // One end stretches outward into the dry air first, shredding the edge.
        float roll=1.48*y+1.23*seed+.46*rise;
        float spine=hy*(.25*y+.24*sin(roll)+.19*y*y*peel);
        vec3 uv=vec3((across-spine)*.115,deep*.102,(pos.y-cy)*.068+life*.30);
        vec3 advection=vec3(.33*y*peel,1.37*life+.47*y*rise,-1.6*life);
        float lump=n3(uv*.76+advection+vec3(11.*seed,4.3,side*3.7));
        float scud=n3(uv*2.4+advection*2.1+vec3(1.5*lump,-.6*lump,1.1*lump));
        float thread=n3(uv*vec3(4.,3.,1.3)+advection*2.9+2.1*scud);
        float offset=(lump-.5)*(8.+5.*peel)+(scud-.5)*(3.+2.*peel);
        float crossWidth=(across-spine-offset)/w;
        float shell=abs(crossWidth)*.58+pow(abs(y),1.45)+.60*deep*deep/(maxDepth*maxDepth);
        float erosion=.63*(lump-.5)+.57*(scud-.5)+.28*(thread-.5);
        float d=smoothstep(-.10,.60,1.-shell+erosion)*
                smoothstep(.30,.67,.58*lump+.42*scud+.10*(1.-abs(y)));
        float holes=smoothstep(.43*rise,.56+.13*rise,.45*lump+.32*scud+.23*thread);
        d*=fade*holes*(.45+.55*thread)*smoothstep(apex,apex+15.,pos.y);
        float edge=smoothstep(.26,1.0,shell);
        vec3 shadow=vec3(.167,.202,.201), sunlit=vec3(.434,.455,.394);
        float light=clamp(.39+side*crossWidth*.19+.40*scud+.25*edge,0.,1.);
        vec3 color=mix(shadow,sunlit,light);
        float alpha=(1.-vapor.a)*(1.-exp(-d*maxDepth*.046));
        vapor+=vec4(color,1.)*alpha;
    }
    return vapor;
}
vec4 tornado(vec3 ro, vec3 rd, float t) {
    // The camera remains on the road, and the circulation is at least
    // 850 metres away. Downward rays here meet the ground in front of it.
    if(rd.y<-.006) return vec4(0.);
    vec3 center=vec3(track(t).x,161.,track(t).y)-ro;
    float mid=dot(center,rd);
    vec3 off=center-mid*rd;
    if(mid<0. || dot(off,off)>301.*301.)return vec4(0.);
    vec4 body=tornadoBody(ro,rd,t);
    vec2 origin=track(t);
    float distanceToStorm=dot(origin-ro.xz,rd.xz);
    if(distanceToStorm<=0.) return body;
    if(rd.y<0. && body.a>0.) {
        // At touchdown the near face of the dust stands behind a full-height
        // crop. Integrate the unresolved seed tips over their projected height.
        float front=max(1.,distanceToStorm/max(.01,dot(rd.xz,rd.xz))-83.);
        vec2 planting=ro.xz+rd.xz*front;
        float crop=smoothstep(3.38,3.94,abs(planting.x-roadX(planting.y)));
        float top=.79+.17*(n3(vec3(planting*.19,26.2))-.5);
        float opening=smoothstep(top-.35,top+.82,ro.y+rd.y*front);
        body*=mix(1.,opening,crop);
    }
    // The large majority of the panorama never enters a shedding event's footprint.
    vec3 p=ro+rd*(distanceToStorm/max(.0001,dot(rd.xz,rd.xz)));
    if(p.y<40. || p.y>284. || abs(p.x-origin.x)>210.) return body;
    vec4 sheet=shedVapor(ro,rd,t,origin,t*.076+.105*sin(t*.134)+.27,-1.);
    vec4 second=shedVapor(ro,rd,t,origin,t*.057+.13*sin(t*.178+2.7)+.70,1.);
    sheet+=second*(1.-sheet.a);
    return sheet+body*(1.-sheet.a);
}
