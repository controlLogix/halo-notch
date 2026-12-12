# Halo security review · 0.4.1

Reviewed 13 December 2026. This is a maintainer review of first-party code, configuration and distribution. It is limited to the repository, public release contents and isolated fixtures. Private client login files and real user prompts were outside scope.

## Findings and changes

| Area | Change | Remaining risk |
| --- | --- | --- |
| Local AI sign-in | Halo invokes installed clients using their own sign-in. Desktop child processes now receive a small environment allowlist. Shell secrets have a HALO_SECRET_ prefix. | The client or a trusted command still runs as the user and can read files or use its account. |
| API token | The Mac copy control marks tokens concealed. The CLI helper passes the header through stdin and checks the port. The listener fails closed on random generation failure. | Other apps may ignore concealment. Review older clipboard history and rotate any token copied into untrusted storage. |
| Extensions | Approval follows the reviewed manifest revision. Modified custom manifests require reapproval. Mac API installation refuses duplicate IDs and existing files. Extension HTTP calls require HTTPS and reject redirects. | Approval is trust in executable code. Review changes to scripts invoked by a manifest separately. |
| User data | The Mac support directory is private to the account. Desktop skips known protected clipboard formats on import and explicit reads. | Local history is ordinary disk data. Markers vary by application. A screenshot can contain sensitive information. |
| Distribution | GitHub secret scanning, push protection, private vulnerability reporting and dependency alerts are enabled. CI checks for known secret formats and unexpected profile files. | Scanners have false negatives. Third-party binaries and all possible runtime behavior have not been independently audited. |

## Verification

- Checked tracked files and reachable Git history with Gitleaks 8.30.1 in redacted mode. No matches in the reviewed snapshot. GitHub returned no open secret alerts. npm audit found no known vulnerabilities in the locked dependencies at review time.
- Ran Swift and Node tests including synthetic clipboard markers, environment filtering, provider request fixtures, loopback authorization and cancellation. Used synthetic data for screen capture.
- [Credential and package checks](https://github.com/controlLogix/halo-notch/actions/workflows/security.yml) compare first-party desktop sources and bundled manifests with the tagged tree, allowing CRLF/LF conversion. The job verifies archive checksums, inspects filenames and scans extracted first-party resources. The [release pipeline](https://github.com/controlLogix/halo-notch/actions/workflows/release.yml) repeats package checks before publication. It does not claim reproducible native binaries.
- The design follows [Electron process isolation guidance](https://www.electronjs.org/docs/latest/tutorial/security) and checks [safeStorage backend availability](https://www.electronjs.org/docs/latest/api/safe-storage). Application testing on real devices, camera and portal behavior, third-party credential retention and platform signing remain separate work.

[Report privately](../SECURITY.md)
