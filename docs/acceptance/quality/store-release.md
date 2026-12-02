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

Use PowerShell 7, GitHub CLI, WinGet and Windows SDK 10.0.26100 in a Windows user session with an
eligible Entra account already authenticated through Windows Web Account Manager. Store submission
credentials and WinGet authentication are separate. `--skip-license` skips license retrieval only;
an empty hosted Windows runner cannot use the submission secret as a WinGet login. This repository
does not register a self-hosted runner or silently open an interactive login.

Configure the same three Store API credentials in the process environment and authenticate `gh`
for repository artifact access. Run with the admitted package run, its artifact and exact submission ID:

```powershell
./tool/release_retrieve_store.ps1 `
  -PackageRun '<package run ID>' -PackageArtifact '<store-msix artifact ID>' `
  -Architecture arm64 `
  -SubmissionId '<Store submission ID>' -OutputDirectory build/store-signed/first `
  -WaitMinutes 30
```

Use `-Architecture x64` for the x64 package (the default). Retrieval selects that architecture in
WinGet and the attached asset name. Retain each architecture's exact package-run and submission IDs.
Packages submitted together share one submission ID; retrieve each using its own immutable package
artifact and per-package digest marker. The retrieval command and receipt format are unchanged.

The command waits at most the requested interval (0–45 minutes). Pending publication saves status
without downloading or uploading. Use a new output directory on retry. A published submission is
downloaded through WinGet with silent authentication, without dependencies or an offline license.
The downloaded version must match the candidate exactly; a previous CDN version or a newer Store
version stops publication. WinGet does not guarantee historical Store version selection.

The output contains the unchanged signed package and a digest receipt. Before publishing the first
package, verify install, launch and applicable offline-license behavior in an isolated guest,
including any Windows framework dependencies. A valid signature alone does not establish that a
license-free offline installation is supported for this product.

After that acceptance, repeat with a new output directory and `-Publish` to download, validate and
append the package to the existing matching GitHub Release. The command checks the tag's source
commit and the remote asset digest. It never creates a release, changes a tag, replaces an asset
or re-signs the package. A repeated same-digest upload is a no-op. MSI and portable assets remain
untouched. Keep the original preparation artifact until the Store round trip is complete; hosted
retention is 90 days.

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
WAM download and signed Ame deployment remain separate verification steps; fixture results do not
establish Store certification or deployment.

References: [submission API](https://learn.microsoft.com/en-us/windows/uwp/monetize/manage-app-submissions),
[submission prerequisites](https://learn.microsoft.com/en-us/windows/uwp/monetize/create-and-manage-submissions-using-windows-store-services),
[WinGet download](https://learn.microsoft.com/en-us/windows/package-manager/winget/download),
[WAM authentication implementation](https://github.com/microsoft/winget-cli/blob/master/src/AppInstallerCommonCore/Authentication/WebAccountManagerAuthenticator.cpp).
