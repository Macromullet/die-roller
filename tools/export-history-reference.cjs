'use strict';

const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '..');
const manifest = JSON.parse(fs.readFileSync(path.join(root, 'fixtures/reference-manifest.json')));
for (const [file, hash] of Object.entries(manifest.files)) {
    assert.equal(crypto.createHash('sha256').update(fs.readFileSync(path.join(root, file))).digest('hex'), hash, file + ' differs from reference');
}
const app = fs.readFileSync(path.join(root, 'web/js/app.js'), 'utf8');
const start = app.indexOf("  const storageKey = 'roll-room.history.v1';");
const end = app.indexOf('  const total = values =>', start);
assert.ok(start >= 0 && end > start, 'History loader boundaries changed');
// Execute the actual, unchanged loader excerpt, not a second implementation of it.
const loader = app.slice(start, end) + '\nJSON.stringify(recentRolls);';
const {dice:catalog, colors} = require('../web/js/dice-catalog.js');
const {MAX} = require('../web/js/geometry.js');
const record = (type,values) => ({type,values});
const samples = [];
function add(id, input) { samples.push({id, stored:JSON.stringify(input)}); }
add('empty', []);
add('null-root', null);
add('object-root', record('d6',[1]));
add('string-root', 'not history');
samples.push({id:'missing-storage', stored:null}, {id:'malformed-json',stored:'[{broken'}, {id:'storage-unavailable',stored:null,storageThrows:true});
add('legacy-d6', [[1,6],[3,3]]);
for (const [type, die] of Object.entries(catalog)) {
    add(type+'-valid-range', [record(type,type==='color' ? [0,5] : [1,die.sides])]);
}
add('mixed-legacy-modern', [[6],record('d10',[10]),record('color',[0,5])]);
add('duplicates-preserved', [record('d6',[3]),record('d6',[3])]);
add('invalid-shapes', [null,false,7,'d6',{},[],{type:'d6'},{values:[1]},record('unknown',[1]),record('d6','1'),record('d6',null)]);
add('invalid-values', [record('d6',[true]),record('d6',['1']),record('d6',[1.5]),record('d6',[0]),record('d6',[-1]),record('d6',[7]),record('d10',[11]),record('color',[-1]),record('color',[6]),record('d6',[1,null]),record('d6',[1,2,3,4,5,6])]);
add('filter-before-limit', [null,{},[],false,'bad',record('d6',[9]),...Array.from({length:8},(_,i)=>record('d20',[i+1]))]);
add('valid-among-invalid', [record('d6',[1]),record('d6',[false]),record('d8',[8]),record('color',[5]),record('d6',[])]);
add('extra-fields', [{type:'d12',values:[12],total:999,ignored:'extra'}]);
add('five-dice', [record('d20',[20,20,20,20,20])]);
samples.push({id:'integer-json-notation',stored:'[{"type":"d6","values":[1.0,2e0]},{"type":"color","values":[-0]}]'});
const cases = samples.map(sample => {
    const output = vm.runInNewContext(loader, {catalog,colors,MAX,localStorage:{getItem() {
        if (sample.storageThrows) throw Error('Unavailable');
        return sample.stored;
    }}}, {timeout:1000});
    return {...sample, expected:JSON.parse(output).map(r => ({type:r.type,values:r.values}))};
});
const output = JSON.stringify({schemaVersion:1,referenceHashes:manifest.files,cases},null,2)+'\n';
const destination = path.join(root,'fixtures/history-loading.json');
if (process.argv.includes('--check')) assert.equal(fs.readFileSync(destination,'utf8'),output,'History fixture is stale');
else fs.writeFileSync(destination,output);
console.log(`${process.argv.includes('--check') ? 'Verified' : 'Exported'} ${cases.length} history cases.`);
