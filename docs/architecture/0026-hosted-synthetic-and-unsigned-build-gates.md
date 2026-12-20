# ADR 0026: Separate hosted workload coverage from release authority

- Status: Accepted
- Date: 2026-09-06
- Last amended: 2026-11-29

## Context

The serial workstation Daily gate intentionally omits expensive benchmarks and authorization-bound
acceptance. Reusing only that gate in hosted PR checks left synthetic workload and optimized Windows
build evidence manual. Workstation resource limits are not a reason to omit safe workloads from
isolated hosted runners. An ignored test is not necessarily a runnable benchmark: some are child
entrypoints, historical scenarios, or consumers of private source-library inputs.

## Decision

Code signing is a distribution-channel choice, not a prerequisite for engineering acceptance or
merge. R2c uses unsigned current-source artifacts and does not require a certificate, publisher
identity, pre-signed bundle, protected signing job or signing-dependent deployment acceptance run.
The existing signed channel retains its explicit admission and authentication checks when selected;
absence of its inputs cannot fail the unsigned engineering gate. Broker security and lifecycle,
real journal, source safety and native client assertions retain their applicable verification.
An unsigned build alone does not establish those behaviors, and unexecuted deployed-service behavior
must remain explicit. This decision does not remove runtime caller validation or grant installation
or publication authority.

