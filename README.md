# EIIT Proxmox Standalone

Portable Proxmox hardware intelligence, system health, security assessment and automated infrastructure reporting without device registration.

## Quick start — single-file edition (development preview)

Download [eiit-standalone.sh](eiit-standalone.sh) using GitHub's download raw file control (authentication required while private). Transfer it to an authorized Proxmox host if necessary, review its source, then run as root:

```bash
bash eiit-standalone.sh
```

Optional output location and synthetic self-test:

```bash
bash eiit-standalone.sh --output-dir /root/eiit-reports
bash eiit-standalone.sh --self-test
```

One audit produces a 3200 × 1900 PNG, an SVG dashboard and six TXT reports in a private timestamped folder. No registration, stored credentials, Windows runtime, permanent installation, automatic package installation or manual image conversion. The script unpacks its embedded collector, renderer and tests into a unique temporary directory, verifies the collector SHA-256, and cleans up temporary source files on normal exit or handled interruption. Reports remain on the server; transfer them using your existing SSH access. Review sensitive infrastructure data before sharing.

Smooth PNG fonts use existing native Cairo or a supported optional renderer. An explicit warning and bitmap fallback preserve PNG generation on minimal hosts; that appearance is degraded and is not visual parity. The one-file package completed live audits on two physical Proxmox VE 9.2.11 x86-64 hosts with Python 3.13.5 and native Cairo. See [validation and compatibility](docs/VALIDATION.md) for verified results, test scope and outstanding release checks. A fresh, standalone Proxmox VE 9.3.1 virtual machine also completed an offline single-file audit, generated all eight expected files and passed all eight synthetic tests. Broader compatibility remains unverified.

## Maintainers

The readable source files remain alongside the bundled entry point. See [standalone documentation](standalone/README.md). Keep the embedded sources in sync whenever the collector, renderer or tests change. This is a private release candidate, not a stable public release.

## Verify your download

Download [SHA256SUMS](SHA256SUMS) alongside the script from the same trusted version, then run:

```bash
sha256sum -c SHA256SUMS
```

Review the source and verify the expected checksum before execution. A checksum verifies artifact consistency, not the publisher's identity.

## License and project policies

Apache License 2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE). If redistributing the standalone executable, include the applicable license and attribution notices with it. See [SECURITY.md](SECURITY.md), [CONTRIBUTING.md](CONTRIBUTING.md) and [CHANGELOG.md](CHANGELOG.md). The project is still a private release candidate; public distribution is pending source-rights, history and release review.
