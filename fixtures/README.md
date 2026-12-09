# Reference fixtures

`reference-manifest.json` freezes SHA-256 hashes of the 12 unchanged web files.
`dice-scoring.json` contains 62 face-up poses and 192 seeded combined rotations,
with expected readings computed by the original JavaScript `topFace` function.
Quaternions are normalized x/y/z/w components; world up is +Y.

From the repository root, using Node (validated with v24.23.0):

```sh
node tools/export-dice-reference.cjs
node tools/export-dice-reference.cjs --check
```

The exporter refuses to run if a reference file differs from the manifest.
It writes the JSON fixture and `native/App/Models/DieCatalog.swift`; `--check`
compares both outputs without changing files. Export is deterministic and has
no timestamp. The catalog freezes original face order and numbering, avoiding
accidental relabeling from a different hull enumeration algorithm.

The native app compiles the generated Swift constants. It does not run Node or
read test fixtures. The test target bundles a relative link to the JSON and
compiles relative links to the same production domain sources. These links
must be preserved on checkout. Regenerate both outputs together and review
the changes; do not update the manifest just to make a mismatch pass.

These fixtures characterize orientation scoring, not native collision behavior,
settling time, fairness, rendering, or bitwise-identical simulation trajectories.
Invalid quaternion handling and scale normalization are native robustness rules,
covered separately from the reference corpus.

## History loading

`history-loading.json` contains 23 scenarios evaluated by the original history
loader excerpt from `web/js/app.js`. The exporter locates that exact source block
and runs it with a supplied local-storage value in Node's VM; it does not copy
its validation logic or modify the web application.

```sh
node tools/export-history-reference.cjs
node tools/export-history-reference.cjs --check
```

Cases include missing/unavailable storage, malformed JSON, invalid root shapes,
legacy D6 arrays, every modern die type, invalid entries/values, numeric JSON
notation, duplicates, extra fields and filtering before the six-record limit.
The Swift decoder receives nil when storage is unavailable; storage error handling
itself will be tested with the future store. Typed native decoding intentionally
does not promise JavaScript property-key coercion for malformed nonstring die
types. There is no browser-history import feature or browser-storage access.
