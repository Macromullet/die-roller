'use strict';

(() => {
  const {MAX,HALF,RADIUS,X,Z,WALL,RIM,ROUND_RIM,FACES,PIPS,RAILS,WALL_CENTER} = RollRoom.geometry;
  const PIP_RADIUS = .075, PIP_LIP = .024;
  const {PIP_SPACING} = RollRoom.geometry;
  const {dice,colors} = RollRoom.diceCatalog;
  const planeCapacity = Math.max(...Object.values(dice).map(d => d.shape?.planes.length ?? 0));
  const faceCapacity = Math.max(...Object.values(dice).map(d => d.sides));
  const glColor = rgb => 'vec3('+rgb.map(c => (c/255).toFixed(6)).join(',')+')';
  const numerals = [
    '111 101 101 101 111', '010 110 010 010 111', '111 001 111 100 111',
    '111 001 111 001 111', '101 101 111 001 001', '111 100 111 001 111',
    '111 100 111 101 111', '111 001 010 010 010', '111 101 111 101 111',
    '111 101 111 001 111'
  ].map(pattern => parseInt([...pattern.replaceAll(' ','')].reverse().join(''),2));

  const vertexSource = `#version 300 es
void main() {
  vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
  gl_Position = vec4(p*2.0-1.0,0.0,1.0);
}`;
  const fragmentSource = `#version 300 es
precision highp float;
uniform vec2 size, aim;
uniform vec3 centers[${MAX}];
uniform mat3 rotations[${MAX}];
uniform int count, sampleIndex;
uniform int dieMode, planeCount, faceCount;
uniform vec4 diePlanes[${planeCapacity}];
uniform vec4 labels[${faceCapacity}];
uniform vec3 labelRight[${faceCapacity}], labelUp[${faceCapacity}];
uniform float inkSize;
uniform float weight, focal;
uniform vec3 eye, forward, right, up, backdrop;
out vec4 color;

  const float H = ${HALF}, R = ${RADIUS};
  const float PIP_R = ${PIP_RADIUS};
  const float X = ${X}, Z = ${Z}, WALL = ${WALL}, RIM = ${RIM}, RR = ${ROUND_RIM};
  const float TABLE = -.322, FAR = 80.0, PI = 3.14159265;
  const vec3 LIGHT = vec3(-3.8,6.2,2.4);
  const int faces[6] = int[6](${FACES.join(',')});
  const int masks[7] = int[7](${PIPS.map(p => p.reduce((m,i) => m | 1<<i,0)).join(',')});
  const vec3 faceColors[6] = vec3[6](${colors.map(c => glColor(c.rgb)).join(',')});
  const int digits[10] = int[10](${numerals.join(',')});

struct Hit { float t; vec3 n; vec3 p; int part; };
struct Surface { vec3 base; float rough; float glaze; vec3 n; };

float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx)*.1031);
  q += dot(q,q.yzx+33.33);
  return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f*f*(3.0-2.0*f);
  return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
    mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float roundBox(vec3 p, vec3 h, float r) {
  vec3 q = abs(p)-h+r;
  return length(max(q,0.0))+min(max(q.x,max(q.y,q.z)),0.0)-r;
}
float roundRect(vec2 p, vec2 h, float r) {
  vec2 q = abs(p)-h+r;
  return length(max(q,0.0))+min(max(q.x,q.y),0.0)-r;
}
vec3 boxNormal(vec3 p, vec3 h, float r) {
  vec3 q = abs(p)-h+r, k = max(q,0.0);
  if (dot(k,k) > 1e-8) return normalize(k)*sign(p);
  if (q.x >= max(q.y,q.z)) return vec3(sign(p.x),0,0);
  if (q.y >= q.z) return vec3(0,sign(p.y),0);
  return vec3(0,0,sign(p.z));
}
float slab(vec3 o, vec3 d, vec3 h, float limit, out float farT) {
  vec3 inv = mix(vec3(-1),vec3(1),greaterThanEqual(d,vec3(0))) / max(abs(d),vec3(1e-6));
  vec3 a = (-h-o)*inv, b = (h-o)*inv;
  vec3 lo = min(a,b), hi = max(a,b);
  farT = min(min(hi.x,min(hi.y,hi.z)),limit);
  return max(.001,max(lo.x,max(lo.y,lo.z)));
}
// The bounding slab skips empty space; only bevels require several distance steps.
float roundedRay(vec3 o, vec3 d, vec3 h, float r, float limit) {
  float end;
  float t = slab(o,d,h,limit,end);
  for (int j=0; j<22; j++) {
    if (t >= end+.0002) break;
    float s = roundBox(o+d*t,h,r);
    if (s < .00024) return t;
    t += s;
  }
  return FAR;
}
void box(inout Hit best, vec3 o, vec3 d, vec3 c, vec3 h, float r, int part, bool detail) {
  float t = roundedRay(o-c,d,h,r,best.t);
  if (t >= best.t) return;
  vec3 p = o+d*t-c;
  best = Hit(t,detail ? boxNormal(p,h,r) : vec3(0),p,part);
}
int cubeAxis(vec3 p) {
  vec3 a = abs(p);
  return a.x >= max(a.y,a.z) ? 0 : (a.y >= a.z ? 1 : 2);
}
bool pipCenter(vec3 p, out int axis, out vec3 center) {
  axis = cubeAxis(p);
  int u = (axis+1)%3, v = (axis+2)%3;
  float f = sign(p[axis]);
  float spacing = ${PIP_SPACING};
  ivec2 ij = ivec2(round(vec2(p[u],p[v])/spacing));
  if (any(greaterThan(abs(ij),ivec2(1)))) return false;
  int i = faces[axis + (f < 0.0 ? 3 : 0)];
  int bit = (ij.y+1)*3+ij.x+1;
  if ((masks[i] & (1 << bit)) == 0) return false;
  center = vec3(0);
  center[axis] = f*(H+${PIP_LIP});
  center[u] = float(ij.x)*spacing;
  center[v] = float(ij.y)*spacing;
  return true;
}
float polyRay(vec3 ro,vec3 rd,float limit,out int side) {
  float lo = .001, hi = limit;
  side = -1;
  for (int j=0; j<${planeCapacity}; j++) {
    if (j>=planeCount) break;
    vec4 plane = diePlanes[j];
    float speed = dot(plane.xyz,rd), gap = plane.w-dot(plane.xyz,ro);
    if (abs(speed)<1e-6) {
      if (gap<0.0) return FAR;
    } else {
      float t = gap/speed;
      if (speed<0.0 && t>=lo) { lo=t; side=j; }
      if (speed>0.0) hi=min(hi,t);
      if (lo>hi) return FAR;
    }
  }
  return side<0 ? FAR : lo;
}
bool pipCut(vec3 o, vec3 d, inout float t, vec3 p, out vec3 n) {
  int axis;
  vec3 center;
  if (!pipCenter(p,axis,center)) return false;
  vec3 l = p-center;
  float nn = dot(l,l);
  if (nn >= PIP_R*PIP_R) return false;
  float k = dot(l,d);
  float back = -k+sqrt(max(0.0,k*k+PIP_R*PIP_R-nn));
  vec3 inner = o+d*(t+back);
  t += back;
  n = normalize(center-inner);
  return true;
}
bool exitsPip(vec3 o,vec3 d) {
  int axis;
  vec3 center;
  if (!pipCenter(o,axis,center)) return false;
  vec3 delta = o-center;
  float face = sign(center[axis]);
  if (dot(delta,delta) > PIP_R*PIP_R || d[axis]*face <= .0001) return false;
  vec3 exit = delta+d*((face*H-o[axis])/d[axis]);
  return dot(exit,exit) <= PIP_R*PIP_R;
}
Hit trace(vec3 o, vec3 d, float limit, bool detail) {
  Hit hit = Hit(limit,vec3(0),vec3(0),-1);
  float t;
  if (d.y < -.00001) {
    t = (TABLE-o.y)/d.y;
    if (t > .001 && t < hit.t) hit = Hit(t,vec3(0,1,0),o+d*t,0);
  }
  box(hit,o,d,vec3(0,-.066,0),vec3(X+.06,.066,Z+.06),.025,1,detail);
  float feltT = hit.t;
  ${RAILS.map(({center,half}) =>
    'box(hit,o,d,vec3('+center.join(',')+'),vec3('+half.join(',')+'),RR,2,detail);').join('\n  ')}
  if (detail && hit.t < feltT) {
    vec3 rimPoint = o+d*hit.t;
    hit.part = abs(rimPoint.x)-X > abs(rimPoint.z)-Z ? 3 : 2;
    hit.p = vec3(rimPoint.x,rimPoint.y-${WALL_CENTER},rimPoint.z);
  }
  for (int i=0; i<${MAX}; i++) {
    if (i >= count) break;
    vec3 dp = o-centers[i];
    float along = dot(dp,d);
    if (dot(dp,dp)-along*along > 3.0*H*H || -along+.91 < 0.0) continue;
    mat3 rotation = rotations[i], inv = transpose(rotation);
    vec3 ro = inv*dp, rd = inv*d;
    if (dieMode == 2) {
      int side;
      t = polyRay(ro,rd,hit.t,side);
      if (t<hit.t && side>=0) hit = Hit(t,rotation*diePlanes[side].xyz,ro+rd*t,side<faceCount ? 10+side : 6);
      continue;
    }
    if (dieMode==0 && !detail && max(abs(ro.x),max(abs(ro.y),abs(ro.z))) < H && exitsPip(ro,rd)) continue;
    t = roundedRay(ro,rd,vec3(H),R,hit.t);
    if (t >= hit.t) continue;
    vec3 p = ro+rd*t, n = vec3(0);
    int part = 4;
    if (detail) {
      if (dieMode==0 && pipCut(ro,rd,t,p,n)) { p = ro+rd*t; part = 5; }
      else {
        n = boxNormal(p,vec3(H),R);
        if (dieMode==1) {
          int a = cubeAxis(p);
          part = 10+a+(p[a]<0.0 ? 3 : 0);
        }
      }
    }
    if (t < hit.t) hit = Hit(t,rotation*n,p,part);
  }
  return hit;
}
vec3 sky(vec3 d) {
  vec3 skyColor = mix(vec3(.12,.094,.075),vec3(.39,.46,.54),smoothstep(-.45,1.0,d.y));
  float window = smoothstep(.83,.97,dot(d,normalize(LIGHT)));
  float fill = smoothstep(.84,.98,dot(d,normalize(vec3(3.0,5.0,-5.0))));
  return skyColor+vec3(1.25,1.08,.87)*window+vec3(.29,.40,.48)*fill;
}
Surface material(Hit h, vec3 p) {
  int id = h.part;
  if (id == 0) return Surface(pow(backdrop,vec3(2.2)),.9,0.0,h.n);
  if (id == 1) {
    vec2 g = p.xz*240.0;
    float nap = noise(g*vec2(.4,1.4))*.58 + noise(g*vec2(1.6,.6))*.42;
    float fleck = hash(floor(g*1.36));
    float velvet = noise(p.xz*8.0)*.14+noise(p.xz*34.0)*.10;
    vec3 n = normalize(h.n+vec3(nap-.5,0.0,fleck-.5)*.11);
    return Surface(vec3(.025,.107,.068)*(.63+nap*.49+velvet+fleck*.12),.86,0.0,n);
  }
  if (id == 2 || id == 3) {
    vec2 g = id == 2 ? vec2(p.x,p.z+p.y*.85) : vec2(p.z,p.x+p.y*.85);
    float warp = noise(vec2(g.x*.69,g.y*2.3))*.16+noise(g*.55)*.34;
    float across = g.y+warp;
    float rings = .5+.5*sin(across*56.0+2.6*noise(vec2(g.x*1.4,across*13.0)));
    float pore = noise(vec2(g.x*17.0,across*154.0));
    float dusk = noise(vec2(g.x*.7,across*9.0));
    float grain = .26*rings+.15*pore+dusk*.59;
    vec3 walnut = mix(vec3(.061,.021,.010),vec3(.29,.103,.038),grain);
    return Surface(walnut,.28+pore*.064,.98,h.n);
  }
  float cloud = noise(h.p.xy*13.0+h.p.z*4.6)*noise(h.p.yz*6.0);
  vec3 ivory = vec3(.82,.723,.565)*(.94+cloud*.11);
  if (id>=10 && dieMode==1) {
    return Surface(pow(faceColors[id-10],vec3(2.2)),.32,.36,h.n);
  }
  if (id>=10 && dieMode==2) {
    int face = id-10, number = int(labels[face].w);
    vec3 local = h.p-labels[face].xyz;
    vec2 g = vec2(dot(local,labelRight[face]),dot(local,labelUp[face]))/inkSize;
    int digit = number;
    if (number>=10) {
      digit = g.x<0.0 ? number/10 : number%10;
      g.x += g.x<0.0 ? .43 : -.43;
    }
    if (abs(g.x)<.37 && abs(g.y)<.62) {
      vec2 cell = (g/vec2(.74,-1.24)+.5)*vec2(3,5);
      ivec2 ij = ivec2(floor(cell));
      int bit = ij.y*3+ij.x;
      if ((digits[digit] & (1<<bit)) != 0) ivory *= .025;
    }
  }
  if (id == 5) {
    float lip = H-max(abs(h.p.x),max(abs(h.p.y),abs(h.p.z)));
    return Surface(mix(ivory,vec3(.017,.014,.011),smoothstep(.002,.011,lip)),.42,.09,h.n);
  }
  return Surface(ivory,.265,.47,h.n);
}
float directSpec(vec3 n,vec3 l,vec3 v,float rough) {
  vec3 h = normalize(l+v);
  float a = rough*rough, a2 = a*a;
  float nv = max(dot(n,v),.001), nl = max(dot(n,l),.001), nh = max(dot(n,h),.0);
  float denom = nh*nh*(a2-1.0)+1.0;
  float D = a2/(PI*denom*denom);
  float k = (rough+1.0)*(rough+1.0)*.125;
  float G = (nv/(mix(nv,1.0,k)))*(nl/(mix(nl,1.0,k)));
  float F = .04+.96*pow(1.0-max(dot(v,h),0.0),5.0);
  return min(2.0,D*G*F/(4.0*nv*nl));
}
vec3 reflectedRadiance(vec3 p,vec3 n,vec3 d,float rough) {
  vec3 r = reflect(d,n);
  Hit h = trace(p+n*.0016,r,FAR,true);
  vec3 env = sky(r);
  if (h.part == -1) return env;
  vec3 q = p+n*.0016+r*h.t;
  Surface s = material(h,q);
  float key = max(dot(h.n,normalize(LIGHT-q)),0.0);
  return mix(s.base*(.30+key*1.05),env,rough*.43);
}
float visibility(vec3 p, vec3 n, vec3 lp) {
  vec3 delta = lp-p;
  float dist = length(delta);
  return trace(p+n*.0016,delta/dist,dist,false).part < 0 ? 1.0 : 0.0;
}
float groundLight(vec2 p) {
  vec2 outside = vec2(X,Z)+RIM;
  vec2 projected = mix(p,LIGHT.xz,(WALL*.85-TABLE)/(LIGHT.y-TABLE));
  float contact = smoothstep(-.075,.20,roundRect(p,outside,RR));
  float penumbra = smoothstep(-.12,.40,roundRect(projected,outside,RR));
  return (.79+.21*contact)*(.79+.21*penumbra);
}
void main() {
  vec2 offset = vec2(0);
  if (sampleIndex > 0) offset = vec2(hash(vec2(sampleIndex,2)),hash(vec2(sampleIndex,9)))-.5;
  vec2 uv = (2.0*(gl_FragCoord.xy+offset)-size)/size.y;
  vec2 view = uv+aim*focal;
  vec3 d = normalize(forward*focal+right*view.x+up*view.y);
  Hit h = trace(eye,d,FAR,true);
  vec3 rgb = pow(backdrop,vec3(2.2));
  if (h.part == 0) {
    rgb *= groundLight((eye+d*h.t).xz)*(1.0-.12*dot(uv,uv)/4.0);
  } else if (h.part > 0) {
    vec3 p = eye+d*h.t;
    Surface s = material(h,p);
    vec3 n = s.n, v = -d;
    vec3 l = normalize(LIGHT-p);
    vec3 before = p+h.n*.0006;
    float a = float(max(0,sampleIndex));
    vec2 jitter = sampleIndex <= 0 ? vec2(.57,.74) : vec2(hash(vec2(a,31)),hash(vec2(a,17)))*2.0-1.0;
    vec3 area = vec3(jitter.x*1.16,0,jitter.y*.94);
    float shadow = visibility(before,h.n,LIGHT+area);
    if (sampleIndex >= 0) shadow = .50*(shadow+visibility(before,h.n,LIGHT-area));
    float nl = max(dot(n,l),0.0);
    float fill = max(dot(n,normalize(vec3(4.0,5.0,-4.0))),0.0);
    float ambient = .28+.16*clamp(n.y,0.0,1.0);
    float falloff = 64.0/(38.0+dot(LIGHT-p,LIGHT-p));
    vec3 direct = vec3(1.40,1.24,1.04)*shadow*nl*falloff;
    rgb = s.base*(vec3(ambient)+direct+fill*vec3(.13,.19,.24));
    if (h.part != 1) {
      rgb += vec3(1.6,1.39,1.16)*shadow*nl*directSpec(n,l,v,s.rough)*falloff;
      if (s.glaze > .2) {
        float fresnel = .076+.49*pow(1.0-max(dot(n,v),0.0),4.0);
        rgb += reflectedRadiance(p,n,d,s.rough)*fresnel*s.glaze;
      }
    }
    rgb = 1.0-exp(-rgb*1.16);
  }
  color = vec4(pow(clamp(rgb,0.0,1.0),vec3(.454545)),weight);
}`;

  RollRoom.shaders = {vertexSource,fragmentSource};
})();
