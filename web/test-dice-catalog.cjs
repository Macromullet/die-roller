const assert = require('node:assert/strict');
const { test } = require('node:test');
const { dice, colors } = require('./js/dice-catalog.js');
const { body, bodyExtent, dot, cross, unit, mul } = require('./js/geometry.js');
const createPhysics = require('./js/physics.js');

function facingUp(n) {
  const y = [0,1,0], cosine = dot(n,y);
  if (cosine > 1-1e-10) return [0,0,0,1];
  if (cosine < -1+1e-10) return [1,0,0,0];
  return [...mul(unit(cross(n,y)),Math.sqrt((1-cosine)/2)),Math.sqrt((1+cosine)/2)];
}

test('all original cube colors agree with their upward face', () => {
  const {topFace} = createPhysics();
  const expected = [
    [[1,0,0],'Orange','#ff7a00'], [[0,1,0],'Pink','#ff2aa3'], [[0,0,1],'Yellow','#f5c400'],
    [[-1,0,0],'Blue','#0057ff'], [[0,-1,0],'Green','#00b341'], [[0,0,-1],'Red','#cc0000']
  ];
  assert.equal(dice.color.shape,dice.d6.shape);
  for (const [normal,name,hex] of expected) {
    const result = topFace(body([0,0,0],facingUp(normal)));
    assert.ok(result.up>.99999);
    assert.deepEqual([colors[result.face].name,colors[result.face].hex],[name,hex]);
  }
});

for (const [id,sides,corners] of [['d8',8,3],['d10',10,4],['d12',12,5],['d20',20,3]]) {
  const {shape} = dice[id];
  test(id+' numbers its primary faces and keeps them after beveling', () => {
    assert.equal(shape.faces.length,sides);
    assert.deepEqual(shape.faces.map(f=>f.value).sort((a,b)=>a-b),Array.from({length:sides},(_,i)=>i+1));
    const {topFace} = createPhysics();
    for (const [i,f] of shape.faces.entries()) {
      assert.equal(f.ids.length,corners);
      assert.ok(shape.bevelFaces[i].polygon.length>=3);
      assert.ok(shape.vertices.every(p => dot(f.n,p)<=f.h+1e-7));
      const d = body([0,0,0],facingUp(f.n),undefined,undefined,shape);
      assert.equal(topFace(d).value,f.value);
    }
  });
  test(id+' tumbles, rebounds, and settles without crossing the rails', () => {
    let seed = 12019;
    const {advance,launch,topFace,wallsAt,WALL_SLOP,DT} = createPhysics({random() {
      seed = (Math.imul(seed,1664525)+1013904223)>>>0;
      return seed/2**32;
    }});
    for (const count of [1,5]) for (let trial=0; trial<3; trial++) {
      const state = {dice:launch(count,shape),quiet:0};
      let done = false;
      for (let i=0; i<12/DT && !done; i++) {
        done = advance(state);
        for (const d of state.dice) assert.ok(wallsAt(d).gap>=-WALL_SLOP-1e-5,id+' rail penetration');
      }
      assert.ok(done,id+' did not settle');
      for (const d of state.dice) {
        const {up,value} = topFace(d);
        assert.ok(up>=.986 && value>=1 && value<=sides);
        assert.ok(d.p[1]-bodyExtent(d,1)<.025,id+' settled away from felt');
      }
    }
  });
}