Use change-scoped verification. Markdown-only changes check documentation encoding and whitespace.
Presentation and Flutter-test changes run Dart formatting, analysis and dependency checks plus
existing tests reached through imports, exports, conditional imports and parts. Test selection uses
the parsed dependency graph, not a maintained filename-to-test roster; changed runner configuration
selects all Flutter tests. Native, domain/application,
persistence, lifecycle, dependency, build, workflow
and unknown paths run every Daily component plus the credential-free Windows Release build.
A tagged main push that changes only the application version and its release notes uses the
[release tooling gate](../acceptance/quality/hosted-workflows.md#hosted-workflow-lifecycle) to avoid
repeating the candidate build and regression suite. Dependency and build configuration edits keep
full coverage. Missing change-range evidence selects the full run. The nightly run adds all five synthetic
workloads; manual dispatch offers full or extended checks. Release candidates require full
regression and all five workloads at the candidate's immutable source commit.
Changes to the synthetic workflow or its execution harness also select extended checks, so artifact
handoff and real workload execution are verified together without a duplicate manual full run.

The stable Windows Gate fails when a selected requirement fails, is cancelled or is skipped.
Scope-selection failure also fails that gate. Workloads run on separate runners; cases within a
workload remain serial. Local Daily stays serial. The previous always-full-plus-synthetic PR policy
is replaced because ordinary presentation edits repeatedly paid for unrelated native benchmarks.
Source safety, transactions, recovery and cancellation retain their existing full-suite coverage.

The synthetic entrypoint admits exactly five named cases: a generated high-resolution JPEG,
10,000 temporary images with scan/pause/resume/cancel checks, one million generated USN records
through the production parser and injected backend, seven actual supported media encodings
through cold/warm preview materialization, and concurrent publication of 50,000 generated identities.
Each case must be discovered and executed as
exactly one test with workload evidence and zero failed or ignored results. No blanket
`--include-ignored`, arbitrary filter, real-library path, or authorization token is accepted. The
million-record case may use this additional synthetic entrypoint without claiming the complete
ADR 0024 Windows 11 ordinary-user reliability gate. Its acceptance-matrix membership is unchanged.

Hosted synthetic jobs compile the locked optimized test executable once, with two Cargo jobs and
the existing 1,800-second compilation deadline. Five isolated workers consume that same run's
immutable artifact; rerunning a failed worker does not repeat successful compilation. The producer
binds the executable's name, length and SHA-256 to the application and tooling commits. Consumers
verify the producer's manifest hash and exact file set before execution. This handoff is not a
restored compiler cache or cross-run release-reuse admission.

The workflow's immutable tooling commit owns the harness, while a separate checkout supplies the
application source, Cargo manifest and lockfile. Both checkouts must match their recorded commits
without tracked changes, and the source must be an ancestor of the tooling. This permits workflow
repairs after an immutable release tag without changing candidate source. Local execution continues
to compile and run serially by default. Compiler and workload deadlines remain separate.

Execution has bounded parent deadlines, an owned kill-on-close process tree, bounded captured output,
and explicit workload peak-working-set checks. Compilation and direct workload memory observations
are reported separately, not misrepresented as complete compiler-tree or job commit-memory limits.
Measurements retain their original assertions: JPEG speedup output does not invent a latency
threshold, while the 10,000-image case retains its duration and storage limits. Each hosted case
preserves diagnostic output and structured evidence even on failure.

The media case processes JPEG, PNG, WebP, GIF, BMP, TIFF, and ICO serially. Six formats use 3000 by
2000 source rasters; ICO uses its 256 by 256 container limit. It verifies decoded preview pixels,
geometry, stable warm artifact bytes and ownership, and unchanged source bytes and modification
time. Seven exact records are required, not only an aggregate success marker. The worker has a
360-second deadline and 512 MiB observed working-set ceiling; each format has an 8 MiB cache budget.
Correctness tests for wrong extensions, damaged input, source replacement, and retry remain ordinary
Rust tests. Static format performance does not claim animation playback or end-to-end UI latency.

The publication case measures the catalog port's actual staging and atomic publication alongside
real no-change baseline completion calls. At least three calls must overlap the preemptible
Recovery transaction. The projection changes from absent to all 50,000 locations, with one writer
completion and preserved newer P0 work. The worker has a 600-second deadline and 512 MiB observed
working-set ceiling. It uses an empty owned source namespace and synthetic catalog observations;
it does not invent a filesystem verification proof or stand in for native UI acceptance.

The pause/resume workload uses an unpublished first import in isolated fixture storage. A scan
updating a completed baseline has cancellation semantics and cannot substitute for that checkpoint
test. Explicit continuation must publish the complete fixture inventory and leave no unfinished
scan, independently of the cold/warm replacement measurements.

The unsigned gate builds the application and broker from the checked-out revision, verifies x64
payload, dependency freshness, and packaged Rust DLL identity, and tests the isolated Rust
bridge and native accent channel. After the fresh Flutter Release build, two mandatory independent
native suites compile the production window owner. Three engine-free hidden-window processes verify
ordinary, startup, and teardown messages with 15-second case deadlines. Two real Debug-engine cases
verify explicit destruction and natural scope retirement, child HWND notification, and COM lifetime.
They use matching prepared SDK artifacts and a fresh, dependency-free no-op Dart package resolved
offline; only the current kernel target's exact output becomes the fixture asset. They neither load
the application package nor reuse its Release/ephemeral engine. Missing prepared inputs fail closed
without downloading an SDK. The two cases have 30-second deadlines and a 75-second parent owned Job
lifetime, with separate exit, Job closure, stdout/stderr, and completion evidence.

Fresh bounded JUnit reports must prove the exact three-case and two-case rosters executed and
completed; exit zero, missing tests, skipped cases, or stale results cannot substitute for that
evidence. Both internal owners reuse the unsigned gate's tool lock rather than acquiring it again.
These fixtures do not register application plugins or load a retained catalog, and do not replace
full application shutdown or failed-engine-initialization coverage. Their evidence is not a signed
candidate, installability result, or Windows 11 client acceptance. It has no signing secrets,
Environment, SCM operation, publication, or artifact handoff into the protected signing chain.
That chain remains unchanged under ADR 0015.

### Tests outside hosted workload admission

- Historical R2c-H controlled execution uses an initial-inventory test runtime. R2c-M controlled
  restart assumes recovery without a persistent journal session. These scenarios need ADR 0024
  adaptation; enabling an old automatic scan to make them pass is unacceptable. Ordinary M metadata
  fixtures and their owned children remain in Daily.
- The three R2c-R live/closed/overflow scenarios retain their Windows 11 x64 ordinary-user,
  fixed-NTFS, known-folder, nonce, and owned-process acceptance entrypoint. The hosted Server image
  is not that client environment. Platform bypass or simulated success cannot replace it.
- Real source libraries, retained catalogs, real cloud no-hydration, signed bundles, and installed
  service/FSCTL acceptance keep their explicit input and authorization requirements.
- Child entrypoints execute only through their parent; an outer ignored count alone is not proof
  that a child was skipped.

## Alternatives and consequences

Running every ignored test was rejected because it mixes incompatible evidence and authority.
Weakening Windows 11 or reviewed, main-only signing admission was rejected. Keeping all heavy checks
manual was rejected because synthetic coverage would drift; the nightly and release owners retain it.

Separate runners cost more hosted minutes and compile independently. No compiled application or
library output is restored as trusted evidence. The new workflows compose existing owners instead
of adding another workload state machine to the large quality/release workflow. Windows 11 client
execution needs a separately provisioned matching runner; a billed runner or self-hosted service
installation is not implicit in this decision.

## Verification and rollback

Focused guardrails prove exact admission, empty or malformed result rejection, failure propagation,
output/resource supervision, and payload identity/freshness. Hosted checks must execute the new
jobs on the current revision; code existence alone is not completion. Independent review covers
process ownership, source safety, artifact authority, and the stable aggregate. Rollback removes the
change-scope selection and restores the full workload requirement without changing application
behavior or weakening the signed release chain.

## References

- [GitHub hosted Windows Server image](https://github.com/actions/runner-images/blob/main/images/windows/Windows2025-Readme.md)
- [GitHub needs context](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#needs-context)
- [ADR 0015: Windows distribution](0015-windows-release-distribution.md)
- [ADR 0024: Change-driven continuity](0024-windows-change-driven-library-continuity.md)
- [ADR 0025: Invariant-owned modules](0025-invariant-owned-workflow-modules.md)
