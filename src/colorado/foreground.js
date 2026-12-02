// Grama and needlegrass grow in separated crowns on the dry high plains.
function makeRangeGrass(gl) {
  const tile = 192;
  const sheet = document.createElement('canvas');
  sheet.width = sheet.height = tile * 4;
  const ink = sheet.getContext('2d');
  let seed = 733621;
  const random = () => ((seed = (Math.imul(seed,1664525) + 1013904223) >>> 0) / 4294967296);
  function color(rgb, gain) {
    return 'rgb(' + rgb.map(v=>Math.round(v*gain)).join(',') + ')';
  }
  for (let cell=0; cell<16; cell++) {
    ink.save();
    ink.translate((cell%4)*tile,Math.floor(cell/4)*tile);
    ink.beginPath();
    ink.rect(1,1,tile-2,tile-2);
    ink.clip();
    const species = cell % 3;
    const cool = [103,104,79], dry = [162,137,99], lit = [198,164,120];
    // Width at the crown, arched tips and dried outer leaves distinguish the clumps.
    const bladeCount = 38 + Math.floor(random()*48);
    for(let i=0;i<bladeCount;i++) {
      let side=random()*2-1, h=36+112*Math.pow(random(),1.35), dx=side*(17+random()*65);
      const x=96+side*14+21*(random()-.5), y=188-random()*4;
      if(species===1) { h*=.78; dx*=1.26; }
      let curl=(.09+.55*random())*Math.abs(dx);
      let cx=x+dx*.15,cy=y-h*.85,ex=x+dx,ey=y-h+curl;
      let width=1.0+1.95*random();
      ink.fillStyle=color(i%3===0?dry:cool, .58+.57*random()+.15*i/bladeCount);
      ink.beginPath();ink.moveTo(x-width*.52,y);
      ink.quadraticCurveTo(cx-width*.62,cy,ex,ey);
      ink.quadraticCurveTo(cx+width*.86,cy+3,x+width*.50,y);
      ink.fill();
      if(i%5===0) {
        ink.strokeStyle=color(lit,.72+.36*random());
        ink.lineWidth=.48;ink.beginPath();ink.moveTo(x,y-1);ink.quadraticCurveTo(cx,cy,ex,ey);ink.stroke();
      }
    }
    const culms = species===1 ? 8 : 14;
    for(let j=0;j<culms;j++) {
      const x=89+random()*22, y=187;
      const h=75+91*random(), dx=(random()-.47)*(35+68*random());
      const sx=u=>x+dx*u*u, sy=u=>y-h*u+Math.abs(dx)*.26*u*u;
      ink.strokeStyle=color(dry,.71+.45*random());ink.lineWidth=.80+random()*.66;
      ink.beginPath();ink.moveTo(x,y);ink.quadraticCurveTo(x,y-h*.50,sx(1),sy(1));ink.stroke();
      ink.lineCap='round';
      if (species===0) {
        // Side-oats hang their flattened spikelets along one side of the rachis.
        const dir=dx>0 ? 1:-1;
        for(let k=0;k<9;k++){
          const u=.67+.031*k,px=sx(u),py=sy(u),len=4.9+2.3*random();
          ink.fillStyle=color(k%3?dry:lit,.76+.36*random());ink.beginPath();ink.moveTo(px,py);
          ink.quadraticCurveTo(px+dir*4.5,py-.8,px+dir*len,py+3.7);
          ink.quadraticCurveTo(px+dir*1.8,py+2.7,px,py);ink.fill();
        }
      } else {
        // Narrow seed sprays fan out from the ends of the dry culms.
        for(let k=0;k<8;k++){
          const u=.71+.026*k,px=sx(u),py=sy(u),span=(random()-.5)*(species===1?29:17);
          ink.strokeStyle=color(k%3?dry:lit,.79+.36*random());ink.lineWidth=.55+.44*random();
          ink.beginPath();ink.moveTo(px,py);ink.quadraticCurveTo(px+span*.56,py-7,px+span,py-6-10*random());ink.stroke();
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
    uniform vec3 ro,rt,up,fw;uniform vec2 proj;uniform float t;
    out vec2 uv;out float sunlight,fade;
    void main(){
      vec2 q=plant.xy-ro.xz,side=normalize(vec2(q.y,-q.x)+vec2(.00001));
      float top=uv0.y;
      vec2 p=plant.xy+side*((uv0.x-.5)*plant.z);
      float gust=.5+.5*sin(p.x*.97+p.y*.34-t*2.26+.64*sin(dot(p,vec2(.17,-.43))-t*.67));
      float fan=.045*sin(4.5*t+species.y*34.+p.y*1.5);
      p+=vec2(.23*gust+fan,.074*gust)*plant.w*top*top;
      vec3 d=vec3(p.x,plant.w*top*(1.-.069*gust*top)-.018,p.y)-ro;
      float z=dot(d,fw);
      gl_Position=vec4(dot(d,rt)*proj.x,dot(d,up)*proj.y,z-.1,z);
      float flip=species.y>.5 ? 1.-uv0.x : uv0.x;
      uv=(vec2(mod(species.x,4.),floor(species.x/4.))+vec2(flip,1.-top)*.996+.002)/4.;
      sunlight=(.74+.24*top+.14*species.y+.068*gust)*(.94+.058*sin(plant.x*.31+plant.y*.26));
      fade=1.-smoothstep(36.,73.,length(q));
    }`);
  const fs=shader(gl.FRAGMENT_SHADER,`#version 300 es
    precision mediump float;
    uniform sampler2D blades;in vec2 uv;in float sunlight,fade;out vec4 px;
    void main(){
      vec4 grass=texture(blades,uv,-.19);
      if(grass.a<.014)discard;
      px=vec4(grass.rgb*sunlight,grass.a)*fade;
    }`);
  const program=gl.createProgram();gl.attachShader(program,vs);gl.attachShader(program,fs);
  gl.linkProgram(program);
  if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
  gl.deleteShader(vs);gl.deleteShader(fs);
  const u=Object.fromEntries(['ro','rt','up','fw','proj','t','blades'].map(k=>[k,gl.getUniformLocation(program,k)]));
  const clusters=[];
  const road=z=>-.204*z+1.28*Math.sin(z*.032)+.33*Math.sin(z*.073);
  for(const [inner,outer,gap] of [[0,20,.61],[20,46,1.06],[46,76,2.08]]) {
    for(let zz=-outer;zz<outer;zz+=gap)for(let xx=-outer;xx<outer;xx+=gap){
      const x=xx+(random()-.5)*gap*.99,z=zz+(random()-.5)*gap*.99,r=Math.hypot(x,z);
      const verge=Math.abs(x-road(z));
      if(r<inner || r>outer || verge<2.91+.15*Math.sin(z*.54))continue;
      let cover=.69+.15*Math.sin(x*.42+z*.19)+.16*Math.sin(x*.96-z*.39);
      if(random()>cover)continue;
      let h=(.16+.42*Math.pow(random(),1.36))*(.83+.18*cover), width=h*(1.0+.77*random());
      if(verge<3.30)h*=.60;
      if(r>20)width*=1.20;
      clusters.push([x,z,width,h,Math.floor(random()*16),random(),r]);
    }
  }
  clusters.sort((a,b)=>b[6]-a[6]);
  const data=new Float32Array(clusters.length*6);
  clusters.forEach((clump,i)=>data.set(clump.slice(0,6),i*6));
  const vao=gl.createVertexArray();gl.bindVertexArray(vao);
  const grid=[];
  for(let k=0;k<=3;k++)grid.push(0,k/3,1,k/3);
  const mesh=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,mesh);
  gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(grid),gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);gl.vertexAttribPointer(0,2,gl.FLOAT,false,0,0);
  const instances=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,instances);
  gl.bufferData(gl.ARRAY_BUFFER,data,gl.STATIC_DRAW);
  gl.enableVertexAttribArray(1);gl.vertexAttribPointer(1,4,gl.FLOAT,false,24,0);gl.vertexAttribDivisor(1,1);
  gl.enableVertexAttribArray(2);gl.vertexAttribPointer(2,2,gl.FLOAT,false,24,16);gl.vertexAttribDivisor(2,1);
  gl.bindVertexArray(null);
  return function drawRangeGrass({time,ro,right,up,forward,tanHalf,aspect}){
    gl.useProgram(program);gl.bindVertexArray(vao);gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,texture);
    gl.uniform1i(u.blades,0);gl.uniform1f(u.t,time);gl.uniform2f(u.proj,1/(tanHalf*aspect),1/tanHalf);
    for(const [loc,v] of [[u.ro,ro],[u.rt,right],[u.up,up],[u.fw,forward]])gl.uniform3fv(loc,v);
    gl.disable(gl.DEPTH_TEST);gl.disable(gl.CULL_FACE);gl.enable(gl.BLEND);gl.blendFunc(gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
    gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,8,clusters.length);
    gl.disable(gl.BLEND);gl.bindVertexArray(null);
  };
}
