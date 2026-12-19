# Releasing DAC

Releases are built by `.github/workflows/release.yml` when a `v*` tag is pushed.
The workflow only creates a **draft**; the owner publishes it by hand. Pushing a
release tag and publishing a draft both need the owner's approval (see Standing
delegation in `AGENTS.md`).

## Version

The version lives in these places, which must agree:

- `tools/package-manifest.json` `archiveRoot` (`DAC-<version>-windows-x64`): the
  release workflow reads the version from here and refuses any other tag.
- `src/policy.hpp` `kVersion`, and the `--help`/`--version` text in
  `src/standalone.cpp`; the About text in `src/platform.hpp`.
- `resources/dac.rc` `FileVersion`/`ProductVersion` strings (numeric fields stay
  `0,1,0,0` until the base version changes) and `CMakeLists.txt` `project(VERSION)`
  plus the `standalone-cli-version` test pattern.
- `installer/DAC.iss` `OutputName`, `AppVersion`, `VersionInfoProductTextVersion`.
- File names in `tools/*.ps1` and `.github/workflows/windows-ci.yml`. After editing
  either workflow, update its pinned SHA-256 in `tools/ci-windows.ps1`; the CI
  self-test (`tools/test-ci.ps1`) fails until it matches.

`git grep -n "<old version>"` finds them. Leave historical records (for example
`docs/PUBLICATION.json` and dated sections of `docs/VERIFICATION.md`) and the
safety harness pins (`tools/Safety.Common.ps1`, `tools/test-safety*.ps1`,
`docs/REAL_HARDWARE_SAFETY.md`) unchanged: the harness pins one exact candidate
build and is re-pinned only by its own procedure.

## Cutting a release

1. On an agent branch, set the date in the version's `CHANGELOG.md` heading
   (`## 0.1.0-alpha.1 — YYYY-MM-DD`). The section body becomes the release notes;
   staging requires exactly one section for the version, a valid calendar date
   and a nonempty body.
2. Merge to `main` through a pull request whose `Windows x64 validation` passes.
3. With the owner's approval, tag the merge commit and push the tag:

   ```powershell
   git tag -a v0.1.0-alpha.1 -m "DAC 0.1.0-alpha.1" <merge commit>
   git push origin v0.1.0-alpha.1
   ```

4. Wait for the **Release** workflow. Its build job repeats every CI phase on the
   tagged commit; its draft job creates the draft release with five files:
   Setup, portable ZIP, a `.sha256` for each, and `SHA256SUMS.txt`.
5. Review the draft on GitHub: title, notes, prerelease flag, file names and
   checksums. Optionally download Setup on a test machine and check its hash.
   Compare local `Package` and `Installer` results with the hosted checksums.
   The `v0.1.0-alpha.1` tag predates the fixed UTC payload timestamps. Rebuilding
   that tag in another time zone can produce different Setup bytes. Use the
   hosted checksum for the distributed file. Later builds use fixed UTC times.
6. The owner publishes the draft. To abandon it instead, delete the draft and the
   tag, fix the problem, and tag again.

## Signing

Release files are unsigned, and the notes say so. Adding Authenticode signing is
a separate decision: it changes the workflow, needs a certificate or signing
service and its secrets, and changes the installer checks that currently
require `unsigned`.
