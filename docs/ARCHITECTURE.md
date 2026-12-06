# Unit Architecture

## Layers

Confirmed doctrine (Andrew, 2026-12-06): later versions of these units are
ported to Lisa-era (Clascal) and Mac-era (THINK Pascal class) and Turbo
Pascal-era dialects, which lack generics and most modern FPC features.

Every FPC unit is built in two layers:

1. **Portable core.** Plain Pascal: records, pointers, open arrays, plain
   functions. No generics, no RTTI, no ansistring-only semantics inside
   algorithms, exceptions isolated to entry points. This layer is the actual
   implementation.
2. **Modern veneer.** A thin FPC-only layer on top: generic type-safe
   wrappers, convenience overloads, iterator records for for-in. This layer
   contains ALL the FPC-isms and never contains logic.

The veneer only forwards to the core; if a bug fix lands in the veneer, the
layering is wrong.

## Four dialect targets

Every ported unit exists in up to four versions, in sibling folders:

| Folder | Dialect | Unit prefix | Example |
| --- | --- | --- | --- |
| `units/fpc/` | Modern Free Pascal (reference) | none | `Statistics` |
| `units/lisa_pascal/` | Lisa/Clascal-era | `lisa_` | `lisa_statistics` |
| `units/mac_pascal/` | THINK Pascal class | `mac_` | `mac_statistics` |
| `units/turbo_pascal/` | Turbo Pascal-era | `tp_` | `tp_statistics` |

Flow: port to FPC first (core + veneer, with tests), then translate the
portable core into each down-level folder under the target's prefix. The
veneer is discarded on down-level targets; monomorphic instantiations or
plain per-type routines replace it. Each unit in each target keeps its own
test runner where the target's toolchain allows.

## HashMap (first infrastructure unit)

Prerequisite of CollectionsX. A first-class deliverable, not a private helper.

- Open addressing, linear probing, power-of-two capacity, grow/rehash.
- Insertion order preserved (dict-ordering guarantee, Python 3.7+) so
  Counter/OrderedDict-style semantics translate honestly.
- Core operates on an untyped payload record; the FPC veneer provides
  `generic THashMap<TKey, TValue>`.
- Hash + equality for the core are function-pointer fields.

## Down-level portability checklist per unit

- [ ] Core has no generics, no RTTI, no mode-dependent intrinsics
- [ ] All FPC-isms confined to the veneer unit section (marked `{ --- veneer --- }`)
- [ ] Core string handling avoids AnsiString-only semantics inside algorithms
- [ ] Entry points that raise exceptions documented, so down-level ports can
      substitute error codes
