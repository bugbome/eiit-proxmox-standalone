# Security policy

## Supported releases

EIIT is currently a private v1.0.0 release candidate. No stable release or guaranteed support period has been announced. The tested environment and limitations are recorded in [validation and compatibility](docs/VALIDATION.md).

## Reporting vulnerabilities

If GitHub private vulnerability reporting is enabled, use the repository's Security tab and choose Report a vulnerability. Otherwise contact the maintainer privately through an established contact channel; do not open a public issue with exploit details, credentials, logs or live infrastructure data. A dedicated security email and response-time commitment have not been established.

Include the script version or commit, SHA-256, affected environment, expected and actual behavior, impact, reproduction steps using synthetic data, and relevant redacted evidence. Do not test systems without authorization. Coordinate disclosure with the maintainer.

## Safe operation

- Review the script and verify its checksum before executing it with root privileges. Obtain releases from the maintainer's repository and prefer version-pinned downloads.
- Run only on authorized Proxmox hosts with a trusted local environment. EIIT is a diagnostic snapshot, not a penetration test, compliance certification or live vulnerability database scan.
- The script creates local report and temporary source files. Report directories and files use restrictive permissions on tested hosts. Preserve equivalent access controls on any copied reports.
- Never publish raw reports, traces, credentials, private network details or unredacted screenshots. Redact infrastructure data before sharing.
- No intentional external report-upload mechanism was identified in the reviewed candidate; this is not an assurance for all versions, dependencies or background services.
- Missing telemetry is not evidence of good health. Review warnings and original report sections. Smooth-font PNG rendering depends on an existing supported renderer.

See [LICENSE](LICENSE) for the license, warranty disclaimer and limitations of liability.
