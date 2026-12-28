# Release notes

This directory owns the user-facing changes shown on GitHub Releases.

Create one UTF-8 Markdown file named exactly after its release tag, such as
`v0.1.0-alpha.2.md`. Describe changes since the previous version, grouped by Conventional
Commit type: `feat` → Added, `fix` → Fixed, `refactor` → Changed, `perf` → Improved or Changed,
`revert` → Changed or Removed, `docs` → Documentation, `security` → Security, and `chore` →
Maintenance. Omit empty sections and routine `style` or `test` changes. Keep investigation reports,
unverified observations, CI results and audit records out of release notes.

Translate category headings to match the language of the release notes. Chinese notes use 新增,
修复, 调整, 优化, 移除, 文档, 安全更新 and 工程维护 for the corresponding categories above.

## Downloads and version comparison

Include concise download and upgrade guidance after the change list: Store and GitHub package
options, architecture selection, installation or extraction steps, and applicable in-app updates.
Explain update-only assets when they appear alongside user-installable packages. State relevant
signing information and distinguish Store availability from GitHub publication when necessary.

End with a full-changelog link comparing the previous published release tag with this release tag.
Use the actual release baseline, not the latest development commit. For an initial release with no
previous tag, omit the comparison. Store release-note fields retain localized changes and relevant
notices; download instructions and GitHub comparison links belong to the GitHub release body.

## Additional version context and notices

Ordinary releases use the categorized changes, download guidance and version comparison above.
Add concise user-facing context when the release has a milestone or consequences that affect
installation, upgrading or use:

- First Beta, release candidate, stable release or major version: explain the milestone, main
  changes and intended audience. Avoid repeating unchanged release-stage descriptions each time.
- Special upgrade requirements: describe affected versions, data-format or compatibility changes,
  required actions and any downgrade restrictions.
- Confirmed known issues: state the affected behavior, triggering conditions where known, and an
  available workaround. An unresolved cause does not exclude a confirmed user-facing issue; omit
  speculative causes and investigation details.
- Defective or withdrawn releases: identify the affected version and recommend a replacement or
  another concrete recovery action.
- Security, platform-support or distribution changes: explain the user impact and any required
  action.

Place a short milestone introduction before the change list. Put essential upgrade or defect
notices where users can see them before installing, using an appropriate GitHub `IMPORTANT` or
`WARNING` Alert under the [documentation standard](../development/documentation.md). Include only
applicable notices, without duplicating the change list or turning it into an acceptance report.
Carry relevant notices into localized Store notes in plain text, following the
[Store release procedure](../acceptance/quality/store-release.md#subsequent-submissions).

## Publication

Publish each new version to GitHub Releases and Microsoft Store together. Prepare the GitHub
notes and [localized Store notes](../acceptance/quality/store-release.md#subsequent-submissions)
for the same tag. Select `github-and-store` in **Release / Windows**. Track GitHub publication
and Store submission separately so a retry can target just the channel that needs it.

Commit the notes to `main` before dispatching the release workflow. The publisher reads the
matching file from that dispatch's immutable workflow commit and uses its contents as the release
body. Missing, empty or invalid notes stop publication. Rerunning publication synchronizes the
body while retaining already verified package attachments. There is no generated-notes fallback.

## Versions

- [v0.1.0-beta.11](v0.1.0-beta.11.md)
- [v0.1.0-beta.10](v0.1.0-beta.10.md)
- [v0.1.0-beta.9](v0.1.0-beta.9.md)
- [v0.1.0-beta.8](v0.1.0-beta.8.md)
- [v0.1.0-beta.7](v0.1.0-beta.7.md)
- [v0.1.0-beta.6](v0.1.0-beta.6.md)
- [v0.1.0-beta.5](v0.1.0-beta.5.md)
- [v0.1.0-beta.4](v0.1.0-beta.4.md)
- [v0.1.0-beta.3](v0.1.0-beta.3.md)
- [v0.1.0-beta.2](v0.1.0-beta.2.md)
- [v0.1.0-beta.1 — known relocation defect](v0.1.0-beta.1.md)
- [v0.1.0-alpha.3](v0.1.0-alpha.3.md)
- [v0.1.0-alpha.2](v0.1.0-alpha.2.md)
- [v0.1.0-alpha.1](v0.1.0-alpha.1.md)
