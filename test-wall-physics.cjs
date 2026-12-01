const assert = require('node:assert/strict');
const fs = require('node:fs');
const { join } = require('node:path');
const { test } = require('node:test');

const html = fs.readFileSync(join(__dirname,'index.html'),'utf8');
const script = html.slice(html.indexOf("'use strict';",html.indexOf('</main>')),html.lastIndexOf('</script>'));
const physics = script.slice(0,script.indexOf('const EYE'));
const run = code => new Function('document', 'assert', 'Math', physics + `
  let impacts = 0;
  const impact = kind => { if (kind === 'wood') impacts++; };
  const extent = (d,axis) => RADIUS + CORE*d.axes.reduce((s,n)=>s+Math.abs(n[axis]),0);
  const upright = [0,0,0,1];
  const rollAround = (axis, angle) => [...mul(axis,Math.sin(angle/2)),Math.cos(angle/2)];
  ` + code)({getElementById(){}}, assert, Object.create(Math));

test('a die face spanning a rail hits its top, on all four sides', () => run(`
  for (const [axis,limit] of [[0,X],[2,Z]]) for (const sign of [-1,1]) {
    impacts = 0;
    const position = [0,WALL+HALF+.18,0];
    position[axis] = sign*(limit+RIM/2);
    const die = body(position,upright,[0,-3,0]);
    for (let i=0; i<55; i++) {
      step([die]);
      assert.ok(die.p[1] > WALL+.48, 'die center fell through the rail');
      assert.ok(wallsAt(die).gap >= -WALL_SLOP-.00001);
    }
    assert.ok(impacts>0, 'expected a wood impact');
  }
`));

test('a fast die cannot tunnel through a wall between steps', () => run(`
  for (const [axis,limit] of [[0,X],[2,Z]]) for (const sign of [-1,1]) {
    const position = [0,HALF,0], velocity = [0,0,0];
    position[axis] = sign*(limit-1);
    velocity[axis] = sign*390;
    const die = body(position,upright,velocity,[14,21,-18]);
    step([die]);
    assert.ok(sign*die.p[axis]+extent(die,axis) <= limit+.01, 'die crossed the inner wall');
    assert.ok(sign*die.v[axis] < 0, 'die did not rebound');
  }
`));

test('a rolling edge grazes the inside corner without entering the wood', () => run(`
  const die = body([X-.95,.53,Z-1.05],rollAround(AXES[1],.62),[7,-.6,8],[5,11,-7]);
  for (let i=0; i<50; i++) {
    step([die]);
    assert.ok(wallsAt(die).gap >= -WALL_SLOP-.00001, 'solid corner overlap');
    assert.ok(die.p[0]<X && die.p[2]<Z, 'passed through the inside corner');
  }
  assert.ok(impacts>0, 'expected a wood impact');
`));

test('seeded rolls settle without rail penetration', () => run(`
  let seed = 12019;
  Math.random = () => {
    seed = (Math.imul(seed,1664525)+1013904223)>>>0;
    return seed / 2**32;
  };
  for (let count=1; count<=MAX; count++) for (let trial=0; trial<10; trial++) {
    const state = {dice:launch(count),quiet:0};
    let done = false;
    for (let i=0; !done && i<15/DT; i++) {
      done = advance(state);
      for (const d of state.dice) {
        assert.ok(wallsAt(d).gap >= -WALL_SLOP-.00001, 'seeded roll entered the rail');
      }
    }
    assert.ok(done, 'throw did not settle: '+count+' dice, trial '+trial);
    for (const d of state.dice) {
      assert.ok(topFace(d).up >= .986 && topFace(d).value>=1 && topFace(d).value<=6);
      assert.ok(Math.abs(d.p[0])<X && Math.abs(d.p[2])<Z);
    }
  }
`));

test('a die can clear the rim, and only the escaped die is recovered', () => run(`
  const escaping = body([X-.65,2.1,0],upright,[8,0,0]);
  const other = body([-1,HALF,0],upright);
  const state = {dice:[escaping,other],quiet:0};
  let passed = false;
  for (let i=0; i<90 && state.dice[0]===escaping; i++) {
    advance(state);
    if (state.dice[0]===escaping && escaping.p[0] > X+RIM) passed = true;
  }
  assert.ok(passed, 'the die should pass over the rim before recovery');
  assert.ok(escaping.p[0]-extent(escaping,0) > X+RIM);
  assert.equal(impacts,0);
  assert.notEqual(state.dice[0],escaping);
  assert.equal(state.dice[1],other);
`));

test('a die perched on the rail is recovered instead of being scored', () => run(`
  const perched = body([X+RIM/2,WALL+HALF,0],upright);
  const state = {dice:[perched],quiet:0};
  for (let i=0; i<240 && state.dice[0]===perched; i++) assert.equal(advance(state),false);
  assert.notEqual(state.dice[0],perched);
`));
