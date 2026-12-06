# Fleet brief — next session (2026-12-06)

A dated work order for the next agent session. Authority order when documents
conflict: `AGENTS.md` (contract) > `NOTICE.md` (per-unit truth) >
`HANDOVER.md` (operations) > this brief. This brief does not change any rule;
it sequences the work.

## Repo state entering this session

- 25 FPC units + tp_/mac_/lisa_ down-ports for all (see HANDOVER.md section 2
  for the last measured test counts; re-measure, do not trust).
- NEW since the last session (commit 17e9446): CI (`.github/workflows/ci.yml`)
  with four jobs — FPC reference suite, tp_ suite, mac_ suite, Lisa lint
  (`src/lisa_lint.py`) — plus AGENTS.md updated (direct pushes to main
  authorized; CI is the enforcement gate; `lisa_` sources must pass the lint).
- SCOPE CONFIRMED by Andrew: the Mac–Pi harness work now explicitly targets
  **BOTH Mac–Pi AND Lisa–Pi**. The Lisa has no TCP stack; the Pi terminates
  the network (Lisa ↔ serial framing ↔ Pi ↔ TCP). The harness session
  protocol is designed ONCE, over the NetX transport interface, for both
  machines. The emulated Lisa's serial port is a valid first backend (bridge
  it to a pty or socket in the Lisa emulator — no hardware needed).

## First action: check the first CI run

The 17e9446 push triggered the first CI run. Check the Actions tab. If any
job is red, fix the CI scripts (`.github/scripts/run_*.sh`, `src/lisa_lint.py`),
NOT the units, unless CI has caught a real unit regression (then fix the unit
per the normal rules). Known watch items: tp/mac flat-dir builds (unit
ordering / auto-resolve), Ubuntu FPC vs the Mac toolchain. If the Lisa lint
fails on any lisa_ source, that is a real finding: the source contains an
objfpc-only construct — fix the source within the Clascal-era subset.

## Work order

1. **NetX FPC Sockets backend** (Mac–Pi/Lisa–Pi Phase 1 enabler).
   Implement the sockets transport against the existing NetX interface seam:
   loopback tests (bind/connect on 127.0.0.1, send/receive, close). Keep the
   portable core untouched; the backend is a separate seam file. CI-gated.
2. **HarnessX over a real wire**: TelnetX + StreamX + HarnessX session over
   the FPC Sockets backend, loopback-tested end to end (a tiny Pascal server
   and client in the test). This is the first time the Phase 1/2 stack
   touches a real transport.
3. **Lisa serial backend shape** (design, minimal code): define the serial
   transport seam for lisa_netx (byte read/write/status over the Lisa serial
   port; error codes per lisa_ convention). Emulator-bridged testing is the
   route until a real Lisa toolchain exists. Update HANDOVER.md section 7.
4. **Tables string columns + joins** (Field A progress): float64 group-by is
   done; add string columns and the join primitive per the PLAN.md M10+
   notes. Goldens from real Python (pandas is acceptable as the reference
   ONLY for behaviour we document as such; CPython stdlib goldens otherwise).
5. **lisa_ subset deepening** (HANDOVER.md section 7 list) — as capacity
   allows, one unit at a time, NOTICE.md row per change.

## Standing rules (unchanged, enforced)

- Goldens from real interpreter output; never invent expected values.
- NOTICE.md row per unit per dialect touched; PLAN.md milestone lines.
- Direct pushes to main authorized; no squash/rebase of pushed history;
  CI is the gate — a red main is a stop-the-line event, fix before proceeding.
- lisa_ sources must pass `python3 src/lisa_lint.py units/lisa_pascal`
  locally before pushing (CI enforces it).
- Do not weaken tests to make them pass. Fix units or, if a test encodes a
  wrong expectation about documented semantics, correct it with a comment.

## What CI proves — and what it does not

CI proves: FPC units compile and pass tests on Ubuntu FPC 3.2.2; tp_/mac_
sources pass in FPC's `{$mode tp}`/`{$mode macpas}` emulation; lisa_ sources
contain no known objfpc-only constructs. CI does NOT prove: behaviour on a
real Turbo/Mac/Lisa toolchain, MacTCP or Mac serial behaviour, or anything
hardware. The lisa_ units remain unverified by any Clascal-era compiler —
the verification route is the Lisa emulator running the Workshop Pascal
compiler (a separate Andrew-side project; coordinate before assuming).
