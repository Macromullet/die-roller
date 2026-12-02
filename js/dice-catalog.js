'use strict';

(() => {
  const node = typeof module === 'object' && module.exports;
  const {add,sub,mul,dot,cross,unit,clip} = node ? require('./geometry.js') : RollRoom.geometry;
  const PHI = (1+Math.sqrt(5))*.5;
  const cyclic = (x,y,z) => [[x,y,z],[z,x,y],[y,z,x]];
  const pairs = [-1,1].flatMap(a => [-1,1].map(b => [a,b]));
  const ringStep = Math.PI/5;
  const pole = 1.15, band = pole*(1-Math.cos(ringStep))/(1+Math.cos(ringStep));
  const raw = {
    d8: cyclic(1,0,0).flatMap(v => [v,mul(v,-1)]),
    d10: [[0,pole,0],[0,-pole,0],...Array.from({length:10},(_,i) =>
      [Math.cos(i*ringStep),i%2 ? -band : band,Math.sin(i*ringStep)])],
    d12: [...pairs.flatMap(([a,b]) => [-1,1].map(c => [a,b,c])),
      ...pairs.flatMap(([a,b]) => cyclic(0,a/PHI,b*PHI))],
    d20: pairs.flatMap(([a,b]) => cyclic(0,a,b*PHI))
  };
  // Color order follows the original die's +X, +Y, +Z, -X, -Y, -Z directions.
  const colors = [
    {name:'Orange',hex:'#ff7a00'}, {name:'Pink',hex:'#ff2aa3'}, {name:'Yellow',hex:'#f5c400'},
    {name:'Blue',hex:'#0057ff'}, {name:'Green',hex:'#00b341'}, {name:'Red',hex:'#cc0000'}
  ].map(c => ({...c,rgb:[1,3,5].map(i => parseInt(c.hex.slice(i,i+2),16))}));

  function makeShape(points, sides) {
    const scale = .76/Math.max(...points.map(p => Math.hypot(...p)));
    const vertices = points.map(p => mul(p,scale)), faces = [];
    for (let i=0; i<vertices.length-2; i++) for (let j=i+1; j<vertices.length-1; j++) {
      for (let k=j+1; k<vertices.length; k++) {
        const a = vertices[i], v = cross(sub(vertices[j],a),sub(vertices[k],a));
        if (dot(v,v)<1e-10) continue;
        const n = mul(unit(v),dot(v,a)<0 ? -1 : 1), h = dot(n,a);
        const gaps = vertices.map(p => dot(n,p)-h);
        if (gaps.some(gap => gap>1e-7) || faces.some(face => dot(face.n,n)>1-1e-7)) continue;
        const ids = gaps.flatMap((gap,id) => Math.abs(gap)<1e-7 ? [id] : []);
        const center = mul(ids.map(id => vertices[id]).reduce(add),1/ids.length);
        const u = unit(cross(Math.abs(n[1])>.93 ? [0,0,1] : [0,1,0],n)), w = cross(n,u);
        const angle = id => Math.atan2(dot(sub(vertices[id],center),w),dot(sub(vertices[id],center),u));
        ids.sort((a,b) => angle(a)-angle(b));
        faces.push({n,h,ids,center,u,v:w,value:0});
      }
    }
    if (faces.length !== sides) throw Error('Invalid D'+sides+' hull');
    let number = 1;
    for (const f of faces) if (!f.value) {
      f.value = number++;
      const opposite = faces.find(g => dot(f.n,g.n)<-1+1e-7);
      if (opposite) opposite.value = sides+1-f.value;
    }
    const edges = [], unique = new Set();
    for (const {ids} of faces) for (let i=0; i<ids.length; i++) {
      const a = Math.min(ids[i],ids[(i+1)%ids.length]), b = Math.max(ids[i],ids[(i+1)%ids.length]);
      if (unique.has(a+','+b)) continue;
      unique.add(a+','+b);
      edges.push([a,b]);
    }
    const edgeDirs = [];
    const planes = faces.map(f => ({n:f.n,h:f.h}));
    for (const [a,b] of edges) {
      const d = unit(sub(vertices[b],vertices[a]));
      if (!edgeDirs.some(e => Math.abs(dot(d,e))>1-1e-7)) edgeDirs.push(d);
      const adjacent = faces.filter(f => f.ids.includes(a)&&f.ids.includes(b));
      const n = unit(add(adjacent[0].n,adjacent[1].n));
      planes.push({n,h:dot(n,vertices[a])-.024});
    }
    for (const p of vertices) {
      const n = unit(p);
      planes.push({n,h:dot(n,p)-.034});
    }
    const bevelFaces = planes.map(({n,h},i) => {
      const center = mul(n,h);
      const u = unit(cross(Math.abs(n[1])>.93 ? [0,0,1] : [0,1,0],n)), v = cross(n,u);
      const corners = [[-1,-1],[1,-1],[1,1],[-1,1]].map(([a,b]) => add(center,add(mul(u,a),mul(v,b))));
      const polygon = planes.reduce((poly,p,j) => i===j ? poly : clip(poly,p.n,[0,0,0],p.h),corners);
      return {n,polygon};
    });
    const inkSize = Math.min(...faces.map(f => Math.min(...f.ids.map((id,i) => {
      const a = vertices[id], b = vertices[f.ids[(i+1)%f.ids.length]];
      return Math.hypot(...cross(sub(b,a),sub(f.center,a)))/Math.hypot(...sub(b,a));
    }))))*.91;
    return {vertices,faces,edgeDirs,planes,bevelFaces,inkSize,radius:.76};
  }
  const dice = {
    d6:{label:'D6',sides:6}, color:{label:'Colors',sides:6},
    ...Object.fromEntries(Object.entries(raw).map(([id,points]) => {
      const sides = Number(id.slice(1));
      return [id,{label:id.toUpperCase(),sides,shape:makeShape(points,sides)}];
    }))
  };
  const catalog = {dice,colors};
  if (node) module.exports = catalog;
  else RollRoom.diceCatalog = catalog;
})();
