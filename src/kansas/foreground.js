// Cutout clusters allow thousands of seed heads to retain their fine awns at a distance.
// The atlas is painted once from quadratic curves. Its mipmaps integrate the narrow stems.
function makeWheat(gl) {
  function shader(type, source) {
    const s = gl.createShader(type);
    gl.shaderSource(s, source);
    gl.compileShader(s);
    return s;
  }
  const vs = shader(gl.VERTEX_SHADER, `#version 300 es
    precision highp float;
    layout(location = 0) in vec2 corner;
    layout(location = 1) in vec4 clump;
    layout(location = 2) in vec2 variation;
    uniform vec3 ro, cameraRight, cameraUp, cameraForward;
    uniform vec2 projection;
    uniform float time, detailRange;
    out highp vec2 tuftUV;
    flat out highp vec2 plantTile;
    out highp vec2 planting;
    out float lighting, fade;
    out vec3 aerialLight;
    out highp vec3 eyeDelta;
    void main() {
      vec2 offset = clump.xy - ro.xz;
      float distanceXZ = length(offset);
      vec2 lateral = vec2(offset.y, -offset.x) / max(0.1,distanceXZ);
      float h = corner.y;
      vec2 pos = clump.xy + lateral * ((corner.x - 0.5) * clump.z);
      planting=pos;
      float front = sin(dot(pos,vec2(0.31,0.125)) - time * 1.47);
      float gust = smoothstep(-0.70,0.88, front + 0.43 * sin(dot(pos,vec2(0.151,-0.21)) - time*0.83));
      float flutter = sin(time * 3.1 - dot(pos,vec2(1.17,-0.34)) + variation.y * 13.0);
      float bend = (0.065 + 0.31 * gust + 0.035 * flutter) * clump.w;
      pos += vec2(bend, 0.28*bend + 0.023*flutter) * (h*h);
      vec3 p = vec3(pos.x, h*clump.w*(1.0-0.14*gust*h) - 0.028, pos.y) - ro;
      eyeDelta = p;
      float z = dot(p,cameraForward);
      gl_Position = vec4(dot(p,cameraRight)*projection.x, dot(p,cameraUp)*projection.y, z-0.15, z);
      float tileId = variation.x;
      float tx = variation.y > 0.5 ? 1.0 - corner.x : corner.x;
      // A wide stand contains multiple metre-wide tufts. Keeping their scale fixed
      // preserves the narrow ears when the observer uses a longer lens.
      float tuftCount=tileId<12.0?max(1.0,floor(clump.z/1.13+0.5)):1.0;
      tuftUV=vec2(tx*tuftCount,1.0-h);
      float roadX=.16*clump.y+.65*sin(clump.y*.044)+.22*sin(clump.y*.138);
      plantTile=vec2(tileId,float(tileId<12. && abs(clump.x-roadX)<4.1+.65*clump.z));
      float fieldTone = 0.96 + 0.055*sin(dot(pos,vec2(0.23,0.13))) + 0.033*sin(dot(pos,vec2(-0.17,0.06)));
      lighting = fieldTone * (0.76 + 0.20 * variation.y + 0.13 * gust) * (0.78 + h * 0.22);
      fade = 1.0-smoothstep(detailRange*.68,detailRange,distanceXZ);
      float haze=(1.0-exp(-distanceXZ*.0019))*.67;
      float west=smoothstep(-.2,.9,dot(offset,vec2(-.87,.15))/max(.1,distanceXZ));
      aerialLight=haze*mix(vec3(.285,.301,.267),vec3(.518,.493,.360),west);
      lighting*=1.-haze;
    }`);
  const fs = shader(gl.FRAGMENT_SHADER, `#version 300 es
    precision mediump float;
    uniform sampler2D wheatAtlas;
    uniform highp vec3 ro;
    in highp vec3 eyeDelta;
    in highp vec2 tuftUV;
    flat in highp vec2 plantTile;
    in highp vec2 planting;
    in float lighting,fade;
    in vec3 aerialLight;
    out vec4 outColor;
    void main() {
      highp float tile=plantTile.x;
      if(tile<12.) tile=mod(tile+floor(tuftUV.x)*5.,12.);
      highp vec2 local=vec2(fract(tuftUV.x),tuftUV.y);
      highp vec2 uv=(vec2(mod(tile,4.),floor(tile/4.))+local*.998+.001)*.25;
      // Take the gradients before wrapping the tuft UV. This retains proper mip
      // filtering at every join without blending the atlas into a flat strip.
      vec4 c=textureGrad(wheatAtlas,uv,dFdx(tuftUV)*.2495,dFdy(tuftUV)*.2495);
      highp vec2 slope=eyeDelta.xy*sign(eyeDelta.z)/max(.04,abs(eyeDelta.z));
      highp vec2 angularPixel=fwidth(slope);
      if(c.a<.012) discard;
      float coverage=fade;
      if(plantTile.y>.5) {
        highp float roadX=.16*planting.y+.65*sin(planting.y*.044)+.22*sin(planting.y*.138);
        coverage*=smoothstep(3.20,3.54,abs(planting.x-roadX));
      }
      // The projected shaft centres lie on a straight line. Solve its crossing
      // once to find the closest pole, then test that shaft at its actual depth.
      highp float across=eyeDelta.x-.16*eyeDelta.z-.0073*eyeDelta.y;
      if(abs(eyeDelta.z)>15. && across>3.90) {
        highp float lineDepth=(5.1+.16*ro.z+.0073*ro.y-ro.x)/across;
        highp float lineZ=ro.z+eyeDelta.z*lineDepth;
        highp float poleZ=18.+43.*floor((lineZ-18.)/43.+.5);
        highp float depth=(poleZ-ro.z)/eyeDelta.z;
        highp vec2 crossPoint=ro.xy+eyeDelta.xy*depth;
        highp float x=crossPoint.x-(5.1+poleZ*.16+.0073*crossPoint.y);
        highp float radius=.116-.0036*crossPoint.y;
        highp float feather=max(.008,abs(poleZ-ro.z)*(angularPixel.x+.0073*angularPixel.y));
        if(depth>0. && depth<1. && crossPoint.y>0.)
          coverage*=1.-clamp((radius+.5*feather-abs(x))/feather,0.,1.);
      }
      outColor=vec4(c.rgb*lighting+c.a*aerialLight,c.a)*coverage;
    }`);
  const program = gl.createProgram();
  gl.attachShader(program,vs); gl.attachShader(program,fs); gl.linkProgram(program);
  let seed = 376013;
  const random = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  };
  const atlas = document.createElement('canvas');
  const tile = 256, grid = 4;
  atlas.width = atlas.height = tile * grid;
  const ctx = atlas.getContext('2d');
  const tint = (rgb, light) => 'rgb(' + rgb.map(c => Math.round(c * light)).join(',') + ')';

  // Reuse the fine outlines of an ear. Each stalk has its own angle, scale and light.
  const spikelets = [new Path2D(),new Path2D()], awns = new Path2D();
  for (let i = 0; i < 10; ++i) {
    const side = i % 2, y = -1.6*i;
    const w = (side ? 1 : -1)*(1.5+1.5*Math.sin(Math.PI*i/10));
    const path = spikelets[side];
    path.moveTo(0,y+1.2);
    path.quadraticCurveTo(w,y,w*1.13,y-4.4);
    path.quadraticCurveTo(.2*w,y-3,0,y+1.2);
    awns.moveTo(w,y-3.1);
    awns.lineTo(w*(1.65+.2*Math.sin(i*2.4)),y-9-1.7*Math.sin(i*1.9));
  }

  for (let k = 0; k < grid * grid; ++k) {
    ctx.save();
    ctx.translate((k % grid) * tile, Math.floor(k / grid) * tile);
    ctx.beginPath();
    ctx.rect(2, 2, tile - 4, tile - 4);
    ctx.clip();
    ctx.lineCap = 'round';
    // Four atlas cells carry shorter, green roadside grasses with flexible blade tips.
    if (k >= 12) {
      for (let blade = 0; blade < 53; ++blade) {
        let x = 25 + random()*204, y = 251 + random()*6;
        let h = 50 + 161*Math.pow(random(),1.4);
        let dx = (random()-0.48)*(50+0.37*h);
        ctx.beginPath();
        ctx.moveTo(x-1.4,y);
        ctx.quadraticCurveTo(x+0.08*dx,y-0.72*h,x+dx,y-h+0.30*Math.abs(dx));
        ctx.quadraticCurveTo(x+0.17*dx+2,y-0.61*h,x+2,y);
        ctx.fillStyle = tint(blade%4 ? [94,99,52] : [140,133,74],0.58+0.50*random());
        ctx.fill();
      }
      ctx.restore();
      continue;
    }
    for (let j = 0; j < 29; ++j) {
      let root = 29 + random() * 198;
      let base = 254 - random() * 5;
      let height = (0.66 + 0.32 * random()) * (0.92 + 0.08 * Math.sin(Math.PI * root / tile)) * 219;
      let bow = (random() - 0.5) * 58;
      const sx = u => root + bow * u * u;
      const sy = u => base - height * u;
      let light = (0.47 + 0.48 * (j / 29) + 0.26 * random());
      let green = random() < 0.31;
      let shaft = green ? [105, 108, 58] : [132, 117, 72];
      ctx.strokeStyle = tint(shaft, light);
      ctx.lineWidth = 0.85 + random() * 0.50;
      ctx.beginPath();
      ctx.moveTo(sx(0), sy(0));
      ctx.quadraticCurveTo(root, base - 0.5 * height, sx(1), sy(1));
      ctx.stroke();
      // Lanceolate leaves twist at the midrib and droop at the tips.
      for (let leaf = 0; leaf < 3; ++leaf) {
        let u = 0.12 + leaf * 0.20 + random() * 0.10;
        let px = sx(u), py = sy(u);
        let dir = random() < 0.5 ? -1 : 1;
        let span = dir * (13 + random() * 25) * (1.13 - 0.50 * u);
        let rise = 16 + random() * 22, droop = rise * (0.4 + random() * 0.80);
        ctx.beginPath();
        ctx.moveTo(px, py);
        ctx.quadraticCurveTo(px + span * 0.48, py - rise, px + span, py - rise + droop);
        ctx.quadraticCurveTo(px + span * 0.60, py - rise + 5.5, px, py);
        ctx.fillStyle = tint(green ? [99,105,52] : [126,114,67], light * (0.73 + random() * 0.25));
        ctx.fill();
      }
      // Alternating paired spikelets on a slightly declined ear and tapered pale awns.
      let x = sx(1), y = sy(1);
      let headLength = 12 + random() * 8;
      let angle = 2.0 * bow / height + (random() - 0.5) * 0.28;
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(angle);
      ctx.strokeStyle = tint([172,147,91],light);
      ctx.lineWidth = 1.45;
      ctx.beginPath(); ctx.moveTo(0,1); ctx.lineTo(0,-headLength); ctx.stroke();
      ctx.scale(1,headLength/16);
      const grain = green ? [146,135,76] : [176,148,86];
      ctx.fillStyle = tint(grain,light*0.88);
      ctx.fill(spikelets[0]);
      ctx.fillStyle = tint(grain,light*1.10);
      ctx.fill(spikelets[1]);
      ctx.strokeStyle = tint([186,163,111],light);
      ctx.lineWidth = 0.61;
      ctx.stroke(awns);
      // Advance past the original individual spikelet variations to preserve the planting pattern.
      for(let advance = 0; advance < 30; ++advance) random();
      ctx.restore();
    }
    ctx.restore();
  }
  if (!gl.getProgramParameter(program,gl.LINK_STATUS)) throw new Error([vs,fs].map(sh=>gl.getShaderInfoLog(sh)).join("\n") || gl.getProgramInfoLog(program));
  gl.deleteShader(vs); gl.deleteShader(fs);
  const uniforms = {};
  for (const name of ['ro','cameraRight','cameraUp','cameraForward','projection','time','detailRange','wheatAtlas'])
    uniforms[name] = gl.getUniformLocation(program,name);
  const tex = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, tex);
  const oldPremultiply = gl.getParameter(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL);
  const oldFlip = gl.getParameter(gl.UNPACK_FLIP_Y_WEBGL);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
  gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,atlas);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, oldPremultiply);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, oldFlip);
  gl.generateMipmap(gl.TEXTURE_2D);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
  const clusters = [];
  function plantRing(inner,outer,spacing) {
    for (let v = -outer; v < outer; v+=spacing) {
      for (let u = -outer; u < outer; u+=spacing) {
        let z = v + spacing * random(), x = u + spacing * random();
        let r = z*z + x*x;
        if (r >= outer*outer || r < inner*inner) continue;
        let roadX = 0.16*z + 0.65*Math.sin(z*0.044) + 0.22*Math.sin(z*0.138);
        let roadDistance = Math.abs(x - roadX);
        if (roadDistance < 3.48 + 0.10 * Math.sin(z*0.43)) continue;
        const edge = Math.min(1, (roadDistance - 3.35) / 0.6);
        const h = (0.88 + 0.30*random() + 0.04*Math.sin(z*0.71 + x*0.34)) * (0.89 + 0.11*edge);
        let w = spacing * (1.67 + random()*0.57);
        clusters.push([x,z,w,h,Math.floor(random()*12),random(),r]);
      }
    }
  }
  for (const ring of [[0,11,.51],[11,23,.74],[23,43,1.18],[43,67,2.05],[67,88,2.95]])
    plantRing(...ring);
  for (let side of [-1,1]) {
    for (let z = -54; z <= 54; z += 0.12+0.36*random()) {
      const roadX = 0.16*z + 0.65*Math.sin(z*0.044) + 0.22*Math.sin(z*0.138);
      const x = roadX + side*(2.59+0.78*random()+0.09*Math.sin(z*0.91));
      const height = 0.12 + random()*0.22 + 0.05*Math.sin(z*1.18);
      clusters.push([x,z,0.22+0.39*random(),height,12+Math.floor(random()*4),random(),z*z+x*x]);
    }
  }
  // Plant these after the verge to preserve the seeded near field. The last
  // ring ends before the 292 m farmstead; the shaded canopy continues beyond.
  for (const ring of [[88,135,3.65],[135,193,5.10],[193,258,6.70]])
    plantRing(...ring);
  clusters.sort((a,b) => b[6]-a[6]);
  const instanceData = new Float32Array(clusters.length*6);
  clusters.forEach((c,i) => { c.pop(); instanceData.set(c,i*6); });
  const visible = new Float32Array(instanceData.length);
  let lastView, visibleCount = 0;
  const vertices = [];
  for (let row = 0; row < 5; ++row) {
    vertices.push(0,row/4,1,row/4);
  }
  const vao = gl.createVertexArray();
  gl.bindVertexArray(vao);
  const mesh = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER,mesh);
  gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(vertices),gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0,2,gl.FLOAT,false,0,0);
  const instances = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER,instances);
  gl.bufferData(gl.ARRAY_BUFFER,instanceData.byteLength,gl.DYNAMIC_DRAW);
  gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1,4,gl.FLOAT,false,24,0);
  gl.vertexAttribDivisor(1,1);
  gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2,2,gl.FLOAT,false,24,16);
  gl.vertexAttribDivisor(2,1);
  gl.bindVertexArray(null);
  return function drawWheat({time,ro,right,up,forward,tanHalf,aspect}) {
    // Keep distance ordering within a generously padded frustum. Rebuild on material
    // camera changes so nearby stalks, zoom-outs and vertical views stay continuous.
    const width = tanHalf*aspect;
    const focalPixels=gl.drawingBufferHeight/(2*tanHalf);
    // A 9 cm ear is about one pixel long at the outermost resolved distance.
    const detailRange=Math.max(88,Math.min(258,.104*focalPixels));
    const viewKey = [Math.atan2(forward[0],forward[2])*32, Math.asin(forward[1])*32,
                     width*42,tanHalf*40,ro[2],detailRange/8].map(Math.floor).join('/');
    if (viewKey !== lastView) {
      lastView = viewKey;
      let written = 0;
      const rangeSquared=(detailRange+9)*(detailRange+9);
      for (let i = 0; i < instanceData.length; i += 6) {
        const x=instanceData[i]-ro[0], z=instanceData[i+1]-ro[2], y=0.5*instanceData[i+3]-ro[1];
        if(x*x+z*z>rangeSquared)continue;
        const depth=x*forward[0]+y*forward[1]+z*forward[2];
        const radius=instanceData[i+2]*0.5+2.1;
        if (depth < -radius) continue;
        const padding=radius+.066*(Math.abs(x)+Math.abs(z)+2);
        if (Math.abs(x*right[0]+y*right[1]+z*right[2]) > width*depth+padding*(1+width)) continue;
        if (Math.abs(x*up[0]+y*up[1]+z*up[2]) > tanHalf*depth+padding*(1+tanHalf)) continue;
        for (let c = 0; c < 6; c++) visible[written++] = instanceData[i+c];
      }
      visibleCount = written/6;
      gl.bindBuffer(gl.ARRAY_BUFFER,instances);
      if (written) gl.bufferSubData(gl.ARRAY_BUFFER,0,visible,0,written);
    }
    gl.useProgram(program);
    gl.bindVertexArray(vao);
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D,tex);
    gl.uniform1i(uniforms.wheatAtlas,0);
    for (const [location, vector] of [[uniforms.ro,ro],[uniforms.cameraRight,right],[uniforms.cameraUp,up],[uniforms.cameraForward,forward]])
      gl.uniform3fv(location,vector);
    gl.uniform1f(uniforms.time,time);
    gl.uniform1f(uniforms.detailRange,detailRange);
    gl.uniform2f(uniforms.projection,1/(tanHalf*aspect),1/tanHalf);
    gl.disable(gl.CULL_FACE);
    gl.disable(gl.DEPTH_TEST);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE,gl.ONE_MINUS_SRC_ALPHA);
    gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,vertices.length/2,visibleCount);
    gl.disable(gl.BLEND);
    gl.bindVertexArray(null);
  };
}

