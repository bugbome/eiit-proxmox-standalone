# Changelog

## Unreleased — v1.0.0 release candidate

- Self-contained Bash launcher embedding the original hardware collector, Linux-native renderer and synthetic test suite.
- Automatic 3200 × 1900 PNG and SVG dashboards plus six text reports; approved Fleet-inspired design and smooth native Cairo rendering when available.
- No device registration, stored credentials, permanent installation or automatic package installation.
- Collector checksum verification, execution timeout, private report permissions and temporary-source cleanup.
- Eight-test synthetic suite, including native rendering and the degraded bitmap fallback.
- Two physical Proxmox VE 9.2.11 hosts successfully completed single-file live audits. Thirty selected data-consistency checks passed. Runtime trace and permission evidence documented with limitations.
- Published checksum of the tested launcher in SHA256SUMS; Apache 2.0 licensing and security/contribution policies prepared.

- Fresh Proxmox VE 9.3.1 virtual machine: offline execution completed, native Cairo rendering reported, eight output files present and all eight synthetic tests passed.

See [docs/VALIDATION.md](docs/VALIDATION.md) for precise evidence and outstanding compatibility, provenance and history review. This entry is not a stable release announcement.
