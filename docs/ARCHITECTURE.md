# Unit Architecture: Two Layers

Confirmed doctrine (Andrew, 2026-12-06): later versions of these units may be
ported to Lisa-era and Mac-era implementations of Pascal (Clascal, THINK
Pascal class dialects), which lack generics and most modern FPC features.

Every unit is therefore built in two layers:

1. **Portable core.** Plain Pascal: records, pointers, open arrays, plain
   functions. No generics, no RTTI, no ansistring-only semantics inside
   algorithms, exceptions isolated to entry points where unavoidable. This
   layer is the actual implementation and must be compilable, in principle,
   by any classic Pascal with pointers and records.
2. **Modern veneer.** A thin FPC-only layer on top: generic type-safe
   wrappers, convenience overloads, iterator records for for-in. This layer
   contains ALL the FPC-isms. A down-level port discards it and substitutes
   monomorphic instantiations.

The veneer never contains logic; it only forwards to the core. If a bug fix
lands in the veneer, the layering is wrong.

## HashMap

The first infrastructure unit (`units/HashMap/`), prerequisite of
CollectionsX. A first-class deliverable, not a private helper.

- Open addressing, linear probing, power-of-two capacity, grow/rehash.
- **Insertion order preserved** (dict-ordering guarantee, Python 3.7+) so
  Counter/OrderedDict-style semantics translate honestly.
- Core operates on an untyped payload record; the FPC veneer provides
  `generic THashMap<TKey, TValue>`.
- Hash + equality for the core are function-pointer fields, so down-level
  ports substitute their own.

## Down-level portability checklist per unit

- [ ] Core has no generics, no RTTI, no mode-dependent intrinsics
- [ ] All FPC-isms confined to the veneer unit section (marked `{ --- veneer --- }`)
- [ ] Core string handling via explicit length-prefixed records, not AnsiString
      semantics inside algorithms
- [ ] Entry points that raise exceptions documented, so a down-level port can
      substitute error codes
