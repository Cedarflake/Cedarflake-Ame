# ADR 0037: Feature module dependencies and production composition

- Status: Accepted
- Date: 2026-11-02
- Last amended: 2026-11-21

## Context

Before this rollout, Ame separated product features and exposed application interfaces, but some
Dart files also contained native implementations, bridge mappings and default Provider bindings.
Other interfaces lived in adapter files, so consumers imported an implementation directory to obtain
a contract. These arrangements made dependency ownership inconsistent even with interface-based calls.

The target must preserve Flutter/Riverpod and Rust conventions, existing resource lifetimes and
the invariant owners established by [ADR 0025](0025-invariant-owned-workflow-modules.md). Directory
changes must make those boundaries inspectable without introducing another service framework.

## Decision

Organize product code by feature, then by responsibility within the feature. A module has one
named responsibility, typed inputs and outputs, and a discoverable owner for its state and resources.
Use subdirectories for established capabilities with several collaborators. Do not create empty
layers, a directory per class, or a generic `services`, `helpers` or `utils` bucket without an owner.

The [repository layout](../development/repository-layout.md#dart-ownership) owns physical locations.
This decision owns dependency direction, public contracts, composition and exceptions. The
[roadmap](../roadmap.md#project-organization-after-r5) owns delivery disposition, with structural and
behavior evidence in the [handover](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/project-organization-continuity.md#organization-handover--2026-11-04).

### Dart dependency rules

| Owner | Allowed dependencies | Responsibility boundary |
| --- | --- | --- |
| Domain | Dart value/collection primitives and explicitly shared pure domain contracts | No presentation, Provider, adapter, generated bridge or platform I/O dependencies |
| Application ports | Ame domain contracts and Dart asynchronous primitives | Define required operations and results; no concrete implementations, Provider bindings or engine DTOs |
| Application use cases and state owners | Domain, ports and cohesive application collaborators; existing Riverpod/foundation state primitives where needed | Coordinate client workflows and publication; no widget construction, native bridge imports or concrete adapter construction |
| Adapters | Implemented ports, Ame values, adapter-local helpers and admitted external libraries | Own native calls, DTO/error conversion and implementation resources; no dependency on application controllers or presentation |
| Presentation | Ame domain values, named application entrypoints, declared Provider handles and presentation collaborators | Own layout, input and transient view state; no direct native bridge, database or source-filesystem operations |
| Production composition | Application contracts, lifecycle owners and concrete adapters | Select and connect implementations and establish resource ownership; no business policy, SQL or duplicated task state machines |

Dart application orchestration does not take durable catalog or analysis policy away from Rust.
Flutter layout, painting, input and accessibility stay with their framework owners. Existing desktop
window integration retains its platform boundary; a feature must use its declared contract rather
than reach into a plugin implementation.

Dependency rules cover imports, exports, conditional imports/exports and their transitive public
surface. A barrel file cannot make an adapter dependency into an application dependency. Use explicit
exports for the small public surface; avoid feature-wide exports that expose every internal owner.
Keep the module graph acyclic. Resolve a cycle through ownership or an existing port, not dynamic
lookup, a service locator, duplicate types or another global mutable registry.

### Contracts and cross-feature use

Create a port for an actual external capability, replacement boundary or independently testable
workflow dependency. Ordinary pure functions and internal collaborators need no interface solely
for naming symmetry. Keep port inputs/results in Ame types; translate bridge values and platform
exceptions inside the adapter, including opaque native handles with an explicit close contract.

A feature may consume another feature's explicitly exposed domain contract or application entrypoint.
It must not import that feature's adapters, pages or private lifecycle helpers. Declare the exported
entrypoint and its consumer in the affected boundary's documentation when that relationship is new.
State publication and cancellation stay with the owning feature; callers cannot acquire authority
by mutating another controller's internal state.

The Settings organization-record surfaces consume the library's named archive and cleanup
controllers, their request/state projections, and archive/cleanup inspection/failure values.
`libraryArchiveControllerProvider` owns export, inspection, confirmed restore and retry;
`libraryCleanupControllerProvider` owns inspection and confirmed retirement. Settings renders their
state and submits intents without owning task handles or publication. Album preferences use
`libraryAlbumProvider` for a bounded saved-album lookup. Exact consumer-to-contract registrations
live in `tool/dependency-boundaries/dart_boundary_policy.json`; this admits no other library internals
or cross-feature widget imports.

The shared Settings preferences adapter implements the library's `LibraryFileTemplateStore`.
It serializes named file and folder patterns on the same write queue as window and view
preferences. The library owns validation and preview. A saved pattern carries no destination,
file selection or authority to run an operation.

The Settings preview-cleanup confirmation consumes `libraryPlatformActionsProvider` only to open
the displayed retired preview directory. Cleanup authority remains with the storage application;
the shared dialog location component receives a callback and has no feature or filesystem dependency.

The Settings About rows, update settings and update dialog consume the updates feature's named
`applicationUpdateControllerProvider`, immutable `ApplicationUpdateState` and domain preference,
release and failure values. Updates retains checking, download and restart ownership. Bootstrap
composes its native adapter and restart port. The shared notification action host is presentation;
it dispatches current admitted entries to bootstrap-bound UI callbacks without importing feature
adapters into another feature.

The Settings data section observes `storageSettingsControllerProvider` and requests a directory
through `storageDirectoryPickerProvider`. Storage owns reads, configuration saves, path validation,
cleanup and reclamation. The storage-error widget uses the public `StorageSettingsFailure` code and
diagnostic message for localized feedback.

The On this day application reads album display filters through `amePreferencesControllerProvider`.
Settings consumes only `memoryFolderChoicesProvider` for root IDs, display paths and an
optional reveal action. The library owns the local calendar date, inclusion query, sidebar
availability and dispatch to the native folder action.

The Settings analysis row consumes `libraryClassificationConfigurationProvider` and
`LibraryClassificationAcceleration`. The library application owns retirement, preference saving and
replacement; Settings only renders the selected preference/device and submits the requested change.

Settings consumes the library's `LibraryAnalysisControl` and `LibraryIndexProgress` through
the analysis rows. Bootstrap selects each control. Library application owners retain all
scheduling, cancellation, storage and result-removal decisions. Browsing surfaces do not
depend on Settings for their results.

Cross-feature assembly belongs in application bootstrap. A business workflow spanning features
still has one application owner and narrow collaborators. Promote a component to shared ownership
only when independent consumers need the same stable behavior; shared visual primitives cannot
depend on feature modules. A common directory must not become a second implementation of feature
policy. Page count alone does not justify splitting a feature into packages or Rust crates.

The external viewer reads the existing Settings preference controller for the initial zoom
and mouse wheel behavior used in the gallery viewer. Bootstrap binds its file reader with
the other foreground readers. The external viewer never requests catalog mutation authority.

The duplicate-workspace layout consumes the Settings preference controller and sidebar-width limits
already used by the workbench. Settings retains persistence; the layout only renders sidebar width
and visibility. Exact consumer-to-contract registrations remain in the boundary policy.

### Provider and resource composition

Keep Provider declarations beside the application or presentation state they expose. Port files
contain contracts only. These declarations may compose other application owners through injected
contracts, but cannot select concrete external implementations. Pure value defaults are permitted.

Production bindings live in feature-specific modules under `lib/app/bootstrap`; `main.dart` invokes
the resulting startup flow. Do not replace scattered bindings with one growing universal container.
Tests override the same Provider identities or inject the same constructor contracts. Test factories
belong in test support and cannot become production fallback implementations.

Every resource has one explicit lifetime owner. Preserve Provider identity, family keys, scope,
caching, automatic disposal, startup order and joined shutdown when relocating declarations or
bindings. Construction failure releases already acquired resources. Missing required production
bindings fail at assembly, before the affected workflow starts; they cannot silently select a fake,
an unguarded native path or a second runtime. Validate normal and failure bootstrap with the same
production binding roster used by the application.

`AmeProviderAssembly` owns the single root Riverpod container. Create its lifetime owner before
acquiring background resources so the existing reverse-order shutdown joins those resources before
disposing the container. Before disposal, assembly awaits the mounted application's retirement through
`AmeApplicationMount`: replace the root widget and finish the framework frame, including after the
native window is hidden. This retires presentation subscriptions and callbacks while their Providers
remain valid. Unmounted bootstrap failure requires no frame. Feature binding modules supply typed
overrides and required-port rosters;
assembly reads those required ports before publishing the container through `UncontrolledProviderScope`.
Failed validation disposes the unpublished container. `acquireAmeApplication` retires already acquired
resources through the existing shutdown coordinator and preserves both acquisition and cleanup
failures. This owner contains container lifetime and validation only; feature modules retain concrete
service selection and application owners retain workflow policy.

`LibraryReadBindings` supplies the same catalog to startup loading and the catalog/folder Providers.
It selects native preview and source-reader adapters with one foreground-read activity contract.
The application source-scheduler Provider constructs and retires its scheduler from the reader port;
neither image widgets nor image providers construct a replacement native reader. The existing image
copy owner retains acquired-lease closure, including after container or widget retirement.

`LibrarySynchronizationBindings.production()` selects the native lifecycle gateway and the
application polling controller, then binds that same controller to the retained bootstrap lifecycle
owner. The application constructor accepts only an Ame gateway; generated policy still controls
production cadence, and test-only constructors retain timing/failure injection. The inactive
synchronization fixture exists only in test support.

`LibraryDuplicateBindings` selects exact-analysis/query, gallery-annotation and duplicate-review
ports. Its exact service is shared with `LibraryExactAnalysisBindings`, which constructs the one
analysis controller and scheduler using the existing foreground-read authority. The runtime binding
owns joined, idempotent close followed by notifier disposal; application owners retain admission,
cancellation and publication policy. Required production Providers cannot fall back to an absent
scheduler or a second controller. Test support explicitly selects inactive scheduling where needed.
Duplicate adapters translate native failures into Ame-owned code/message values.

`libraryOrganizationBindings` supplies organization, batches, review, archive, cleanup, conflicts and
sidebar-order ports. Native task wrappers own bridge handles and event conversion; the existing
archive/cleanup controllers retain cancellation, terminal-result admission, handle retirement and
post-commit publication. Required binding does not create an operation or grant confirmation.

Classification runtime and model-installation composition follow the
[scoped lifetime contract](workflow-ownership/dart-presentation-and-composition.md#classification-composition).
Their port definitions and required Provider identities follow the same rules above.

The workbench and startup-failure shell bind the same system-accent source. The window adapter
owns the native channel and color conversion. The theme builder subscribes for its mounted lifetime
and rejects a late initial read. The startup shell supplies a sanitized copy action through the
platform contract. The diagnostics page renders that result without access to the raw failure.
Flutter services may supply keyboard and asset APIs to views. The dependency check also inspects
direct services imports for clipboard and native channel references in presentation and bootstrap.
Keep those calls in the platform implementation and inject the capability at startup.

### Presentation ownership

Pages compose surfaces and connect user intent to application entrypoints. Widgets render bounded
input and own local framework interaction. Presentation coordinators own view-only lifetimes such
as selection geometry, viewport continuity and popup sequencing; catalog authority, persistence and
background execution remain in application owners.

Widgets and coordinators must not import pages. A page composes another feature through an explicit
navigation destination or application contract, not that feature's internal widget implementation.
Keep feature-specific widgets in their feature. Place a visual primitive in `lib/app/presentation`
only when its inputs and behavior are independent of feature policy.

Framework rendering and navigation capabilities use typed presentation contracts, with concrete
selection in bootstrap. They remain separate from framework-independent application ports. The
[workbench binding](workflow-ownership/dart-presentation-and-composition.md#workbench-destinations) and
[preview rendering](workflow-ownership/dart-gallery-and-viewer.md#preview-image-construction) contracts
own those boundaries. The read-only `app/window/ame_runtime_platform.dart` host fact is an admitted
desktop contract; its conditional implementation files are private to that platform boundary.
`app/window/ame_build_identity.dart` exposes the compiled Flutter build name and number to Settings
and bootstrap diagnostics. It is a read-only desktop fact, without native calls or feature policy;
its named presentation admission does not expose other window implementations.

Assign a class by its responsibility rather than its `Controller`, `Service`, `Page` or `Widget`
suffix. Moving a file does not justify moving cancellation, query-generation or source-lease
authority to a different layer. Preserve complete lifecycle owners under ADR 0025.

### Rust ownership

Retain the existing domain, ports, application, adapters and bridge API modules. Domain models and
port signatures expose Ame contracts. Business use cases consume ports; adapters own engine calls,
SQL and persistence implementation. Bridge APIs translate requests/results into application calls.
The crate-root `journal_broker`, `windows_usn` and `classification_worker` modules and Cargo binary
entrypoints have native adapter ownership. They follow the same rules as `adapters`, including after
alias or re-export resolution. Other root facades, including `lib.rs`, follow application dependency
rules; their public exports cannot hide a native dependency from a consumer. Only the exact
[tool exports](workflow-ownership/native-composition.md#native-tool-entrypoints) retain native exposure.

Pure rules shared by use cases and persistence validation belong to domain. Adapters re-evaluate
those rules against transaction-local state before committing; they cannot import application
orchestration or bridge entrypoints to obtain them. Moving a rule does not move its transaction,
stale-state check or cancellation boundary.

Production factories may construct concrete adapters in explicitly identified composition functions
or runtime hosts, including the catalog-session boundary. Such admission is scoped to named owners,
not every file under `application`. Factories own construction and retirement, while use cases retain
policy and adapters retain transactions. A factory exemption does not admit SQL, engine types in
public contracts or concrete dependencies in unrelated application code.

Retained native factories follow the [scoped composition contract](workflow-ownership/native-composition.md).
Its exact registrations distinguish accepted technical boundaries from the fixed migration inventory;
each retains its invariant, regression owner and replacement path.

The validation inventory must name the admitted Rust composition functions and their lifetimes.
An existing construction call alone is not evidence that the surrounding module is a composition
root. Establish the affected seam when responsibilities conflict; do not mechanically move every
production factory, split crates or change bridge visibility to satisfy a directory pattern.

### Future changes and exceptions

Before adding a capability, identify its feature, layer, public contract, state/resource owner and
proving regression. Extend the narrow existing owner or introduce an independent owner under
ADR 0025. Do not place new behavior in a large facade merely because it already imports the inputs.
Update paths, public exports, production bindings, tests and necessary documentation together.

The dependency check must report the source, resolved target and violated rule. A temporary exception
names an exact file or symbol, the dependency, its owning responsibility, reason, focused coverage
and a removal condition tied to an execution slice. No directory-wide exemptions or automatic
acceptance of new violations are allowed. Remove an exception in the same change that closes it.
Permanent exceptions require an accepted amendment explaining their invariant and replacement path.

The fixed rollout inventory retains migration provenance. Retired violations are not templates for
new code; dependency checks reject their return. Current composition admissions remain the exact
technical exceptions documented above. Later migrations require their own scoped plan and preserve
the existing baseline rather than accepting a new inventory of arbitrary violations.

## Alternatives

- Keep interfaces and implementations together everywhere: reduces initial navigation but leaves
  application consumers coupled to bridge imports and makes production construction difficult to audit.
- Use global type-based directories for all features: separates file kinds but spreads one workflow
  across the repository and weakens feature ownership.
- Require an interface for every function or a package for every capability: adds forwarding and
  public-surface cost without a concrete replacement or lifecycle boundary.
- Move files only: improves naming while preserving reverse dependencies and mixed state authority.

Feature-local layers with explicit composition retain the current product boundaries and make
dependency rules enforceable without those costs.

## Consequences and risks

More explicit bindings and a limited set of new directories increase initial navigation. Relocating
Provider declarations can change identity or disposal if duplicated; startup construction can also
lose a cleanup path. Adapter extraction must preserve exception conversion, opaque-handle ownership
and source guards. Tests, tool references and generated-code boundaries move with the affected owner.

This decision admits no new package, model, schema, archive format or engine. Original-media safety,
licensing, runtime resource budgets and approved UI behavior retain their existing owners. A change
to any of those contracts needs its separate decision and verification rather than a layout label.

## Validation and rollback

Validate dependency checking with admitted and rejected imports, exports, conditional paths,
cross-feature cycles and narrow exception removal. Keep parser behavior and rule configuration
testable; text matching against one import spelling is insufficient. Include handwritten Dart and
the scoped Rust boundaries while excluding only genuinely generated or admitted vendored output.

For each migrated boundary, prove production/test assembly, adapter substitution and the affected
success, failure, cancellation, disposal and stale-completion paths. Follow
[quality-gate ownership](../acceptance/quality/verification-workflow.md#delivery-and-verification) for automated and
client verification. The owning acceptance records retain structural and behavior evidence for the
delivered scope; subsequent changes require their affected verification rather than relying on this status.

Each delivery slice includes moves, imports, bindings, tests and documentation in one reversible
unit. Revert the owned slice through an ordinary follow-up commit if its behavior cannot be retained;
preserve catalogs, decisions and source media. Replace this target only through a superseding ADR
that records the ownership problem and migration path. Rollback never authorizes history rewriting.
