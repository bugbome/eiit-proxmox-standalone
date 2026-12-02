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

Smooth PNG fonts use existing native Cairo or a supported optional renderer. An explicit warning and bitmap fallback preserve PNG generation on minimal hosts; that appearance is degraded and is not visual parity. The HP EliteDesk passed all eight tests and a live dual-format audit using native Cairo with the original multi-file entry point. The new one-file package embeds those exact sources but needs its own live validation.

## Maintainers

The readable source files remain alongside the bundled entry point. See [standalone documentation](standalone/README.md). Keep the embedded sources in sync whenever the collector, renderer or tests change. This is a private development preview, not a stable public release.
