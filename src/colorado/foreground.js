// A patch contains many crowns of shortgrass. Painted blades remain legible
// close to the road and integrate through mipmaps into the distant sward.
function makeRangeGrass(gl) {
  const tile = 192, sheet = document.createElement('canvas');
  sheet.width = sheet.height = tile * 4;
  const ink = sheet.getContext('2d');
  let seed = 733621;
  const random = () => ((seed = (Math.imul(seed,1664525) + 1013904223) >>> 0) / 4294967296);
  const color = (rgb,gain) => 'rgb(' + rgb.map(v=>Math.round(v*gain)).join(',') + ')';
  const straw=[173,148,105],gold=[198,163,110],sage=[115,116,83],olive=[89,93,65];
  for(let type=0;type<16;type++){
    ink.save();ink.translate((type%4)*tile,Math.floor(type/4)*tile);
    ink.beginPath();ink.rect(1,1,tile-2,tile-2);ink.clip();
    const dry=type%4!==1, seedheads=type%4===0||type%4===2;
    const crowns=14+Math.floor(13*random());
    const roots=Array.from({length:crowns},()=>({
      x:2+188*random(),y:177+12*random(),scale:.46+.62*random(),
      extent:.62+.53*random(), shade:.73+.25*random()
    }));
    roots.sort((a,b)=>a.y-b.y);
    // Crown density and fine arching leaf tips overlap into a continuous bed.
    for(const root of roots) {
      const edge=.51+.49*Math.sin(Math.PI*root.x/tile);
      const blades=9+Math.floor(random()*10);
      for(let j=0;j<blades;j++){
        const lean=(random()-.46)*2, base=root.x+8*(random()-.5);
        const h=(29+83*random())*root.scale*(.76+.24*edge)*(type%4===1?.81:1.);
        const spread=lean*(11+40*random())*root.extent*(type%4===1?1.32:1.) + .047*h;
        const topX=base+spread,topY=root.y-h+Math.abs(spread)*.31;
        const cx=base+spread*.23,cy=root.y-h*.85;
        const width=(1.35+random()*2.1)*(.7+.39*root.scale);
        let palette=random()<.42 ? (dry?straw:sage) : (random()<.32?olive:sage);
        ink.fillStyle=color(palette,root.shade*(.68+.43*random()));
        ink.beginPath();ink.moveTo(base-width*.55,root.y);
        ink.quadraticCurveTo(cx-width*.58,cy,topX,topY);
        ink.quadraticCurveTo(cx+width*.86,cy+3,base+width*.65,root.y);ink.fill();
        if(j%4===0){
          ink.lineWidth=.63+.36*random();ink.strokeStyle=color(dry?gold:straw,.76+.26*random());
          ink.beginPath();ink.moveTo(base,root.y-1);ink.quadraticCurveTo(cx,cy,topX,topY);ink.stroke();
        }
      }
      if(!seedheads || random()<.31)continue;
      const stalks=2+Math.floor(3*random());
      for(let j=0;j<stalks;j++){
        const h=(73+76*random())*(.64+.38*root.scale)*(.68+.32*edge);
        const dx=(random()-.43)*(21+49*random());
        const sx=u=>root.x+dx*u*u,sy=u=>root.y-u*h+Math.abs(dx)*.20*u*u;
        ink.strokeStyle=color(straw,.78+.30*random());ink.lineWidth=.88+random()*.54;
        ink.beginPath();ink.moveTo(root.x,root.y);ink.quadraticCurveTo(root.x,root.y-h*.5,sx(1),sy(1));ink.stroke();
        const dir=dx<0?-1:1;
        for(let k=0;k<7;k++){
          let u=.72+.038*k,x=sx(u),y=sy(u),span=(3.15+random()*3.0)*dir;
          if(type%4===0) {
            ink.fillStyle=color(straw,.77+.35*random());ink.beginPath();ink.moveTo(x,y);
            ink.quadraticCurveTo(x+span*.77,y-.4,x+span,y+3.9);
            ink.quadraticCurveTo(x+span*.24,y+3.,x,y);ink.fill();
          } else {
            span=(random()-.5)*16.;ink.strokeStyle=color(gold,.77+.31*random());ink.lineWidth=.61;
            ink.beginPath();ink.moveTo(x,y);ink.quadraticCurveTo(x+span*.44,y-3,x+span,y-7);ink.stroke();
          }
        }
      }
    }
    ink.restore();
  }
  const texture=gl.createTexture();
  gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,texture);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL,true);
  gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,sheet);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);
  gl.generateMipmap(gl.TEXTURE_2D);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
  function shader(stage,src) {
    const sh=gl.createShader(stage);gl.shaderSource(sh,src);gl.compileShader(sh);
    if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh));return sh;
  }
  const vs=shader(gl.VERTEX_SHADER,`#version 300 es
    precision highp float;
    layout(location=0) in vec2 uv0;
    layout(location=1) in vec4 plant;
    layout(location=2) in vec2 species;
    uniform vec3 ro,rt,up,fw;
    uniform vec2 proj;
    uniform float t,scale;
    out vec2 uv,card;
    out vec3 eye;
    flat out float tileId;
    out float lighting, fade, hue, lod;
    float rangeGust(vec2 p,float t) {
    // Nested gust fronts have longer crests than widths and propagate downwind.
    vec2 w=vec2(dot(p,vec2(.90,.43)),dot(p,vec2(-.43,.90)));
    float broad=sin(w.x*.063-t*.52+.96*sin(w.y*.031+w.x*.009)+.43*sin(w.y*.075-t*.13));
    float line=sin(w.x*.337-t*2.13+1.77*sin(w.y*.078+t*.16)+.57*sin(w.x*.051-w.y*.027));
    return clamp(.44+.31*broad+.27*line,0.,1.);
}

    void main(){
      vec2 d=plant.xy-ro.xz, side=normalize(vec2(d.y,-d.x)+vec2(.00001));
      float low=.035+.34*smoothstep(17.,111.,length(d));
      float h=mix(low,1.,uv0.y);
      card=uv0;
      vec2 p=plant.xy+side*((uv0.x-.50)*plant.z);
      float gust=rangeGust(p,t);
      float flutter=sin(t*3.6+species.y*21.+dot(p,vec2(1.13,-.66)));
      float lean=(.055+.53*gust*gust+.042*flutter)*plant.w*h*h;
      p+=vec2(.91,.414)*lean;
      vec3 point=vec3(p.x,plant.w*h*(1.-.22*gust*h)-.018,p.y)-ro;
      eye=point;
      float z=dot(point,fw);
      gl_Position=vec4(dot(point,rt)*proj.x,dot(point,up)*proj.y,z-.08,z);
      float repeatCount=max(1.,plant.z/(.72+.38*species.y));
      float texels=192.*max(1./plant.w,repeatCount/plant.z);
      lod=clamp(log2(max(.25,z*texels*scale))-.18,0.,7.25);
      uv=vec2((species.y>.5?1.-uv0.x:uv0.x)*repeatCount+species.y*3.9,1.-h);
      tileId=species.x;
      float trim=.83+.21*species.y+.067*sin(plant.x*.20-plant.y*.27);
      lighting=trim*(.64+.29*h+.36*smoothstep(.23,.88,gust)*(.42+.58*h));
      hue=.23*sin(plant.x*.139+plant.y*.068)+.34*(species.y-.50);
      float distance=length(d);
      fade=(1.-smoothstep(360.,710.,distance))*(1.-.59*smoothstep(62.,265.,distance));
    }`);
  const fs=shader(gl.FRAGMENT_SHADER,`#version 300 es
    precision highp float;
    uniform sampler2D blades;
    uniform highp sampler3D cells;
    uniform vec3 ro;
    in vec2 uv,card;
    in vec3 eye;
    flat in float tileId;
    in float lighting,fade,hue,lod;
    out vec4 px;
    void main(){
      float side=min(card.x,1.-card.x);
      float edge=smoothstep(0.,.22,side);
      float heightScale=.53+.47*edge;
      float height=(1.-uv.y)/heightScale;
      if(height>1.)discard;
      float tile=mod(tileId+mod(floor(uv.x)*5.,16.),16.);
      vec2 cell=vec2(mod(tile,4.),floor(tile/4.));
      vec2 sampleUV=(cell+vec2(fract(uv.x),1.-height)*.994+.003)/4.;
      vec4 grass=textureLod(blades,sampleUV,lod);
      if(grass.a<.017)discard;
      vec3 color=grass.rgb*(vec3(1.,1.,.98)+vec3(.23,.03,-.16)*hue);
      float coverage=fade*smoothstep(.0,.135,side)*smoothstep(.0,.105,card.y);
      float denom=eye.x+.105*eye.z;
      float crossAt=(5.15-ro.x-.105*ro.z)/denom;
      if(crossAt>0.&&crossAt<1.) {
        vec3 q=ro+crossAt*eye;
        if(q.y>0.&&q.y<1.8&&length(q-ro)<510.) {
          float index=floor(q.z/6.28+.5);
          float id=textureLod(cells,(vec3(index,8.,11.)+.5)/64.,0.).r;
          float local=q.z-index*6.28-(id-.5)*.28-(id-.47)*.115*q.y;
          vec2 aa=clamp(fwidth(vec2(q.z,q.y)),vec2(.002),vec2(1.24));
          float post=clamp((.082+.052*id+.5*aa.x-abs(local))/aa.x,0.,1.);
          post*=1.-smoothstep(1.45+.27*id-aa.y*.5,1.45+.27*id+aa.y*.5,q.y);
          float span=fract(q.z/6.28),y=q.y+span*(1.-span)*.067;
          float wd=min(abs(y-.44),min(abs(y-.79),abs(y-1.17)));
          float soft=max(.0041,.57*aa.y);
          float wire=exp(-wd*wd/(soft*soft))*min(1.,.012/aa.y);
          coverage*=1.-smoothstep(.025,.76,max(post,wire)*(1.-smoothstep(225.,510.,length(q-ro))));
        }
      }
      px=vec4(color*lighting,grass.a)*coverage;
    }`);
  const program=gl.createProgram();gl.attachShader(program,vs);gl.attachShader(program,fs);
  gl.linkProgram(program);
  if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
  gl.deleteShader(vs);gl.deleteShader(fs);
  const u=Object.fromEntries(['ro','rt','up','fw','proj','t','blades','cells','scale'].map(k=>[k,gl.getUniformLocation(program,k)]));
  // Increase footprint with range, keeping genuine blade height and tile scale.
  // Each angular sector has its own VAO so a telephoto portrait draws only the visible pasture.
  const sectors=48;
  const buckets=Array.from({length:sectors},()=>[]);
  const road=z=>-.204*z+1.28*Math.sin(z*.032)+.33*Math.sin(z*.073);
  const rings=[[0,15,.42],[15,38,.89],[38,85,2.04],[85,185,4.6],[185,390,10.7],[390,715,24.2]];
  for(const [inner,outer,spacing] of rings){
    for(let iz=-outer;iz<outer;iz+=spacing)for(let ix=-outer;ix<outer;ix+=spacing){
      const x=ix+(random()-.5)*spacing,z=iz+(random()-.5)*spacing,r=Math.hypot(x,z);
      const verge=Math.abs(x-road(z));
      if(r<inner||r>=outer||verge<2.91+.12*Math.sin(z*.48))continue;
      const pocket=.53+.23*Math.sin(x*.40+z*.14)+.20*Math.sin(x*.16-z*.22);
      if(random()<.022+.075*(1-pocket))continue;
      const group=Math.floor(random()*16);
      const height=(.26+.24*random()+.15*random())*(.78+.30*pocket)*(verge<3.40?.70:1.);
      let width=Math.min(12.5,spacing)*(1.14+1.05*random())*(.88+.18*pocket);
      // Keep the moving shoulder clear and limit far patches to their side of the fence road.
      width=Math.min(width,Math.max(.10,(verge-2.80)*1.90));
      const angle=(Math.atan2(x,z)+Math.PI*2)%(Math.PI*2);
      buckets[Math.min(sectors-1,Math.floor(angle*sectors/(Math.PI*2)))].push(
        [x,z,width,height,group,random(),r]
      );
    }
  }
  const grid=[];
  for(let row=0;row<=3;row++)grid.push(0,row/3,1,row/3);
  const instances=gl.createBuffer(),mesh=gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER,mesh);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(grid),gl.STATIC_DRAW);
  const count=buckets.reduce((acc,b)=>acc+b.length,0),data=new Float32Array(count*6);
  let offset=0;
  const draws=buckets.map(bucket=>{
    bucket.sort((a,b)=>b[6]-a[6]);
    const begin=offset;
    for(const part of bucket){for(let i=0;i<6;i++)data[offset++]=part[i];}
    const vao=gl.createVertexArray();gl.bindVertexArray(vao);
    gl.bindBuffer(gl.ARRAY_BUFFER,mesh);gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0,2,gl.FLOAT,false,0,0);
    gl.bindBuffer(gl.ARRAY_BUFFER,instances);gl.enableVertexAttribArray(1);gl.enableVertexAttribArray(2);
    gl.vertexAttribPointer(1,4,gl.FLOAT,false,24,begin*4);
    gl.vertexAttribPointer(2,2,gl.FLOAT,false,24,begin*4+16);
    gl.vertexAttribDivisor(1,1);gl.vertexAttribDivisor(2,1);
    return {vao,count:bucket.length};
  });
  gl.bindVertexArray(null);gl.bindBuffer(gl.ARRAY_BUFFER,instances);gl.bufferData(gl.ARRAY_BUFFER,data,gl.STATIC_DRAW);
  return function drawRangeGrass({time,ro,right,up,forward,tanHalf,aspect}){
    gl.useProgram(program);gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,texture);
    gl.uniform1f(u.scale,2*tanHalf/Math.max(1,gl.drawingBufferHeight));
    gl.uniform1i(u.blades,0);gl.uniform1i(u.cells,1);gl.uniform1f(u.t,time);gl.uniform2f(u.proj,1/(tanHalf*aspect),1/tanHalf);
    for(const [loc,v] of [[u.ro,ro],[u.rt,right],[u.up,up],[u.fw,forward]])gl.uniform3fv(loc,v);
    gl.disable(gl.DEPTH_TEST);gl.disable(gl.CULL_FACE);gl.enable(gl.BLEND);gl.blendFunc(gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
    const heading=Math.atan2(forward[0],forward[2]);
    const horizontal=Math.hypot(forward[0],forward[2]);
    const back=horizontal-Math.abs(forward[1])*tanHalf;
    const halfView=back<=0 ? Math.PI : Math.atan2(tanHalf*(aspect+.035),back);
    const margin=.18+Math.PI/sectors;
    for(let j=0;j<sectors;j++){
      const a=(j+.50)*Math.PI*2/sectors-heading;
      if(Math.abs(Math.atan2(Math.sin(a),Math.cos(a)))<=halfView+margin){
        gl.bindVertexArray(draws[j].vao);gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,8,draws[j].count);
      }
    }
    gl.disable(gl.BLEND);gl.bindVertexArray(null);
  };
}
