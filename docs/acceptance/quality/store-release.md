# Microsoft Store release procedure

[ADR 0045](../../architecture/0045-microsoft-store-distribution.md) owns identity, signing and
deployment. The [roadmap](../../roadmap.md#microsoft-store-distribution) owns activation and remaining
verification. MSI and portable release publication continue through the existing release gate.

## Prepare and publish the first Store version

After an unsigned main `Release / Candidate Windows` run succeeds, dispatch
`release_store_windows.yml` from `main` with `operation: prepare`, the exact release tag, that run ID
and its immutable `Cedarflake-Ame-<tag>-unsigned-<run>-<attempt>` artifact ID for x64, or
`Cedarflake-Ame-<tag>-arm64-unsigned-<run>-<attempt>` for ARM64. Select the matching `architecture`
input; it defaults to x64. The workflow verifies
producer provenance and payload before generating the unsigned MSIX. Keep its `store-msix` artifact
and `msix-package.json`; submission and retrieval use those same immutable bytes and receipt.
ARM64 preparation uses a native Windows ARM64 host and names its output artifact
`store-msix-arm64-<run>-<attempt>`; x64 retains `store-msix-<run>-<attempt>`. Prepare both from the
same tag to retain the same application and Store version. Each package uses the same reserved Store
product; separate MSIX files are sufficient.
The successful main candidate workflow also retains `store-msix-arm64-<run>-<attempt>` after native
ARM64 package validation. That immutable artifact can be submitted directly without a second
preparation run. Artifacts from branch validation runs are not admitted for Store submission.

Complete the first publication in Partner Center, including listings and age ratings. Upload the
selected MSIX packages and add `Ame package SHA-256: <sha256 from msix-package.json>` as a separate
line for each package in the certification notes. Retain the submission ID from Partner Center.
This binds manual first publication to the same retrieval checks as subsequent automated submissions. Product-page
experiments are optional listing A/B tests, not the initial submission.

## Subsequent submissions

Associate an Entra tenant and application with Partner Center and grant the required submission
role. Configure these secrets in the existing protected `windows-production-signing` environment:

- `AME_STORE_TENANT_ID`
- `AME_STORE_CLIENT_ID`
- `AME_STORE_CLIENT_SECRET`

The Store identity's MSA application ID is not a substitute for this Entra application. Credentials
are supplied through the environment; never place them in workflow inputs, receipts or source files.

Dispatch `Release / Microsoft Store` with `operation: submit` and the admitted package run
and `store-msix` artifact IDs. For a release containing both architectures, select `architecture: all`:
`artifact_run` and `artifact_id` identify the x64 MSIX, while `companion_artifact_run` and
`companion_artifact_id` identify the ARM64 MSIX. Both artifacts must pass their producer and release-tag
checks and contain the same source commit, release tag, application build, Store version and reserved
Store identity. Preparation remains a separate single-architecture operation.

Before submitting, prepare `docs/releases/store/<releaseTag>/release.json` and its localized UTF-8
plain-text files. The manifest's `releaseTag` must match the admitted MSIX receipt; its `languages`
maps each existing Store listing language to a text filename without the `.txt` extension. English
(`en`, `en-us`) and Japanese (`ja`, `ja-jp`) share their respective translations; `zh-hans` has its own.
Each text must contain 1–1500 characters. Use paragraphs or plain bullet characters rather than
Markdown formatting. Translate category headings as well as entries into each listing language,
preserving the release-note categories defined in the [release-note standard](../../releases/README.md).
These files belong to the immutable workflow checkout and are selected by the
package's release tag, independently of the checkout's current application version. Do not copy the
complete GitHub release announcement into this field.

The operation reads the last published submission and admits every listing language before creating
a draft. Missing files, invalid UTF-8, empty or overlong text, an unmatched version or an unmapped
language stop before draft creation. It creates one draft, uploads both packages in one ZIP and
commits once for publication after certification. It replaces only the selected architectures and
each existing `baseListing.releaseNotes`, preserving other listing fields, images, pricing and
unrelated package data. Selecting `x64` or `arm64` without companion inputs retains the
single-package entrypoint. An existing pending submission stops the operation and produces
`store-submission-conflict.json` with its ID, status, package metadata and last-published ID. The
diagnostic reads only that pending submission; it does not change, adopt or delete it. Private notes,
listing content and upload credentials are excluded from the retained record and job log.
Do not edit an API-created draft through Partner Center while the API is managing it; Microsoft's
API requires subsequent updates through the API.

Website and support-contact URLs are managed on Partner Center's Properties page. The submission
API's `websiteUrl` and `supportContact` listing fields are obsolete and writes are ignored; do not
use them as an automated metadata-update path. Complete any manual listing update separately from
an API-managed submission. The [base-listing contract](https://learn.microsoft.com/en-us/windows/uwp/monetize/manage-app-submissions#base-listing-resource)
defines which fields remain writable.

The `store-submission` artifact records the exact ID even if upload or commit fails. Dual-architecture
submissions retain an aggregate `store-submission.json` and compatible single-package
`store-submission-x64.json` and `store-submission-arm64.json` receipts. Certification notes retain each
package's digest marker plus a batch digest binding all inputs. Resume the same candidate with that
`submission_id` and both original artifact inputs; a single package cannot resume a dual-package
submission. Release notes have a separate certification-note digest binding their release tag,
listing languages and normalized text. Submit retries verify this binding and the actual listing
text, including an already committed or published submission; they never replace it with edited
local text. The text is checked after PUT and before and after upload, before commit. Preserve the
original versioned text for recovery. An already committed submission is queried without another
upload or commit.
If creation succeeds but the package-binding update fails, inspect the recorded draft before recovery;
it is not automatically deleted or adopted. Use `operation: status` with the
same package artifact and submission ID for a read-only status query. Status accepts either both
inputs or one architecture's artifact; it never changes a submission or reads local release notes.
Use Status for historical submissions without a release-notes binding. `PendingPublication` is not
`Published`; certification errors remain visible in Partner Center.

## Retrieve the Store-signed package

The optional local command requires PowerShell 7, authenticated GitHub CLI access to candidate
artifacts, and Windows SDK 10.0.26100 for signature validation. It reads Microsoft's Store catalog
and delivery endpoints without Store submission credentials or a WinGet sign-in.

```powershell
./tool/release_retrieve_store.ps1 `
  -PackageRun '<package run ID>' -PackageArtifact '<store-msix artifact ID>' `
  -Architecture arm64 -OutputDirectory build/store-signed/first
```

Use `-Architecture x64` for x64, the default. To retrieve both architectures, use `-Architecture all`,
provide x64 through `-PackageRun` and `-PackageArtifact`, and ARM64 through `-CompanionPackageRun`
and `-CompanionPackageArtifact`. Both candidates must have the same release tag, source commit,
application build and Store version.

The exact candidate version and architecture must be available in the Store catalog. The command
checks the delivery digest, Windows signature, Store signing authority, package identity and every
application payload file against the candidate. Output must remain beneath `build`, outside disposable
scratch storage. Reuse the same output directory to resume partial downloads and reuse verified
candidate archives and signed packages. A corrupted completed cache is rejected without replacement.

The output contains the unchanged signed package and a per-architecture digest receipt. Downloads
do not include an offline license or framework dependencies. This command does not install or launch
the package. GitHub Release attachment is optional and requires explicit authorization: `-Publish`
appends to the matching existing release, retains identical remote assets and rejects conflicts.
It never creates a release, changes a tag, replaces an asset or re-signs a package. Keep the original
preparation artifact available; hosted retention is 90 days.

## Evidence boundary

Local contract checks exercise actual package archives and receipt parsing, trusted producer
admission, wrong-version/build rejection, exact submission identity, preservation of unrelated
listing/architecture data, foreign-draft refusal, retry without another commit and same-name asset
conflict handling. Dual-package cases reject mixed release/source/build/identity inputs before
authentication, verify both ZIP entries and digests, retain compatible per-package receipts, require
the complete batch on recovery and revalidate the companion package before commit.
Release-note checks cover all language aliases, the 1500-character boundary, invalid encoding,
rejection before draft creation, preservation of other listing fields, changed text after PUT or
upload, interrupted recovery, published retries and status without local notes.
Submission entrypoint checks use a controlled HTTP transport; they do not contact
Partner Center. `release_test_store.ps1` belongs to both the release-tooling and Static gates.

The [Store acceptance record](../store-msix.md) owns live submission and publication results.
Store retrieval and signed Ame deployment remain separate verification steps; fixture results do not
establish Store certification or deployment.

References: [submission API](https://learn.microsoft.com/en-us/windows/uwp/monetize/manage-app-submissions),
[submission prerequisites](https://learn.microsoft.com/en-us/windows/uwp/monetize/create-and-manage-submissions-using-windows-store-services),
[WinGet download](https://learn.microsoft.com/en-us/windows/package-manager/winget/download),
[WAM authentication implementation](https://github.com/microsoft/winget-cli/blob/master/src/AppInstallerCommonCore/Authentication/WebAccountManagerAuthenticator.cpp).
