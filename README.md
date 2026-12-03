# EIIT Proxmox Standalone

Portable Proxmox hardware intelligence, system health, security assessment and automated infrastructure reporting without device registration.

## Start here — no previous experience required

**[Read the complete beginner's user guide (SOP)](docs/USER-GUIDE.md).** Follow it from downloading the software to viewing your first dashboard on Windows. It explains each command, shows expected output, and covers common mistakes such as browser-added `.txt` extensions and running Windows commands inside the Linux shell. A local Proxmox IP address works; Tailscale is optional.

**[Official public beta release: v1.0.0-beta.1](https://github.com/bugbome/eiit-proxmox-standalone/releases/tag/v1.0.0-beta.1)** — no GitHub account or Git installation is required for downloads.

## Quick start — single-file edition (v1.0.0-beta.1)

For experienced administrators, download the [executable](https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1/eiit-standalone.sh) and [checksum file](https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1/SHA256SUMS) from the same release. Transfer them to an authorized Proxmox host, review the versioned source and verify the checksum before running as root. If your browser saved the checksum as `SHA256SUMS.txt`, use that filename instead.

```bash
sha256sum -c SHA256SUMS
```

Proceed only after `eiit-standalone.sh: OK` and source review. Optional synthetic self-test:

```bash
bash eiit-standalone.sh --self-test
```

Run the live audit:

```bash
bash eiit-standalone.sh
```

Optional output location:

```bash
bash eiit-standalone.sh --output-dir /root/eiit-reports
```

One audit produces a 3200 × 1900 PNG, an SVG dashboard and six TXT reports in a private timestamped folder. No registration, stored credentials, Windows runtime, permanent installation, automatic package installation or manual image conversion. The script unpacks its embedded collector, renderer and tests into a unique temporary directory, verifies the collector SHA-256, and cleans up temporary source files on normal exit or handled interruption. Reports remain on the server; transfer them using your existing SSH access. Review sensitive infrastructure data before sharing. See the [beginner's guide](docs/USER-GUIDE.md#11-download-the-reports-to-windows) for exact report retrieval instructions.

Smooth PNG fonts use existing native Cairo or a supported optional renderer. An explicit warning and bitmap fallback preserve PNG generation on minimal hosts; that appearance is degraded and is not visual parity. The one-file package completed live audits on two physical Proxmox VE 9.2.11 x86-64 hosts with Python 3.13.5 and native Cairo. See [validation and compatibility](docs/VALIDATION.md) for verified results and test scope. A fresh, standalone Proxmox VE 9.3.1 virtual machine also completed an offline single-file audit, generated all eight expected files and passed all eight synthetic tests. Broader compatibility remains unverified.

## Maintainers

The readable source files remain alongside the bundled entry point. See [standalone documentation](standalone/README.md). Keep the embedded sources in sync whenever the collector, renderer or tests change. This is an initial beta, not a stable release.

## Verify your download

Download the [release checksum](https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1/SHA256SUMS) alongside the script from the same trusted version, then run:

```bash
sha256sum -c SHA256SUMS
```

If your browser added `.txt`, run `sha256sum -c SHA256SUMS.txt` instead. Do not proceed if verification fails. Review the source and verify the expected checksum before execution. A checksum verifies artifact consistency, not the publisher's identity or software safety.

## License and project policies

Apache License 2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE). If redistributing the standalone executable, include the applicable license and attribution notices with it. See [SECURITY.md](SECURITY.md), [CONTRIBUTING.md](CONTRIBUTING.md) and [CHANGELOG.md](CHANGELOG.md). The initial beta has limited compatibility validation. Review [docs/VALIDATION.md](docs/VALIDATION.md) before deployment.
