'use strict';

(() => {
  const {X,Z,RIM,WALL,WALL_BOTTOM,HALF,RADIUS,CORE,AXES,FACES,PIPS,PIP_SPACING,CORNERS,EDGES,
    unit,mul,add,sub,dot,cross,clip,coreVertices,localToWorld} = RollRoom.geometry;
  const {EYE,FORWARD,cameraSlope,cameraFrame} = RollRoom.camera;
  const {colors} = RollRoom.diceCatalog;

  function canvasRenderer(canvas) {
    const ctx = canvas.getContext('2d');
    if (!ctx) return {label:'Results only', samples:1, draw() {}};
    const light = unit([-3.8,6.2,2.4]);
    function colored(rgb, shade) {
      return 'rgb('+rgb.map(x => Math.min(255,Math.round(x*shade))).join(',')+')';
    }
    return {
      label: 'Compatibility view', samples: 1,
      draw(dice, sample, now, type = 'd6') {
        const bounds = canvas.getBoundingClientRect();
        const width = Math.max(1,Math.round(bounds.width*devicePixelRatio));
        const height = Math.max(1,Math.round(bounds.height*devicePixelRatio));
        if (canvas.width !== width || canvas.height !== height) {
          canvas.width = width; canvas.height = height;
        }
        const {focal,aim} = cameraFrame(bounds.width,bounds.height,dice);
        const scale = focal*height*.5;
        const project = p => {
          const [x,y] = cameraSlope(p);
          return [width*.5+(x-aim[0])*scale,height*.5-(y-aim[1])*scale];
        };
        const polygon = points => {
          for (const [i,p] of points.entries()) {
            const [x,y] = project(p);
            if (i === 0) ctx.moveTo(x,y);
            else ctx.lineTo(x,y);
          }
          ctx.closePath();
        };
        const path = points => {
          ctx.beginPath();
          polygon(points);
        };
        const quad = (x,z,y) => [[-x,y,-z],[x,y,-z],[x,y,z],[-x,y,z]];
        ctx.fillStyle = getComputedStyle(document.documentElement).getPropertyValue('--cp-surface-soft');
        ctx.fillRect(0,0,width,height);
        ctx.save();
        path(quad(X+RIM,Z+RIM,-.32));
        ctx.shadowColor = 'rgba(23,14,10,.42)';
        ctx.shadowBlur = height*.08;
        ctx.fillStyle = '#572c18';
        ctx.fill();
        ctx.restore();
        const walls = [], faces = [];
        function visibleFace(list, points, rgb, n, pips = [], label) {
          const center = mul(points.reduce(add),1/points.length);
          if (dot(n,sub(EYE,center)) <= 0) return;
          list.push({points,rgb,n,z:dot(center,FORWARD),shade:.60+.48*Math.max(0,dot(n,light)),pips,label});
        }
        // The compatibility wall uses the collider's outer envelope, without its small roundover.
        const outer = quad(X+RIM,Z+RIM,WALL), inner = quad(X,Z,WALL);
        const bottom = quad(X+RIM,Z+RIM,WALL_BOTTOM), floor = quad(X,Z,0);
        const normals = [[0,0,-1],[1,0,0],[0,0,1],[-1,0,0]];
        for (let i=0; i<4; i++) {
          const j = (i+1)%4;
          visibleFace(walls,[outer[i],outer[j],inner[j],inner[i]],[154,88,50],AXES[1]);
          visibleFace(walls,[outer[i],outer[j],bottom[j],bottom[i]],[115,60,35],normals[i]);
          visibleFace(walls,[inner[i],inner[j],floor[j],floor[i]],[115,60,35],mul(normals[i],-1));
        }
        path(floor);
        const felt = ctx.createLinearGradient(0,height*.22,width,height*.8);
        felt.addColorStop(0,'#386e54'); felt.addColorStop(1,'#214f3a');
        ctx.fillStyle = felt; ctx.fill();
        ctx.save(); ctx.clip();
        for (const d of dice) {
          const radius = (.54+d.p[1]*.18)*height*.13;
          const [x,y] = project([d.p[0]+d.p[1]*.22,0,d.p[2]-d.p[1]*.19]);
          const shadow = ctx.createRadialGradient(x,y,0,x,y,radius);
          shadow.addColorStop(0,'rgba(8,17,12,.53)'); shadow.addColorStop(1,'rgba(8,17,12,0)');
          ctx.fillStyle = shadow; ctx.fillRect(x-radius,y-radius,radius*2,radius*2);
        }
        ctx.restore();
        for (const d of dice) {
          const ivory = [248,230,196];
          const toWorld = p => add(d.p,localToWorld(d.axes,p));
          if (d.shape) {
            for (const [i,face] of d.shape.bevelFaces.entries()) {
              if (face.polygon.length<3) continue;
              const numbered = d.shape.faces[i];
              const label = numbered && {
                center:toWorld(numbered.center), right:toWorld(add(numbered.center,mul(numbered.u,d.shape.inkSize))),
                up:toWorld(add(numbered.center,mul(numbered.v,d.shape.inkSize))), value:numbered.value
              };
              visibleFace(faces,face.polygon.map(toWorld),ivory,localToWorld(d.axes,face.n),[],label);
            }
            continue;
          }
          const vertices = coreVertices(d), coloredDie = type==='color';
          const shadeFor = (axis,sign) => coloredDie ? colors[axis+(sign<0 ? 3 : 0)].rgb : ivory;
          const blendFaces = (i,axes) => coloredDie ? axes.map(axis => shadeFor(axis,CORNERS[i][axis]))
            .reduce(add).map(channel => channel/axes.length) : ivory;
          const offsets = d.axes.map(axis => mul(axis,RADIUS));
          const bevelVertex = (i,axis) => add(vertices[i],mul(offsets[axis],CORNERS[i][axis]));
          for (let face=0; face<6; face++) {
            const a = face%3, u = (a+1)%3, v = (a+2)%3, dir = face < 3 ? 1 : -1;
            const at = (x,y) => {
              const p = [0,0,0]; p[a] = dir*HALF; p[u] = x; p[v] = y;
              return add(d.p,localToWorld(d.axes,p));
            };
            const points = [at(-CORE,-CORE),at(CORE,-CORE),at(CORE,CORE),at(-CORE,CORE)];
            const pips = (coloredDie ? [] : PIPS[FACES[face]]).map(i => {
              const x = (i%3-1)*PIP_SPACING, y = (Math.floor(i/3)-1)*PIP_SPACING;
              return Array.from({length:12},(_,k) => {
                const a = k*Math.PI/6;
                return at(x+.07*Math.cos(a),y+.07*Math.sin(a));
              });
            });
            visibleFace(faces,points,shadeFor(a,dir),mul(d.axes[a],dir),pips);
          }
          for (const [i,axis] of EDGES) {
            const j = i+(4>>axis), a = (axis+1)%3, b = (axis+2)%3;
            const n = unit(add(mul(d.axes[a],CORNERS[i][a]),mul(d.axes[b],CORNERS[i][b])));
            visibleFace(faces,[bevelVertex(i,a),bevelVertex(j,a),bevelVertex(j,b),bevelVertex(i,b)],blendFaces(i,[a,b]),n);
          }
          for (let i=0; i<CORNERS.length; i++) {
            visibleFace(faces,AXES.map((_,axis)=>bevelVertex(i,axis)),blendFaces(i,[0,1,2]),unit(sub(vertices[i],d.p)));
          }
        }
        walls.sort((a,b) => b.z-a.z);
        for (const wall of walls) {
          ctx.fillStyle = colored(wall.rgb,wall.shade);
          path(wall.points); ctx.fill();
        }
        // Each visible wall casts a clipping volume from the eye, starting at its own plane.
        const occluders = walls.map(({points,n}) => {
          const rays = points.map(p => sub(p,EYE));
          const middle = rays.reduce(add);
          const edges = rays.map((ray,i) => {
            const edge = cross(ray,rays[(i+1)%rays.length]);
            return dot(edge,middle) > 0 ? mul(edge,-1) : edge;
          });
          return {origin:points[0],n,edges};
        });
        faces.sort((a,b) => b.z-a.z);
        for (const {points,rgb,shade,pips,label} of faces) {
          ctx.save();
          for (const {origin,n,edges} of occluders) {
            let hidden = clip(points,n,origin,0);
            for (const edge of edges) {
              if (hidden.length < 3) break;
              hidden = clip(hidden,edge,EYE,0);
            }
            if (hidden.length < 3) continue;
            ctx.beginPath();
            ctx.rect(0,0,width,height);
            polygon(hidden);
            ctx.clip('evenodd');
          }
          ctx.fillStyle = colored(rgb,shade);
          path(points); ctx.fill();
          ctx.fillStyle = '#26211d';
          for (const pip of pips) { path(pip); ctx.fill(); }
          if (label) {
            const [x,y] = project(label.center), [rx,ry] = project(label.right), [ux,uy] = project(label.up);
            path(points); ctx.clip();
            ctx.transform(rx-x,ry-y,x-ux,y-uy,x,y);
            ctx.font = 'bold 1.65px sans-serif';
            ctx.textAlign = 'center';
            ctx.textBaseline = 'middle';
            ctx.fillText(label.value,0,0,1.55);
          }
          ctx.restore();
        }
      }
    };
  }

  RollRoom.canvasRenderer = canvasRenderer;
})();
