# Release gate

Status: binding scoped requirements under [quality-gates](../quality-gates.md).

Read this file when its workflow applies. Use the parent index to select shared workflow and
execution safeguards; the roadmap owns current delivery order and acceptance status.

## Release gate

Run **Release / Windows** on `main`. It reads the version from `pubspec.yaml`, drops the build
suffix, checks Rust's version and resolves the existing `v<semantic-version>` tag. It builds x64
and ARM64 together. Choose one target.

| Target | Result |
| --- | --- |
| `build` (default) | Verify packages and retain both MSIX files without publishing. |
| `github-and-store` | Publish and verify GitHub assets, then submit both MSIX files. |

For publication, prepare the [localized Store notes](store-release.md#subsequent-submissions)
and commit `docs/releases/<tag>.md` to `main`, following the
[release-note guide](../../releases/README.md). The publisher reads that version's Markdown from the
dispatch's immutable workflow commit and uses it as the GitHub Release body. Missing or empty notes
stop publication; reruns synchronize the body while preserving verified attachments.

The reusable gate builds the application and broker without signing, stages one immutable
manifest-bound Windows x64 bundle, and independently verifies its complete file list, lengths,
SHA-256 hashes, source commit, tag ancestry, executable architecture and broker protocol.
The release gate runs Daily's eight existing components against that same source commit, alongside
packaged process ownership/restart, bridge smoke and synthetic performance acceptance. All components
and candidate checks must pass before the candidate proceeds to the read-only portable
packager and the no-checkout, write-authorized GitHub Release publisher.

For independent unsigned-candidate validation:

```powershell
./tool/release_verify_windows_candidate.ps1 `
  -CandidateRoot "<downloaded candidate directory containing manifest.json and payload>" `
  -Tag "v0.1.0" `
  -SourceCommit "<exact 40-character release source commit>"
```

For an already verified unsigned Windows Release directory, the portable packager accepts no
publisher parameter:

```powershell
./tool/release_package_portable_windows.ps1 `
  -Tag "v0.1.0" `
  -ReleaseRoot "<verified unsigned Windows Release directory>"
```

Every release must contain both the portable ZIP and MSI. The read-only
`release_package_windows.yml` workflow creates both from the same verified candidate; the MSI
includes the pinned offline models. It validates the installer database and emits one immutable
artifact containing the two packages and their separate SHA-256 outputs. Neither package is optional.
`release_publish_windows.yml` creates a draft, uploads both files, and verifies both remote digests
before publishing it. A failed upload leaves a new release in draft. Existing matching attachments
are retained; conflicting attachments are never overwritten.

The [command reference](commands.md#repository-command-reference) retains local installer commands.
A separate [Store release procedure](store-release.md) owns MSIX preparation, submission and
authenticated retrieval of Store-signed attachments after publication.
A supplemental installer uses the same verified candidate source and payload, actual installer
checks and a retained receipt; it must preserve existing assets and the version tag. Candidate
runtime results remain reusable for identical bytes.

Use **Release / Windows maintenance** to validate reuse without building (`validate`), select an
older tag, build one architecture, or add missing assets with `github-x64` or `github-arm64`.
Only the first publisher of a joint release creates the release and writes its notes. Additional
architectures and repairs attach files to the published tag without editing the description.
Leave the run ID blank for automatic x64 reuse, enter `none` for fresh gates or specify a producer
run. Only `build-arm64` can reuse a native run from the same branch. Branches other than `main`
support validation and `build-arm64` only.

Signed x64 operations require an exact `AME_WINDOWS_EXPECTED_PUBLISHER` repository variable,
the protected `windows-production-signing` environment, an authorized reviewer and production
PFX secrets. Authenticode admission and signed candidate verification apply only to this channel.
Run the local signed gate with the following command.

```powershell
./tool/release_verify_candidate.ps1 `
  -ExpectedBrokerPublisher "<exact Authenticode signer subject>" `
  -SignedBrokerBinaryPath "<signed x64 cedarflake_ame_journal_broker.exe>" `
  -SignedApplicationBundlePath "<immutable signed Windows Release directory>"
```

The portable archive is written under `build/release-artifacts/` with one `Cedarflake-Ame/`
root. It includes the broker executable but never installs, repairs, starts or removes an SCM
service on extraction. Unsigned and signed clients can use an already installed compatible broker
under the same caller/root-access policy.

Publication remains manual and main-only. The version tag must resolve to the
manifest-bound source, which must be an ancestor of the workflow definition's commit.
The publisher has no checkout or repository-script execution; it rechecks both package SHA-256 values and
refuses conflicting or unprovable existing assets. After publication, the reusable verifier
downloads both exact assets and checks their API digests against the packager outputs. Its package
pair verifier comes from the immutable workflow commit so older release tags remain verifiable.
It validates ZIP paths and bounded expansion, then rechecks unsigned
executable identity or, in the signed channel, both signatures and the exact publisher. It also
checks the broker protocol and removes extraction scratch storage.

Compare the published Release body with `docs/releases/<tag>.md` at the immutable workflow commit,
allowing line-ending normalization. Record the comparison and final asset identities in
[release acceptance](../unsigned-windows-release.md) before closing publication.

The Windows workflow verifies each architecture after publication. Rerun a failed verification
job to check its original package digests again. External x64 verification defaults to unsigned
and can be configured for signed
artifacts through `AME_WINDOWS_RELEASE_SIGNING_MODE=signed` and
`AME_WINDOWS_EXPECTED_PUBLISHER`. The optional signing Environment and publisher variable do
not block unsigned publication.

When a retained real-library catalog needs release qualification, run the separately authorized
read-only acceptance with its two approved roots and explicit authorization token. It does not
silently scan or modify real media.
