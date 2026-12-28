# Python\_to\_Pascal — project handover

16 Dec 2026 · Andrew Christison

_Exported from the live Claude doc; edit there and re-export. Supersedes the counts and the push rule in `HANDOVER.md` and `AGENTS.md` until those are refreshed._

## Purpose and doctrine

Python\_to\_Pascal ports CPython 3.12 standard-library modules to Free Pascal (FPC 3.2.2/3.2.4) and checks each port against real CPython output. The repo is [telperion2025/Python\_to\_Pascal](https://github.com/telperion2025/Python_to_Pascal); the owner is Andrew. The aim is to make Pascal a serious general-purpose language again by giving it Python's batteries.

Priorities, in order (from `AGENTS.md`):

1. Breadth and correctness of FPC modules.
2. Python-compatible portable cores that follow the CPython source closely.
3. Idiomatic FPC-only veneers, documented as additions and holding no logic.
4. Measured speed, memory and startup gains, never claimed without a benchmark.

FPC is the only target on `main`. The Turbo Pascal, Lisa and Macintosh Pascal downports live on the `downports` branch and are not a gate for FPC work.

This handover is for a Claude project. Put this doc in the project's knowledge, together with the repo's `AGENTS.md`, `HANDOVER.md`, `docs/PORTING.md` and `docs/STYLE.md`. Where those repo files disagree with this doc, this doc is newer (see Open work).

## Current state

`main` holds 128 FPC unit folders under `units/fpc` and 8 extras under `units/extras`, and every CI job is green (merge `fcaa726`, 16 Dec 2026). Re-measure before quoting numbers: run the suite, don't trust summaries.

| Measure | Value | Where it comes from |
| --- | --- | --- |
| Stdlib modules inventoried | 212 | `docs/FPC-COVERAGE.md` |
| Repo ports with a maturity label | 133: 128 solid, 5 usable, 0 experimental | `src/fpc_coverage.py` |
| FPC RTL already covers | 11 modules | same |
| Out of scope | 71 modules | same |
| Units passing on Linux x64 and arm64 | all 150 | CI |
| Units passing on Windows x64 | 150, all of them | CI, `.github/scripts/windows_skip.txt` |
| Extras | ImageX, LisaLook, MarkdownX, PlotX, RequestsX, TerminalX, TorchX, WebServerX, YamlX | `units/extras` |
| Examples | 7 demo programs, output diffed against `.expected` files, and a window form that is compiled only | `examples/run_examples.sh` |

Maturity labels say how far a caller can rely on a port:

- **solid**: the commonly used API is present, with broad CPython-recorded tests including error paths, and it passes on Linux and Windows.
- **usable**: tested against CPython, but a caller will meet API gaps or adaptations, thinner tests, or no Windows backend.
- **experimental**: a model, core or binding without the piece most callers need, or very thin tests.

No port is experimental at present. When one is, the reason is in the coverage doc's "Why experimental" table. An example of usable: importlib is complete as an import system, but running Python code needs an interpreter that the program supplies.

No unit is skipped on Windows.

## Repository map

Each port lives in `units/fpc/<Name>/` as `<Name>.pas` plus `test_<Name>.pas`. The folder name must match the test name, or the suite skips the unit without failing (this hid the operator test until December 2026).

| Path | What it is |
| --- | --- |
| `units/fpc/<Name>/` | One port: unit + test runner (+ testdata). `PyTypes` holds the shared value model `TJsonValue`, errors and the Windows stat/error helpers; `TestKit` holds the assertions |
| `units/extras/` | Larger non-stdlib libraries in the spirit of requests, pytorch, pygame and friends |
| `examples/` | Demo programs + `.expected` output; `run_examples.sh` diffs them |
| `bench/` | Pascal vs Python benchmarks (`run_benches.sh`); the basis for any speed claim |
| `NOTICE.md` | Per-unit attribution, deviations and test counts; the per-unit source of truth |
| `AGENTS.md` | The working contract for coding agents |
| `HANDOVER.md` | Operations, golden-value rules and the traps list (stale counts; see Open work) |
| `docs/PORTING.md`, `docs/STYLE.md`, `docs/ARCHITECTURE.md` | How to translate, style rules (incl. the AArch64 rule), layering and backend seams |
| `docs/PLAN.md` | Queue and milestones |
| `docs/FPC-COVERAGE.md` | Generated stdlib inventory with Status and Maturity; never edit by hand |
| `src/fpc_coverage.py` | Generates the coverage doc; holds the maturity labels and refuses to write if any port is unlabelled |
| `src/gen_package_files.py` | Generates `Makefile.fpc` and `PythonToPascal.lpk` (Lazarus package) |
| `src/provision_onnxruntime.sh` | Downloads the pinned ONNX Runtime 1.20.0 for Linux x64/arm64, macOS or Windows and checks its SHA-256 |
| `src/build_micropython.sh` | Compiles the MicroPython sources in `units/fpc/PyEngine/micropython` into the object file that `MicroPyEngine` links; needs gcc or clang (MinGW-w64 gcc on Windows) |
| `src/micropython_package.sh` | Makes those sources again from a checkout of MicroPython, after a new release or a change in `port/` |
| `src/golddump.py`, `src/goldens/` | Tools and stored output for recording CPython goldens |
| `.github/scripts/run_fpc_suite.sh` | Builds and runs every `test_*.pas` in a folder; honours `FPC_EXTRA_FLAGS`, `FPC_DEP_FLAGS`, `FPC_SKIP_FILE` |
| `.github/scripts/windows_skip.txt` | Units the Windows job skips; each line is a Windows to-do |

Both generators detect a local FPC install. Without one, `gen_package_files.py` drops the FPC package `-Fu` paths from `Makefile.fpc`, so keep only the hunks you meant to change.

## CI and branch protection

All six CI jobs are required checks on `main`, and changes reach `main` only through a pull request that passes them. `main` must be up to date before merging (strict), no review is required, and force pushes are off. CI runs on every push and pull request (`.github/workflows/ci.yml`).

| Required check | Runner | What it does |
| --- | --- | --- |
| FPC reference suite (units/fpc) | ubuntu-latest | Every unit, the extras and the examples, after provisioning ONNX Runtime |
| FPC checked suite (-Cr -Co, warnings as errors) | ubuntu-latest | Same suites with range and overflow checks and warnings as errors |
| toml-test suite (TomlLib, pinned) | ubuntu-latest | The official toml-test suite at a pinned commit |
| FPC reference suite (units/fpc) Linux arm64 | ubuntu-24.04-arm | Full suite on AArch64; catches ARM-only code-generation bugs |
| FPC reference suite (units/fpc) Windows x64 | windows-latest | FPC 3.2.4 i386 installer + x86\_64-win64 cross compiler (`-Px86_64`), Git Bash, skip list |
| Secrets Windows backend test | windows-latest | Secrets' Windows CSPRNG backend |

The macOS job was removed on 16 Dec 2026: GitHub's arm64 macOS runners were scarce, so jobs often waited 15 minutes and were cancelled. macOS is now tested locally on Andrew's Mac:

```sh
sh src/provision_onnxruntime.sh
sh src/build_micropython.sh
sh .github/scripts/run_fpc_suite.sh units/fpc        # ends with "FAIL flag = 0"
FPC_DEP_FLAGS="-Fu../../fpc/*/" sh .github/scripts/run_fpc_suite.sh units/extras
sh examples/run_examples.sh
```

Prefix the suite commands with `FPC_EXTRA_FLAGS="-Cr -Co -Sew"` for the checked build.

To probe something on a runner (for example CPython-on-Windows output, or a file's SHA-256), push a throwaway branch with its own workflow file triggered on push to that branch. Never merge it. `diag-sqlite-windows` and `diag-arm` are examples.

## Working rules for the coder

The contract is `AGENTS.md`; these are the rules that matter most day to day.

1. **Translate, don't redesign.** Follow the CPython 3.12 source (`Lib/<module>.py`) closely: same structure, names and control flow. Every deviation is noted in the unit header and `NOTICE.md`. Status is `subset` unless proven `full`.
2. **Goldens come from real CPython 3.12.** Run Python and record its output; never invent expected values. For platform behaviour (Windows errors, stat modes, paths), probe CPython on that platform, using a throwaway CI branch if needed.
3. **Never weaken a test.** Fix the unit. A test change is allowed only to work around a proven compiler or platform bug, with a comment saying why.
4. **One change per pull request.** Branch from `main`, push, open a PR, wait for all six checks, merge through the GitHub API (`PUT /pulls/<n>/merge`, merge method `merge`). Don't squash or rebase pushed history. If `main` moves first, merge `main` into the branch and wait again.
5. **Keep the books.** Each change updates `NOTICE.md`, `docs/PLAN.md` where relevant, and regenerates `docs/FPC-COVERAGE.md` with `python3 src/fpc_coverage.py`. A new port also gets a maturity label in that script.
6. **Windows support** means removing the unit's line from `windows_skip.txt` and matching what CPython does on Windows (`[WinError n]` messages, errno mapping, stat modes), not just compiling.
7. **Never commit binaries or secrets.** Native libraries are downloaded by pinned URL and SHA-256 at build time.
8. **The repo owner changes settings.** Branch protection, required checks and branch deletion are done by Andrew; the coding session's GitHub access cannot change them.

## Known issues and gotchas

These cost real time in December 2026. `HANDOVER.md` section 5 holds the older traps list; add new ones there too.

| Trap | Symptom | Fix |
| --- | --- | --- |
| FPC 3.2.2 AArch64 temporaries | Two managed-record function results (e.g. two `TJsonValue`s) passed straight into one call can share a temporary: Linux arm64 gave `[1]+[2] = [1,1]` | Build the arguments in local variables first (`docs/STYLE.md`) |
| FP traps on Apple silicon | FPC on aarch64-darwin traps FP exceptions by default; comparing a NaN died with `EXC_BAD_INSTRUCTION`, reported as an access violation | Mask exceptions with `Math.SetExceptionMask` on non-x86 targets (done in PyOperator) |
| x86-only directives | `{$asmmode intel}` stops the build on AArch64 | Guard with `{$ifdef cpux86_64}` |
| `Windows` unit shadowing | Adding `Windows` to `uses` hides SysUtils' `GetEnvironmentVariable`, `DeleteFile`, `FindClose` | Write `SysUtils.X` explicitly |
| Dangling `if` across `{$IFDEF}` | `if … then` followed by a guarded statement binds to the next statement on the other platform | Put the whole `if` inside the guard |
| Unit named like one of FPC's | A port named Base64 hid FPC's Base64 from fphttpclient, and `Identifier not found` came up in a unit that was fine | Give the port another name (`Base64X`); `units/extras/AllUnits` compiles every unit into one program, so add new units to its uses clause |
| Folder ≠ test name | The suite prints `SKIP X (no test_X.pas)` and moves on | Folder name = unit name = test suffix |
| Generators without FPC | `fpc_coverage.py` and `gen_package_files.py` read a local FPC install | Keep only intended hunks; four modules are now curated so the coverage doc is stable |
| Windows file sharing | Reading a file another handle has open fails on Windows | Open with `fmOpenRead or fmShareDenyNone` |
| Wide-char C APIs on Windows | ONNX Runtime's `ORTCHAR_T` is UTF-16 on Windows; an 8-bit path arrives garbled | Pass `PWideChar` on Windows |
| Old FPC RTL | `LocalTimeToUniversal` is missing in FPC 3.2.2 | Use `GetLocalTimeOffset` |
| `Move` over managed records | Moving records that hold strings or dynamic arrays skips reference counting and corrupts the heap (Pickle's set dedupe crashed under fuzzing) | Assign element by element |

## Open work and pending decisions

Pickle's test deepening is done (2026-12-16); the rest is ordered roughly by value.

**Coding**

- [x] Pickle: add CPython-recorded tests for shared and recursive structures (memo), unpicklable objects, and the `UnpicklingError` messages for malformed or truncated input.
- [ ] Promote more ports from usable to solid by closing the gaps the coverage doc names; relabel in `src/fpc_coverage.py`.
- [x] Give xmlrpc a transport and a server (done December 2026). The other protocol clients (ftplib, smtplib, poplib, nntplib, imaplib, telnetlib) have real sockets since December 2026.
- [x] Windows backends for all units
- [ ] Scan for the AArch64 temporaries pattern in library code, not just tests.

**Housekeeping**

- [ ] Refresh `HANDOVER.md` and `AGENTS.md`: both still say 40 units, and `AGENTS.md` still says direct pushes to `main` are allowed. Branch protection now requires pull requests.
- [ ] Retire or redate `docs/FLEET-BRIEF.md` (work order dated 6 Dec 2026).
- [ ] Run the full suite on Andrew's Mac (commands in CI and branch protection).

**Needs Andrew**

- [ ] History rewrite to drop about 70 MB of ONNX Runtime binaries from old commits. Turn on "Allow force pushes" for `main`, let the coder push the rewritten history, then turn it off again. The coder first makes a fresh full clone and a git bundle backup, then runs `git filter-branch --index-filter 'git rm -r --cached --ignore-unmatch -q units/fpc/OnnxRuntime/lib' --prune-empty -- main` on current `main` and pushes with `--force-with-lease`. Every existing clone must be re-cloned afterwards.
- [ ] Delete finished branches: `ci-drop-macos`, `diag-arm`, `diag-sqlite-windows`, `examples-expected-output`, `linux-arm64-ci`, `maturity-labels`, `operator-test`, and the ten `windows-*` branches (filecmp, genericpath, medium, netrc-crlf, pathlib-sqlite, platform, shutil, subprocess, tempfile, zipapp).

## Pull request history

All 16 pull requests so far were merged between 14 and 16 December 2026, after the project moved to PR-only changes. Earlier work went straight to `main`; `git log` and `NOTICE.md` cover it.

| PR | Merged | Change |
| --- | --- | --- |
| [#16](https://github.com/telperion2025/Python_to_Pascal/pull/16) | 2026-12-16 | Dropped the macOS CI job; README gains local suite commands |
| [#15](https://github.com/telperion2025/Python_to_Pascal/pull/15) | 2026-12-15 | Linux arm64 CI job; ONNX Runtime provisioning for linux-aarch64 |
| [#14](https://github.com/telperion2025/Python_to_Pascal/pull/14) | 2026-12-15 | Maturity label for every port; coverage doc no longer depends on a local FPC |
| [#13](https://github.com/telperion2025/Python_to_Pascal/pull/13) | 2026-12-15 | Operator test runs for the first time (folder renamed to PyOperator); AArch64 build, FP-trap and miscompile fixes |
| [#12](https://github.com/telperion2025/Python_to_Pascal/pull/12) | 2026-12-15 | Windows: Stat, Dbm, Imaplib, FileInput, Mailbox, Getpass, NetX, OnnxRuntime; shared Windows helpers in PyTypes |
| [#11](https://github.com/telperion2025/Python_to_Pascal/pull/11) | 2026-12-15 | Platform: Windows backend following CPython 3.12 |
| [#10](https://github.com/telperion2025/Python_to_Pascal/pull/10) | 2026-12-15 | ZipApp: dangling `if` fix |
| [#9](https://github.com/telperion2025/Python_to_Pascal/pull/9) | 2026-12-15 | Shutil: Windows backend and CPython's Windows error messages |
| [#8](https://github.com/telperion2025/Python_to_Pascal/pull/8) | 2026-12-15 | Subprocess: Windows test commands and missing-executable error |
| [#7](https://github.com/telperion2025/Python_to_Pascal/pull/7) | 2026-12-15 | FileCmp: real mtimes on Windows |
| [#6](https://github.com/telperion2025/Python_to_Pascal/pull/6) | 2026-12-15 | GenericPath: Windows backend following CPython's `os.stat` |
| [#5](https://github.com/telperion2025/Python_to_Pascal/pull/5) | 2026-12-15 | Netrc: universal newlines |
| [#4](https://github.com/telperion2025/Python_to_Pascal/pull/4) | 2026-12-15 | Tempfile: exclusive creation and CPython errors on Windows |
| [#3](https://github.com/telperion2025/Python_to_Pascal/pull/3) | 2026-12-15 | Sqlite3 crash on Windows; PathLib glob separators |
| [#2](https://github.com/telperion2025/Python_to_Pascal/pull/2) | 2026-12-15 | Examples: output checked against expected files |
| [#1](https://github.com/telperion2025/Python_to_Pascal/pull/1) | 2026-12-14 | Windows x64 CI job, plus the fixes it found (incl. an Http wall-clock bug on all platforms) |
