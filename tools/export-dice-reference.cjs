'use strict';

// Development-only exporter: reads the reference without modifying it.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const root = path.resolve(__dirname, '..');
const geometry = require('../web/js/geometry.js');
const {dice, colors} = require('../web/js/dice-catalog.js');
const {topFace} = require('../web/js/physics.js')();
const manifest = JSON.parse(fs.readFileSync(path.join(root, 'fixtures/reference-manifest.json')));
for (const [file, hash] of Object.entries(manifest.files)) {
    assert.equal(crypto.createHash('sha256').update(fs.readFileSync(path.join(root, file))).digest('hex'), hash, file + ' differs from reference');
}
const cubeNormals = [[1,0,0],[0,1,0],[0,0,1],[-1,0,0],[0,-1,0],[0,0,-1]];
const normalized = q => { const length = Math.hypot(...q); return q.map(x => x / length); };
function facingUp(normal) {
    const up = [0,1,0], cosine = geometry.dot(normal, up);
    if (cosine > 1-1e-10) return [0,0,0,1];
    if (cosine < -1+1e-10) return [1,0,0,0];
    return normalized([...geometry.mul(geometry.unit(geometry.cross(normal,up)), Math.sqrt((1-cosine)/2)), Math.sqrt((1+cosine)/2)]);
}
let seed = 12019;
function random() { seed = (Math.imul(seed,1664525)+1013904223)>>>0; return seed/2**32; }
const catalog = [], cases = [];
for (const [kind, die] of Object.entries(dice)) {
    const faces = die.shape ? die.shape.faces.map(f => ({normal:f.n,value:f.value}))
        : cubeNormals.map((normal,i) => ({normal,value:geometry.FACES[i]}));
    catalog.push({kind, faces});
    function sample(id, quaternion) {
        const result = topFace(geometry.body([0,0,0],quaternion,undefined,undefined,die.shape));
        cases.push({id:kind+'/'+id,kind,quaternion,faceIndex:result.face,
            value:kind==='color' ? result.face : result.value,alignment:result.up});
    }
    faces.forEach((face,i) => sample('face-'+i, facingUp(face.normal)));
    // Uniform random orientations exercise combined rotations, not just face-up poses.
    for (let i=0;i<32;i++) {
        const u=random(), a=random()*2*Math.PI, b=random()*2*Math.PI;
        sample('rotation-'+i, normalized([Math.sqrt(1-u)*Math.sin(a),Math.sqrt(1-u)*Math.cos(a),Math.sqrt(u)*Math.sin(b),Math.sqrt(u)*Math.cos(b)]));
    }
}
const fixture = {schemaVersion:1,referenceHashes:manifest.files,quaternionOrder:'xyzw',upAxis:'+Y',seed:12019,catalog,colors,cases};
const output = JSON.stringify(fixture, null, 2) + '\n';
const destination = path.join(root, 'fixtures/dice-scoring.json');
if (process.argv.includes('--check')) assert.equal(fs.readFileSync(destination, 'utf8'), output, 'Scoring fixture is stale');
else fs.writeFileSync(destination, output);
console.log(`Processed ${catalog.length} die kinds and ${cases.length} scoring cases.`);
