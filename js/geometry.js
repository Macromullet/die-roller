'use strict';

const RollRoom = {};

RollRoom.geometry = (() => {
  const HALF = .52, RADIUS = .095, CORE = HALF - RADIUS;
  const X = 4.15, Z = 2.58, WALL = .58, RIM = .38, ROUND_RIM = .05, WALL_BOTTOM = -.321;

  const MAX = 5, PIP_SPACING = .218;

  const AXES = [[1,0,0], [0,1,0], [0,0,1]];
  const FACES = [3, 1, 2, 4, 6, 5];
  const PIPS = [[], [4], [0,8], [0,4,8], [0,2,6,8], [0,2,4,6,8], [0,2,3,5,6,8]];
  const add = (a,b) => [a[0]+b[0], a[1]+b[1], a[2]+b[2]];
  const sub = (a,b) => [a[0]-b[0], a[1]-b[1], a[2]-b[2]];
  const mul = (a,s) => [a[0]*s, a[1]*s, a[2]*s];
  const dot = (a,b) => a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
  const cross = (a,b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
  const unit = a => mul(a, 1 / Math.hypot(...a));
  const clamp = (x,a,b) => Math.max(a, Math.min(b,x));

  const randomBetween = (a,b,random = Math.random) => a + random() * (b-a);

  const basis = ([x,y,z,w]) => [
    [1-2*(y*y+z*z), 2*(x*y+w*z), 2*(x*z-w*y)],
    [2*(x*y-w*z), 1-2*(x*x+z*z), 2*(y*z+w*x)],
    [2*(x*z+w*y), 2*(y*z-w*x), 1-2*(x*x+y*y)]
  ];

  function body(p, q, v = [0,0,0], w = [0,0,0], shape) {
    return {p, q, v, w, axes: basis(q), rimTime:0, shape};
  }

  const CORNERS = [-1,1].flatMap(x => [-1,1].flatMap(y => [-1,1].map(z => [x,y,z])));
  const EDGES = CORNERS.flatMap((sign,i) => sign.flatMap((s,axis) => s < 0 ? [[i,axis]] : []));
  const localToWorld = (ax,p) => add(add(mul(ax[0],p[0]), mul(ax[1],p[1])), mul(ax[2],p[2]));
  const WALL_CENTER = (WALL+WALL_BOTTOM)*.5;
  const WALL_HEIGHT = (WALL-WALL_BOTTOM)*.5;
  const RAILS = [0,2].flatMap(axis => [-1,1].map(sign => {
    const center = [0,WALL_CENTER,0], half = [X+RIM,WALL_HEIGHT,Z+RIM];
    center[axis] = sign*([X,Z][axis/2]+RIM*.5);
    half[axis] = RIM*.5;
    const core = half.map(h => h-ROUND_RIM);
    const vertices = CORNERS.map(s => core.map((h,i) => center[i]+s[i]*h));
    return {center,half,core,vertices};
  }));

  function clip(poly,n,origin,limit) {
    const out = [];
    for (let i=0; i<poly.length; i++) {
      const a=poly[i], b=poly[(i+1)%poly.length];
      const da=dot(sub(a,origin),n)-limit, db=dot(sub(b,origin),n)-limit;
      if (da <= 0) out.push(a);
      if ((da <= 0) !== (db <= 0)) out.push(add(a,mul(sub(b,a),da/(da-db))));
    }
    return out;
  }

  const bodyExtent = (d,axis) => d.shape
    ? Math.max(...d.shape.vertices.map(p => Math.abs(p[0]*d.axes[0][axis]+p[1]*d.axes[1][axis]+p[2]*d.axes[2][axis])))
    : RADIUS + CORE*d.axes.reduce((s,n) => s+Math.abs(n[axis]),0);
  const coreVertices = d => CORNERS.map(c => add(d.p,localToWorld(d.axes,mul(c,CORE))));

  return {HALF,RADIUS,CORE,X,Z,WALL,RIM,ROUND_RIM,WALL_BOTTOM,WALL_CENTER,MAX,AXES,FACES,PIPS,PIP_SPACING,
    add,sub,mul,dot,cross,unit,clamp,randomBetween,basis,body,CORNERS,EDGES,localToWorld,
    RAILS,clip,bodyExtent,coreVertices};
})();

if (typeof module === 'object' && module.exports) module.exports = RollRoom.geometry;
