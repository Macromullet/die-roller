const assert = require('node:assert/strict');
const { test } = require('node:test');
const { AXES, HALF, MAX, RIM, WALL, X, Z, body, bodyExtent, mul } = require('./js/geometry.js');
const createPhysics = require('./js/physics.js');

const upright = [0,0,0,1];
const rollAround = (axis, angle) => [...mul(axis,Math.sin(angle/2)),Math.cos(angle/2)];

function trackImpacts() {
  const wood = [];
  const physics = createPhysics({onImpact(kind, speed) {
    if (kind === 'wood') wood.push(speed);
  }});
  return {physics, wood};
}

test('a die face spanning a rail hits its top, on all four sides', () => {
  for (const [axis,limit] of [[0,X],[2,Z]]) for (const sign of [-1,1]) {
    const {physics:{step,wallsAt,WALL_SLOP},wood} = trackImpacts();
    const position = [0,WALL+HALF+.18,0];
    position[axis] = sign*(limit+RIM/2);
    const die = body(position,upright,[0,-3,0]);
    for (let i=0; i<55; i++) {
      step([die]);
      assert.ok(die.p[1] > WALL+.48, 'die center fell through the rail');
      assert.ok(wallsAt(die).gap >= -WALL_SLOP-.00001);
    }
    assert.ok(wood.length>0, 'expected a wood impact');
  }
});

test('a fast die cannot tunnel through a wall between steps', () => {
  const {step} = createPhysics();
  for (const [axis,limit] of [[0,X],[2,Z]]) for (const sign of [-1,1]) {
    const position = [0,HALF,0], velocity = [0,0,0];
    position[axis] = sign*(limit-1);
    velocity[axis] = sign*390;
    const die = body(position,upright,velocity,[14,21,-18]);
    step([die]);
    assert.ok(sign*die.p[axis]+bodyExtent(die,axis) <= limit+.01, 'die crossed the inner wall');
    assert.ok(sign*die.v[axis] < 0, 'die did not rebound');
  }
});

test('a rolling edge grazes the inside corner without entering the wood', () => {
  const {physics:{step,wallsAt,WALL_SLOP},wood} = trackImpacts();
  const die = body([X-.95,.53,Z-1.05],rollAround(AXES[1],.62),[7,-.6,8],[5,11,-7]);
  for (let i=0; i<50; i++) {
    step([die]);
    assert.ok(wallsAt(die).gap >= -WALL_SLOP-.00001, 'solid corner overlap');
    assert.ok(die.p[0]<X && die.p[2]<Z, 'passed through the inside corner');
  }
  assert.ok(wood.length>0, 'expected a wood impact');
});

test('seeded rolls settle without rail penetration', () => {
  let seed = 12019;
  const {advance,launch,topFace,wallsAt,WALL_SLOP,DT} = createPhysics({random() {
    seed = (Math.imul(seed,1664525)+1013904223)>>>0;
    return seed / 2**32;
  }});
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
});

test('a die can clear the rim, and only the escaped die is recovered', () => {
  const {physics:{advance},wood} = trackImpacts();
  const escaping = body([X-.65,2.1,0],upright,[8,0,0]);
  const other = body([-1,HALF,0],upright);
  const state = {dice:[escaping,other],quiet:0};
  let passed = false;
  for (let i=0; i<90 && state.dice[0]===escaping; i++) {
    advance(state);
    if (state.dice[0]===escaping && escaping.p[0] > X+RIM) passed = true;
  }
  assert.ok(passed, 'the die should pass over the rim before recovery');
  assert.ok(escaping.p[0]-bodyExtent(escaping,0) > X+RIM);
  assert.equal(wood.length,0);
  assert.notEqual(state.dice[0],escaping);
  assert.equal(state.dice[1],other);
});

test('a die perched on the rail is recovered instead of being scored', () => {
  const {advance} = createPhysics();
  const perched = body([X+RIM/2,WALL+HALF,0],upright);
  const state = {dice:[perched],quiet:0};
  for (let i=0; i<240 && state.dice[0]===perched; i++) assert.equal(advance(state),false);
  assert.notEqual(state.dice[0],perched);
});
