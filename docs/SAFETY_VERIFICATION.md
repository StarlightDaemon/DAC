# DAC safety harness verification

## Evidence checks added after the December 6 installation

The verifier checks the candidate hashes and source recorded in the preflight,
including for older schema 1 evidence. A schema 2 capture stores digests of
registry values. The verifier converts earlier Run entries in memory for comparison.
The candidate and its pins are unchanged. New runtime fixes in source are outside
that candidate and require a separate build and review before physical testing.

## Post-install verifier correction (2026-12-06)

The owner's first attended Stage 1 run (installation only, 2026-12-06) on the
pinned `ea418f9f…` Setup installed silently, with no prompts. The post-install
verifier passed `payload` (28 files), `preservation` and `noCurrentController`,
but reported `integration` FAIL ("Current-user uninstall name or install
location differs"). The failure was in the check, not the installation: it
required the HKCU uninstall `DisplayName` to be exactly `DAC`, while the shipping
`installer/DAC.iss` sets no `UninstallDisplayName` (only fixture builds do), so
Inno Setup writes AppName and AppVersion, `DAC 0.1.0-alpha.1`. The owner read
the uninstall entry by hand: name, version, publisher, install location and
uninstall command were all the expected values. Because the check stopped at the
name, its uninstall-command and Start Menu shortcut steps did not run on that
machine.

The check now compares the whole shipping registration exactly (see step 6 of
the [runbook](REAL_HARDWARE_SAFETY.md#installation-only-procedure)):
`DisplayName` `DAC <version>`, `DisplayVersion`, `Publisher`, `InstallLocation`
and `UninstallString`, with version and publisher taken from the pinned identity.
Each field has its own failure message. The Setup, its receipt and the pin are
unchanged, so no re-pin was needed.

| Check | Result |
| --- | --- |
| `test-safety.ps1` | 51 checks passed against the retained Setup and ZIP (was 35). New: the pinned version matches the pinned Setup and package names; shipping `DAC.iss` sets AppName `DAC`, the pinned AppVersion and publisher, and `UninstallDisplayName` only in fixture builds; a shipping-style registration is accepted, with a letter-case and trailing-separator variant of the folder; bare `DAC`, fixture, other-version and wrong-case names, wrong or missing version, wrong publisher, wrong or missing folder, wrong uninstall command and an absent entry are each rejected with their own failure; the post-install verifier uses the shared check. Data only: no registry write, installation or product launch. Restoring the old `DAC` expectation makes the suite fail. |
| `test-safety-observer.ps1` | 4 checks passed on the private desktop, with a test runner built from this change (product sources unchanged). |
| Publication audit | The CI `Release`, `Package`, `Installer` and `Audit` phases passed locally on this change; the audit reported zero findings. |

Stage 1 needs the corrected verifier rerun on the target (read-only) before it
can be recorded as PASS; that rerun, and Stage 2, still need the owner's approval.

## Current alpha.1 candidate

The harness pins the guided 0.1.0-alpha.1 Setup
`ea418f9f98848bfbb54bdd87fc8b6a909ec6255927fcd81c0bfb6fb48eb96da8`. Its receipt is
from a clean local build of `998e2f1e7f87ac9a0d279e22fd6b15bbf6f76093`, whose
product and test sources equal the `v0.1.0-alpha.1` tag. The
[operator runbook](REAL_HARDWARE_SAFETY.md#pinned-candidate-and-receipt-trust)
lists the exact Setup, receipt, ZIP and executable digests. Executed 2026-12-05.

| Check | Result |
| --- | --- |
| Release assets | The Setup, the ZIP and both `.sha256` files are byte-identical to the `v0.1.0-alpha.1` draft release assets (GitHub's SHA-256 digests). `DAC.exe` is unchanged from the previous pin. |
| Shipping installer | The CI `Installer` phase on the clean `998e2f1` checkout, with the pinned Inno Setup 7.1.0 compiler and the release ZIP, produced two byte-identical unsigned installers. Both passed shipping verification, including the source receipt, all 28 decoded payloads and their fixed UTC file times. Runtime privacy (59) and integrity (51) regressions passed on PowerShell 7.7.0. |
| Safety fixture | All 35 checks passed against the retained Setup and ZIP. The harness accepted the new candidate and rejected changes to Setup, its receipt, its checksum and the ZIP. Separately, the previous `0fde83d` Setup and the superseded local release-candidate Setup (`9bd1d772…`) were both rejected as wrong artifacts. |
| Observer fixture | All four checks passed on the private desktop with a fresh profile, using a test runner built from identical product and test sources. The observer rejected a stale start time and a foreign owner, observed the retained process exit, and confirmed production state was unchanged. |
| Publication audit | The CI `Audit` phase on this change reported zero findings. |

This Setup offers "Open DAC and choose display settings" on its Finish page for
a fresh interactive install. Stage 1 clears that box or runs Setup with `/SILENT`
(see the runbook). Installation, visible wake and physical monitor power still
require separate approval.

## Previous alpha.1 candidate (superseded 2026-12-05)

The harness pinned `0fde83dc10a83b7067d5652404e4a7e030010e39` (Setup
`e46448666dfaf73601f100f6992ac6d8fe24b9c0799d9c3c1e6b47340023a951`), the
alpha.1 build before the guided installer. The
portable ZIP came from the successful [Windows x64 run on main](https://github.com/StarlightDaemon/DAC/actions/runs/47281975230).
The harness now rejects this Setup.

| Check | Result |
| --- | --- |
| Portable ZIP | All 28 entries matched the allowlist, all 27 internal file checksums matched, and rebuilding the ZIP from its entries reproduced the downloaded bytes. |
| Shipping installer | A clean checkout of the candidate and the pinned Inno Setup 7.1.0 compiler produced two byte-identical unsigned installers from the hosted ZIP. Both passed shipping verification, including the source receipt and all 28 decoded payloads. The separate offline integrity suite passed 48 checks. |
| Publication audit | The local audit of source history, worktree, ZIP contents and the shipping installer reported zero findings. |
| Installer runtime privacy regression | PowerShell 7.6.9 exceeded the suite's two-minute limit locally. On the same installer, PowerShell 7.7.0 passed all 59 checks within the original limit. |
| Safety fixture | All 35 checks passed against the retained Setup and ZIP. The harness accepted the new candidate and rejected changes to Setup, its receipt, its checksum and the ZIP. A separate check rejected the previous dev installer. |
| Observer fixture | All four checks passed on the private desktop with a fresh profile. The observer rejected a stale start time and a foreign owner, observed the retained process exit, and confirmed production state was unchanged. |

Both harness suites used the retained candidate files. The observer ran the
alpha.1 executable for a bounded interval on the private desktop. Installation,
visible wake and physical monitor power still require separate approval.

## Historical dev candidate

Candidate source: `afcabcfc34a851dbbf400a98cc390e1fb3845f22` (clean tree).
Execution date: 2026-11-24. These are development receipts, not live installation
or display qualification.

Read [REAL_HARDWARE_SAFETY](REAL_HARDWARE_SAFETY.md) for the trust boundaries,
tool interfaces, recovery procedure, installation steps, progressive field matrix
and machine-specific authorization checklist.

### What this change contained

Only new files: the runbook and this note, `Safety.Common.ps1` (pinned candidate
identity, safe local reads, state inventory, 28-file comparison and redacted
evidence helpers), `safety-preflight.ps1`, `safety-verify-installed.ps1`,
`safety-observe.ps1`, `test-safety.ps1` and `test-safety-observer.ps1`. No
production source, installer, package manifest, existing test inventory or CI
control changes. The safety tooling is outside the 28-file shipping allowlist.

The tools replace an earlier harness that pinned a pre-rebase 19-file installer.
They pinned the dev candidate recorded above and took the
payload count from one pinned value instead of repeating it.

### Commands and outcomes

| Check | Result and practical limit |
| --- | --- |
| CI `Release` phase on the candidate commit | Configure, build and the reviewed 30-test suite passed with zero failures, errors or skips. Private-desktop and simulated-power fixtures only. |
| CI `Analyze` phase | Production analysis passed with zero defects. |
| CI `Package` phase | Independent Release builds had identical bytes; PE properties, package regression, package creation and normalized archive verification passed. |
| CI `Installer` phase | Pinned Inno Setup 7.1.0 verified; eight privacy-boundary checks passed; two independent Setup builds were byte-identical; both verified with all 28 decoded payload files; runtime privacy regression and the 48-check integrity regression passed. Fixture Setup only; no installation. |
| `test-safety.ps1` against the candidate Setup and ZIP | 33 checks passed: canonical acceptance; wrong Setup, receipt, checksum and ZIP rejection; all 28 payloads; installed-tamper and extra-file preservation; path and reparse rejection; redaction; permission failure; unchanged host state; foreign process survival; incomplete baseline rejection; syntax and inactive-tool surface. No product launched. |
| `test-safety-observer.ps1` on the existing private-desktop runner | 4 checks passed: wrong start time and injected foreign owner rejected; identity-matched host exit observed through a retained handle; production state unchanged. Fresh test profile, bounded 12-second runtime, no presentation and no DDC command. |
| CI `Audit` phase on the final worktree | Publication-privacy audit passed with zero findings, including history from the publication root, the worktree, the portable package and the shipping Setup. |

The CI `Debug` phase and the CI-driver regression (`test-ci.ps1`) were not rerun
for this change; hosted CI covers them on the pull request. Earlier October results
for the old candidate are historical and are not carried forward.

### Evidence and remaining gates

Build outputs and private fixtures stay in ignored folders and are not committed.
The candidate Setup, ZIP and receipts are kept outside the repository by the
owner's workspace; the runbook's re-pinning section says how to refresh them.

The tests ran on the development host, not on the three-display qualification
machine. Preflight was exercised only through the regression script's read-only
host observations; it was not run with `-Capture` against any real machine.

No shipping Setup execution, physical screen obstruction, login registration,
production preference modification, physical DDC, restart, external recovery
configuration or automatic main-PC termination was performed. Inno fixture
success does not establish physical Installed Apps, Explorer or tray behavior.
No automatic independent recovery channel is demonstrated. Manual/off-device
recovery and operator-confirmed visible outcomes remain mandatory; all-covered
wake and physical monitor power remain unqualified.