// Seed husks lifted from the field margin. Project tiny tumbling silhouettes
// through the same lens as the land, using a finite, fading windward volume.
function makeChaff(gl) {
  const program = gl.createProgram();
  const sources = [`#version 300 es
  precision highp float;
  uniform float t;
  uniform vec3 ro,rt,up,fw;
  uniform vec2 lens;
  out vec4 shade;
  out vec2 shapeUV;
  flat out float shape;
  float hash(float n){ return fract(sin(n*17.529+1.61)*14872.217); }
  void main(){
    float seed=float(gl_InstanceID)+1.;
    float age=fract(t*(.080+.046*hash(seed))+hash(seed+34.));
    float fade=smoothstep(0.,.13,age)*(1.-smoothstep(.78,1.,age));
    float drift=(age-.5)*34.;
    vec3 p=vec3(drift+sin(age*13.+seed)*.46,
        .45+hash(seed+13.)*.57+sin(age*3.14159)*pow(hash(seed+54.),2.)*2.3,
        (hash(seed+45.)-.5)*39.+drift*.28+sin(t*.94+seed)*.22);
    vec2 v=vec2(dot(p-ro,rt),dot(p-ro,up));
    float z=dot(p-ro,fw);
    shape=hash(seed+4.);
    float phase=t*(1.4+hash(seed)*2.1)+seed;
    float wind=sin(.31*p.x+.125*p.z-1.47*t)+.43*sin(.151*p.x-.21*p.z-.83*t);
    fade*=smoothstep(-.79,.83,wind)*smoothstep(.72,2.25,z);
    shapeUV=vec2((gl_VertexID%2)*2-1,(gl_VertexID/2)*2-1);
    vec2 along=normalize(vec2(.7+.3*cos(phase),sin(phase)))*(.010+.020*pow(shape,1.5));
    vec2 across=vec2(-along.y,along.x)*(.09+.21*(1.-shape)*abs(cos(phase*.89)));
    v+=along*shapeUV.x+across*shapeUV.y;
    gl_Position=vec4(v*lens,z-.12,z);
    shade=vec4(mix(vec3(.24,.22,.132),vec3(.59,.50,.28),.5+.5*cos(phase)),.63*fade);
  }`,`#version 300 es
  precision mediump float;
  in vec4 shade;
  in vec2 shapeUV;
  flat in float shape;
  out vec4 color;
  void main(){
    float u=shapeUV.x, bend=shape>.57?.22*u*u:-.18*u;
    float width=mix(sqrt(max(0.,1.-u*u)),.84*(1.-.68*abs(u)),shape);
    float edge=width-abs(shapeUV.y-bend);
    float footprint=max(.03,fwidth(edge));
    color=vec4(shade.rgb,shade.a*clamp(.5+edge/footprint,0.,1.));
  }`];
  sources.forEach((source,i)=>{
    const s=gl.createShader(i?gl.FRAGMENT_SHADER:gl.VERTEX_SHADER);
    gl.shaderSource(s,source);gl.compileShader(s);
    if(!gl.getShaderParameter(s,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(s));
    gl.attachShader(program,s);gl.deleteShader(s);
  });
  gl.linkProgram(program);
  if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
  const u=Object.fromEntries(['t','ro','rt','up','fw','lens'].map(k=>[k,gl.getUniformLocation(program,k)]));
  return (c,t)=>{
    gl.useProgram(program);
    gl.uniform1f(u.t,t);
    gl.uniform3fv(u.ro,c.ro);gl.uniform3fv(u.rt,c.right);gl.uniform3fv(u.up,c.up);gl.uniform3fv(u.fw,c.forward);
    gl.uniform2f(u.lens,1/(c.tanHalf*c.aspect),1/c.tanHalf);
    gl.enable(gl.BLEND);gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA);
    gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,4,34);
    gl.disable(gl.BLEND);
  };
}
