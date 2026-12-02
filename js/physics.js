'use strict';

(() => {
  const node = typeof module === 'object' && module.exports;
  const {HALF,RADIUS,CORE,X,Z,WALL,RIM,ROUND_RIM,WALL_BOTTOM,AXES,FACES,
    add,sub,mul,dot,cross,unit,clamp,randomBetween,basis,body,CORNERS,EDGES,localToWorld,
    RAILS,clip,bodyExtent,coreVertices} = node ? require('./geometry.js') : RollRoom.geometry;

  function createPhysics({random = Math.random, onImpact = () => {}} = {}) {
    const DT = 1 / 240, INERTIA = 6 / (2 * HALF) ** 2;

    const WALL_SLOP = .003, WALL_SKIN = .002;
    const DIE_BOUND = CORE*Math.sqrt(3)+RADIUS;

    const range = (a,b) => randomBetween(a,b,random);

    function orientation() {
      const u = random(), a = range(0, 2*Math.PI), b = range(0, 2*Math.PI);
      return [Math.sqrt(1-u)*Math.sin(a), Math.sqrt(1-u)*Math.cos(a),
        Math.sqrt(u)*Math.sin(b), Math.sqrt(u)*Math.cos(b)];
    }
    function moveBody(d, dt) {
      const [x,y,z,w] = d.q, [a,b,c] = d.w, t = dt/2;
      const q = [x+t*(a*w+b*z-c*y), y+t*(-a*z+b*w+c*x),
        z+t*(a*y-b*x+c*w), w-t*(a*x+b*y+c*z)];
      const norm = Math.hypot(...q);
      d.q = q.map(n => n/norm);
      d.axes = basis(d.q);
      d.p = add(d.p,mul(d.v,dt));
    }

    const topFace = d => {
      const up = d.axes.map(a => a[1]);
      const local = d.shape ? d.shape.faces.map(f => dot(f.n,up)) : [...up,...up.map(x => -x)];
      const face = local.indexOf(Math.max(...local));
      return {up:local[face], value:d.shape ? d.shape.faces[face].value : FACES[face], face};
    };

    function contact(a,b,p,n,depth,bounce,friction,kind,dt = DT) {
      const ra = sub(p,a.p), rb = b ? sub(p,b.p) : null;
      const u = unit(cross(n, Math.abs(n[0]) > .8 ? AXES[1] : AXES[0]));
      const v = cross(n,u);
      const mass = axis => {
        const ta = cross(ra,axis), tb = b ? cross(rb,axis) : null;
        return 1/(1+INERTIA*dot(ta,ta)+(b ? 1+INERTIA*dot(tb,tb) : 0));
      };
      const c = {a,b,ra,rb,n,u,v,mn:mass(n),mu:mass(u),mv:mass(v),jn:0,ju:0,jv:0,friction};
      const speed = dot(contactVelocity(c), n);
      const bouncing = speed < -1.3 && depth-speed*dt >= 0;
      if (bouncing) onImpact(kind, -speed);
      c.target = Math.max(depth < 0 ? depth / dt : Math.min(1.7, .19*Math.max(depth-.002,0)/dt),
        bouncing ? -bounce*speed : -Infinity);
      return c;
    }
    function contactVelocity({a,b,ra,rb}) {
      const av = add(a.v,cross(a.w,ra));
      return b ? sub(av,add(b.v,cross(b.w,rb))) : av;
    }
    function impulse({a,b,ra,rb}, j) {
      a.v = add(a.v,j);
      a.w = add(a.w,mul(cross(ra,j),INERTIA));
      if (b) {
        b.v = sub(b.v,j);
        b.w = sub(b.w,mul(cross(rb,j),INERTIA));
      }
    }
    function solve(c) {
      const {n,u,v,mu,mv} = c, old = c.jn;
      c.jn = Math.max(0, old + (c.target-dot(contactVelocity(c),n))*c.mn);
      if (c.jn !== old) impulse(c,mul(n,c.jn-old));
      const vel = contactVelocity(c);
      let ju = c.ju - mu*dot(vel,u), jv = c.jv - mv*dot(vel,v);
      const mag = Math.hypot(ju,jv), limit = c.jn*c.friction;
      if (mag > limit) { ju *= limit/mag; jv *= limit/mag; }
      if (ju !== c.ju || jv !== c.jv) impulse(c,add(mul(u,ju-c.ju),mul(v,jv-c.jv)));
      c.ju = ju; c.jv = jv;
    }

    function supportCore(d,n) {
      return d.axes.reduce((p,axis) => {
        const along = dot(axis,n);
        return Math.abs(along) < 1e-6 ? p : add(p,mul(axis,Math.sign(along)*CORE));
      }, d.p);
    }
    const worldVertices = d => d.shape.vertices.map(p => add(d.p,localToWorld(d.axes,p)));
    const worldDirections = (d, dirs) => dirs.map(p => localToWorld(d.axes,p));
    const faceDirections = d => worldDirections(d,d.shape.faces.map(f => f.n));
    const edgeDirections = d => worldDirections(d,d.shape.edgeDirs);
    function projection(vertices,n) {
      let low = Infinity, high = -Infinity;
      for (const p of vertices) {
        const x = dot(p,n);
        low = Math.min(low,x); high = Math.max(high,x);
      }
      return [low,high];
    }
    function separatingAxis(a,b,axes,radius) {
      let gap = -Infinity, normal, pa, pb;
      for (const axis of axes) {
        const sq = dot(axis,axis);
        if (sq<1e-10) continue;
        const n = mul(axis,1/Math.sqrt(sq));
        const [lo,hi]=projection(a,n), [left,right]=projection(b,n);
        const positive = lo-right >= left-hi;
        const space = (positive ? lo-right : left-hi)-radius;
        if (space>gap) {
          gap=space; normal=positive?n:mul(n,-1);
          pa=positive?lo:-hi; pb=positive?right:-left;
        }
        if (gap>.02) break;
      }
      return {gap,n:normal,pa,pb};
    }
    function supportFeature(vertices,n,at) {
      const points = vertices.filter(p => Math.abs(dot(n,p)-at)<.004);
      return {center:mul(points.reduce(add),1/points.length),count:points.length};
    }
    function polyPair(a,b,contacts) {
      const av = worldVertices(a), bv = worldVertices(b);
      const edges = edgeDirections(b);
      const axes = [...faceDirections(a),...faceDirections(b),...edgeDirections(a).flatMap(u => edges.map(v => cross(u,v)))];
      const {gap,n,pa,pb} = separatingAxis(av,bv,axes,0);
      if (gap>.012) return;
      const aa = supportFeature(av,n,pa), bb = supportFeature(bv,n,pb);
      const p = aa.count<bb.count ? aa.center : bb.count<aa.count ? bb.center : mul(add(aa.center,bb.center),.5);
      const point = add(p,mul(n,(pa+pb)*.5-dot(p,n)));
      contacts.push(contact(a,b,point,n,-gap,.46,.39,'dice'));
    }
    function pairContacts(a,b,contacts) {
      const delta = sub(a.p,b.p);
      if (dot(delta,delta) > 3.0) return;
      if (a.shape && b.shape) { polyPair(a,b,contacts); return; }
      let min = Infinity, normal, face = -1;
      const axes = [...a.axes,...b.axes,...a.axes.flatMap(u => b.axes.map(v => cross(u,v)))];
      for (let i=0; i<axes.length; i++) {
        const len = dot(axes[i],axes[i]);
        if (len < 1e-8) continue;
        const n = mul(axes[i],1/Math.sqrt(len)), separation = dot(delta,n);
        const extent = (d) => d.axes.reduce((sum,ax) => sum + CORE*Math.abs(dot(ax,n)), RADIUS);
        const depth = extent(a)+extent(b)-Math.abs(separation);
        if (depth < -.012) return;
        if (depth < min - (i >= 6 ? .003 : 0)) {
          min = depth; normal = mul(n,separation < 0 ? -1 : 1); face = i;
        }
      }
      const append = (p,depth) => contacts.push(contact(a,b,p,normal,depth,.46,.39,'dice'));
      if (face < 6) {
        const ref = face < 3 ? a : b, inc = face < 3 ? b : a, k = face%3;
        const n = face < 3 ? mul(normal,-1) : normal;
        const u = ref.axes[(k+1)%3], v = ref.axes[(k+2)%3];
        const origin = add(ref.p,mul(n,HALF));
        const j = inc.axes.reduce((best,ax,i) =>
          Math.abs(dot(ax,n)) > Math.abs(dot(inc.axes[best],n)) ? i : best,0);
        const center = add(add(inc.p,mul(inc.axes[j],-Math.sign(dot(inc.axes[j],n))*CORE)),mul(n,-RADIUS));
        const s = mul(inc.axes[(j+1)%3],CORE), t = mul(inc.axes[(j+2)%3],CORE);
        let poly = [add(add(center,s),t), add(sub(center,s),t), sub(sub(center,s),t), add(sub(center,t),s)];
        for (const axis of [u,v,mul(u,-1),mul(v,-1)]) poly = clip(poly,axis,origin,CORE+.015);
        const start = contacts.length;
        for (const p of poly) {
          const depth = dot(sub(origin,p),n);
          if (depth >= -.012) append(add(p,mul(n,depth*.5)),depth);
        }
        if (contacts.length > start) return;
      } else {
        const u = a.axes[Math.floor((face-6)/3)], v = b.axes[(face-6)%3];
        const ac = supportCore(a,mul(normal,-1)), bc = supportCore(b,normal);
        const d = sub(ac,bc), uv = dot(u,v);
        const da = dot(u,d), db = dot(v,d);
        const s = clamp((uv*db-da)/(1-uv*uv),-CORE,CORE);
        const t = clamp(db+uv*s,-CORE,CORE);
        append(mul(add(add(ac,mul(u,clamp(uv*t-da,-CORE,CORE))),add(bc,mul(v,t))),.5),min);
        return;
      }
      append(mul(add(supportCore(a,mul(normal,-1)),supportCore(b,normal)),.5),min);
    }

    const RAIL_ROUNDING = RADIUS+ROUND_RIM;
    function polyRail(d,rail,limits,shape) {
      const gap = Math.hypot(...d.p.map((p,i) => Math.max(0,Math.abs(p-rail.center[i])-limits[i]-rail.half[i])));
      if (gap>.02) return {gap};
      const vertices = shape.vertices ??= worldVertices(d);
      const axes = shape.axes ??= [...AXES,...faceDirections(d),...edgeDirections(d).flatMap(u => AXES.map(v => cross(u,v)))];
      const hit = separatingAxis(vertices,rail.vertices,axes,ROUND_RIM);
      if (hit.gap>WALL_SKIN) return hit;
      const {n,pa} = hit;
      const points = vertices.flatMap(p => {
        const depth = dot(p,n)-pa;
        if (depth>.002) return [];
        return [{p,n,gap:hit.gap+depth}];
      });
      return {...hit,points};
    }
    function railSeparation(d,rail,limits,shape) {
      if (d.shape) return polyRail(d,rail,limits,shape);
      const delta = sub(d.p,rail.center);
      const boxGap = delta.map((x,i) => Math.max(0,Math.abs(x)-limits[i]-rail.half[i]));
      const bounds = Math.hypot(...boxGap);
      if (bounds > .02) return {gap:bounds};

      const axes = [...AXES,...d.axes,...d.axes.flatMap(u => AXES.map(v => cross(u,v)))];
      let lower = -Infinity, axis;
      for (const raw of axes) {
        const lengthSq = dot(raw,raw);
        if (lengthSq < 1e-8) continue;
        const n = mul(raw,1/Math.sqrt(lengthSq)), along = dot(delta,n);
        const extent = d.axes.reduce((sum,a) => sum + CORE*Math.abs(dot(a,n)),0);
        const gap = Math.abs(along)-extent-dot(rail.core,n.map(Math.abs))-RAIL_ROUNDING;
        if (gap > lower) { lower = gap; axis = along < 0 ? mul(n,-1) : n; }
        if (lower > .02) return {gap:lower};
      }
      if (lower <= -RAIL_ROUNDING) return {gap:lower, points:[{n:axis,p:supportCore(d,mul(axis,-1)),gap:lower}]};

      // The closest points on two disjoint box cores are vertex/face or edge/edge pairs.
      const vertices = shape.vertices ??= coreVertices(d), near = [];
      let best = Infinity;
      function offer(a,b) {
        const v = sub(a,b), sq = dot(v,v);
        if (sq < best) best = sq;
        if (sq < (RAIL_ROUNDING+WALL_SKIN)**2) near.push({a,b,v,sq});
      }
      for (const v of vertices) {
        offer(v,v.map((x,i) => clamp(x,rail.center[i]-rail.core[i],rail.center[i]+rail.core[i])));
      }
      for (const v of rail.vertices) {
        const q = sub(v,d.p);
        offer(add(d.p,localToWorld(d.axes,d.axes.map(n => clamp(dot(q,n),-CORE,CORE)))),v);
      }
      for (const [i,j] of EDGES) {
        const a = vertices[i], u = d.axes[j];
        for (const [k,l] of EDGES) {
          const b = rail.vertices[k], offset = sub(a,b), uv = u[l], uu = dot(u,offset);
          const length = rail.core[l]*2, den = 1-uv*uv;
          let s = den > 1e-8 ? clamp((uv*offset[l]-uu)/den,0,2*CORE) : 0;
          const t = clamp(offset[l]+uv*s,0,length);
          s = clamp(t*uv-uu,0,2*CORE);
          const p = add(a,mul(u,s)), q = b.slice();
          q[l] += t;
          offer(p,q);
        }
      }
      const gap = Math.sqrt(best)-RAIL_ROUNDING;
      const points = [];
      for (const {a,b,v,sq} of near) {
        const distance = Math.sqrt(sq);
        if (!distance || distance-RAIL_ROUNDING > gap+.002) continue;
        const n = mul(v,1/distance);
        const p = mul(add(sub(a,mul(n,RADIUS)),add(b,mul(n,ROUND_RIM))),.5);
        points.push({n,p,gap:distance-RAIL_ROUNDING});
      }
      return {gap,points};
    }
    function wallsAt(d) {
      const limits = AXES.map((_,i) => bodyExtent(d,i)), shape = {};
      const points = [];
      let gap = Infinity;
      for (const rail of RAILS) {
        const hit = railSeparation(d,rail,limits,shape);
        gap = Math.min(gap,hit.gap);
        for (const point of hit.points ?? []) {
          if (!points.some(({p,n}) => Math.hypot(...sub(p,point.p))<.025 && dot(n,point.n)>.98)) points.push(point);
        }
      }
      return {gap,points};
    }
    function solveContacts(contacts) {
      // Alternate traversal so a multi-point contact doesn't always favor the same corner.
      for (let i=0; i<10; i++) {
        if (i%2 === 0) for (const c of contacts) solve(c);
        else for (let j=contacts.length-1; j>=0; j--) solve(contacts[j]);
      }
    }
    function moveWithRails(d, dt) {
      let remaining = dt;
      const bound = d.shape?.radius ?? DIE_BOUND;
      const rate = () => Math.hypot(...d.v)+bound*Math.hypot(...d.w);
      const reach = bound+rate()*dt;
      if ((Math.abs(d.p[0])+reach<X && Math.abs(d.p[2])+reach<Z) ||
          d.p[1]-reach>WALL || d.p[1]+reach<WALL_BOTTOM) {
        moveBody(d,dt);
        return;
      }
      let wall = wallsAt(d);
      for (let attempt=0; attempt<24 && remaining>1e-7; attempt++) {
        if (wall.points.length) {
          solveContacts(wall.points.map(({p,n,gap}) =>
            contact(d,null,p,n,-gap,.43,.32,'wood',dt)));
        }
        const speed = rate();
        if (!speed) return;
        // Distance bounds motion until contact, including the arc traveled by a spinning corner.
        const slice = Math.min(remaining,Math.max(wall.gap*.9,WALL_SLOP)/speed);
        const pose = {p:d.p,q:d.q,axes:d.axes,v:d.v,w:d.w,shape:d.shape};
        moveBody(pose,slice);
        let next = wallsAt(pose), accepted = slice;
        if (next.gap < -WALL_SLOP) {
          let lo = 0, hi = slice;
          for (let i=0; i<8; i++) {
            const mid = (lo+hi)*.5;
            Object.assign(pose,{p:d.p,q:d.q,axes:d.axes});
            moveBody(pose,mid);
            if (wallsAt(pose).gap >= -WALL_SLOP) lo = mid;
            else hi = mid;
          }
          if (lo < 1e-8) {
            if (d.shape && next.points.length) {
              // If a corner cannot advance within the slop, shed motion into the rail.
              const {n} = next.points[0];
              const speed = dot(d.v,n);
              if (speed<0) d.v = sub(d.v,mul(n,speed));
              d.w = mul(d.w,.65);
            }
            return;
          }
          accepted = lo;
          Object.assign(pose,{p:d.p,q:d.q,axes:d.axes});
          moveBody(pose,accepted);
          next = wallsAt(pose);
        }
        Object.assign(d,{p:pose.p,q:pose.q,axes:pose.axes});
        wall = next;
        remaining -= accepted;
      }
    }
    function step(dice) {
      const contacts = [];
      const felt = new Set();
      for (let i=0; i<dice.length; i++) {
        const d = dice[i];
        d.v[1] -= 18*DT;
        d.v = mul(d.v,1-.10*DT);
        d.w = mul(d.w,1-.22*DT);
        const rounding = d.shape ? 0 : RADIUS;
        for (const p of d.shape ? worldVertices(d) : coreVertices(d)) {
          const depth = rounding-p[1];
          if (depth < -.015) continue;
          if (depth >= -.003) felt.add(d);
          contacts.push(contact(d,null,sub(p,mul(AXES[1],rounding)),AXES[1],depth,.29,.55,'felt'));
        }
        for (let j=0; j<i; j++) pairContacts(d,dice[j],contacts);
      }
      solveContacts(contacts);
      for (const d of dice) {
        if (felt.has(d)) {
          // The felt dissipates energy even when the contact point isn't sliding.
          const speed = Math.hypot(...d.w);
          if (speed) d.w = mul(d.w,Math.max(0,1-1.6*DT/speed));
        }
        moveWithRails(d,DT);
      }
    }
    function launch(count,shape) {
      const dir = random() < .5 ? 1 : -1;
      return Array.from({length:count}, (_,i) => body(
        [dir*((i-(count-1)*.5)*1.37+range(-.10,.10)), range(1.45,2.20), dir*range(1.12,1.52)],
        orientation(), [dir*range(-.1,2.5),range(-1.3,.15),-dir*range(4.0,6.6)],
        [range(-14,14),range(-14,14),range(-14,14)],shape));
    }
    function dropBackIn(dice, index) {
      const spots = [[0,0],[-1.85,-.83],[1.85,.83],[-1.85,.83],[1.85,-.83],[0,1.14],[0,-1.14]];
      const [x,z] = spots.reduce((best,p) => {
        const clearance = ([px,pz]) => Math.min(...dice.map((d,i) =>
          i === index ? Infinity : (d.p[0]-px)**2+(d.p[2]-pz)**2));
        return clearance(p) > clearance(best) ? p : best;
      });
      dice[index] = body([x,range(1.47,1.68),z],orientation(),
        [range(-.62,.62),range(-.45,0),range(-.62,.62)],[range(-10,10),range(-10,10),range(-10,10)],dice[index].shape);
    }
    function advance(throwState) {
      const {dice} = throwState;
      step(dice);
      for (let i=0; i<dice.length; i++) {
        const d = dice[i], [x,y,z] = d.p;
        const escaped = Math.abs(x)-bodyExtent(d,0)>X+RIM || Math.abs(z)-bodyExtent(d,2)>Z+RIM;
        const perched = y > WALL+HALF*.5 && (Math.abs(x)>X-DIE_BOUND || Math.abs(z)>Z-DIE_BOUND) &&
          dot(d.v,d.v)<2.25 && dot(d.w,d.w)<9 && wallsAt(d).gap <= WALL_SLOP;
        d.rimTime = perched ? d.rimTime+DT : 0;
        if (d.rimTime>.26 || escaped || y<-.48) {
          dropBackIn(dice,i);
          throwState.quiet = 0;
        }
      }
      if (!dice.every(d => dot(d.v,d.v)<.010 && dot(d.w,d.w)<.030)) {
        throwState.quiet = 0;
        return false;
      }
      throwState.quiet += DT;
      if (throwState.quiet < .25 || dice.some(d => d.rimTime > 0)) return false;
      const strays = dice.filter(d => Math.abs(d.p[0]) >= X || Math.abs(d.p[2]) >= Z);
      if (strays.length) {
        for (const d of strays) dropBackIn(dice,dice.indexOf(d));
        throwState.quiet = 0;
        return false;
      }
      const tilted = dice.filter(d => topFace(d).up < .986);
      if (!tilted.length) return true;
      if (throwState.quiet >= .5) {
        for (const d of tilted) {
          d.v = [range(-.65,.65),range(2.5,3.8),range(-.65,.65)];
          d.w = [range(-7,7),range(-7,7),range(-7,7)];
        }
        throwState.quiet = 0;
      }
      return false;
    }

    return {DT,WALL_SLOP,step,advance,launch,topFace,wallsAt};
  }

  if (node) module.exports = createPhysics;
  else RollRoom.createPhysics = createPhysics;
})();
