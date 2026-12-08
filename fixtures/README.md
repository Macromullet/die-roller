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
