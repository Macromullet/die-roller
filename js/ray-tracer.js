'use strict';

(() => {
  const {MAX} = RollRoom.geometry;
  const {EYE,FORWARD,RIGHT,UP,cameraFrame} = RollRoom.camera;
  const {vertexSource,fragmentSource} = RollRoom.shaders;
  const {dice:catalog} = RollRoom.diceCatalog;

  function themeSurface() {
    const c = getComputedStyle(document.documentElement).getPropertyValue('--cp-surface-soft').trim();
    return [1,3,5].map(i => parseInt(c.slice(i,i+2),16)/255);
  }

  function rayTracer(canvas, gl) {
    function shader(type, source) {
      const s = gl.createShader(type);
      gl.shaderSource(s,source);
      gl.compileShader(s);
      if (!gl.getShaderParameter(s,gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(s));
      return s;
    }
    const program = gl.createProgram();
    const vert = shader(gl.VERTEX_SHADER,vertexSource), frag = shader(gl.FRAGMENT_SHADER,fragmentSource);
    gl.attachShader(program,vert);
    gl.attachShader(program,frag);
    gl.linkProgram(program);
    if (!gl.getProgramParameter(program,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(program));
    gl.deleteShader(vert);
    gl.deleteShader(frag);
    const names = ['size','aim','centers[0]','rotations[0]','count','sampleIndex','weight','focal','eye','forward','right','up','backdrop',
      'dieMode','planeCount','faceCount','diePlanes[0]','labels[0]','labelRight[0]','labelUp[0]','inkSize'];
    const uniforms = Object.fromEntries(names.map(name => [name,gl.getUniformLocation(program,name)]));
    const centers = new Float32Array(MAX*3), rotations = new Float32Array(MAX*9);
    const frame = gl.createFramebuffer(), texture = gl.createTexture();
    gl.useProgram(program);
    gl.uniform3fv(uniforms.eye,EYE);
    gl.uniform3fv(uniforms.forward,FORWARD);
    gl.uniform3fv(uniforms.right,RIGHT);
    gl.uniform3fv(uniforms.up,UP);
    gl.bindTexture(gl.TEXTURE_2D,texture);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST);
    gl.bindFramebuffer(gl.FRAMEBUFFER,frame);
    gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,texture,0);
    gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA);
    let w = 0, h = 0, scale = .88, slow = 0, previousMotion = 0, previousType;
    return {
      label: 'Ray-traced', samples: 12,
      draw(dice, sample, now, type = 'd6') {
        if (sample < 0 && previousMotion) {
          if (now-previousMotion > 25) slow++;
          else slow = Math.max(0,slow-1);
          if (slow >= 3) { scale = Math.max(.33,scale*.80); slow = 0; }
        }
        previousMotion = sample < 0 ? now : 0;
        const bounds = canvas.getBoundingClientRect();
        const {focal,aim} = cameraFrame(bounds.width,bounds.height,dice);
        const ratio = sample < 0 ? Math.min(scale,576/bounds.width) : Math.min(devicePixelRatio,1.35,1060/bounds.width);
        const width = Math.max(1,Math.round(bounds.width*ratio)), height = Math.max(1,Math.round(bounds.height*ratio));
        if (w !== width || h !== height) {
          canvas.width = w = width;
          canvas.height = h = height;
          gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA8,w,h,0,gl.RGBA,gl.UNSIGNED_BYTE,null);
          sample = Math.min(0,sample);
        }
        dice.forEach((d,i) => {
          centers.set(d.p,i*3);
          for (let j=0; j<3; j++) rotations.set(d.axes[j],i*9+j*3);
        });
        gl.bindFramebuffer(gl.FRAMEBUFFER,frame);
        gl.viewport(0,0,w,h);
        gl.uniform2f(uniforms.size,w,h);
        gl.uniform1f(uniforms.focal,focal);
        gl.uniform2fv(uniforms.aim,aim);
        gl.uniform3fv(uniforms.backdrop,themeSurface());
        gl.uniform3fv(uniforms['centers[0]'],centers);
        gl.uniformMatrix3fv(uniforms['rotations[0]'],false,rotations);
        gl.uniform1i(uniforms.count,dice.length);
        if (previousType !== type) {
          previousType = type;
          const shape = catalog[type].shape;
          gl.uniform1i(uniforms.dieMode,shape ? 2 : type==='color' ? 1 : 0);
          if (shape) {
            gl.uniform1i(uniforms.planeCount,shape.planes.length);
            gl.uniform1i(uniforms.faceCount,shape.faces.length);
            gl.uniform4fv(uniforms['diePlanes[0]'],shape.planes.flatMap(p => [...p.n,p.h]));
            gl.uniform4fv(uniforms['labels[0]'],shape.faces.flatMap(f => [...f.center,f.value]));
            gl.uniform3fv(uniforms['labelRight[0]'],shape.faces.flatMap(f => f.u));
            gl.uniform3fv(uniforms['labelUp[0]'],shape.faces.flatMap(f => f.v));
            gl.uniform1f(uniforms.inkSize,shape.inkSize);
          }
        }
        gl.uniform1i(uniforms.sampleIndex,sample);
        gl.uniform1f(uniforms.weight,1/(1+Math.max(0,sample)));
        if (sample > 0) gl.enable(gl.BLEND);
        else gl.disable(gl.BLEND);
        gl.drawArrays(gl.TRIANGLES,0,3);
        gl.bindFramebuffer(gl.READ_FRAMEBUFFER,frame);
        gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER,null);
        gl.blitFramebuffer(0,0,w,h,0,0,w,h,gl.COLOR_BUFFER_BIT,gl.NEAREST);
      }
    };
  }

  RollRoom.rayTracer = rayTracer;
})();
