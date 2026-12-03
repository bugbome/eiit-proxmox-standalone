# Validation and compatibility — release candidate

Validation date: 2026-12-02. Operator-supplied terminal output and screenshots, reviewed during development; not independent certification. Runtime candidate Git blob: `d823bcaad153dd485d0a6487b5c9357113bd4c14` (Git object ID, not a release SHA-256 checksum).

## Tested environments

Two existing physical x86-64 systems, HP EliteDesk 800 G5 (Core i7-9700, NVMe storage) and Dell OptiPlex 7070 (Core i7-9700T, SATA and NVMe storage), both Proxmox VE 9.2.11, kernel 7.0.14-14-pve, Python 3.13.5, native libcairo.so.2 and DejaVu fonts. Neither required additional package installation. These are not fresh installations.

## Fresh-install validation

A newly installed, non-clustered x86-64 Proxmox VE 9.3.1 virtual machine running kernel 7.0.14-30-pve was tested with four virtual CPUs, 8 GiB RAM and a 64 GiB virtual disk.

- Original standalone SHA-256 checksum matched.
- Execution completed with the virtual network disconnected.
- No additional packages were installed for EIIT.
- Native Cairo smooth-font rendering was reported.
- All eight synthetic tests passed in 0.835 seconds.
- All eight expected report files were present.
- The emergency bitmap warning occurred during the deliberate fallback test.

Evidence is based on operator-supplied console screenshots. Individual report sizes, visual appearance, permissions and field-level accuracy were not independently revalidated in this virtual machine. Virtualized telemetry does not establish physical sensor accuracy.

## Evidence summary

| Check | Result |
|---|---|
| Single-file audit | Completed on both physical hosts |
| Eight synthetic tests | Explicit 8/8 output on OptiPlex single-file and EliteDesk multi-file; EliteDesk single-file live output and dashboards verified, separate self-test transcript not retained here |
| Generated files | Eight per host: PNG, SVG and six text reports |
| PNG | 3200 x 1900 RGB on both |
| Report protection | Directory 0700; all eight files 0600; root:root on both |
| Temporary source directories | None found after normal completion on either host |
| Cluster | Two members, two votes, quorate after execution on both |
| Data consistency | 15 comparisons per host; 30/30 passed, covering 12 SVG fields and three extracted report sections |
| Runtime network trace | Both traced audits completed; displayed filtered calls were local kernel queries and address-selection checks; no unexpected external destination or report upload observed |
| Rendering | Native Cairo produced approved smooth-font design on both; synthetic fallback test passed |
| Missing telemetry | Unavailable platform power and unsupported SATA wear values displayed as unavailable/N/A rather than invented |

The consistency test verifies selected displayed values against collected text, not sensor calibration. Filtered network traces do not establish absence of all transmission, do not cover independent background daemons and should not be generalized to other configurations. Cleanup was verified only after normal completion; forced termination and power-loss behavior were not tested. No production audit reports, IP addresses, MAC addresses or raw traces are included here.

## Dependencies

- Core execution: Bash, Python 3 (3.13.5 tested), standard GNU/Linux commands including timeout, sha256sum, mktemp, mkdir, cat and rm; authorized root access to a Proxmox host with pveversion. The collector also uses standard Linux utilities for hardware and network discovery. Use a trusted local execution environment and review source before running as root.
- Hardware and posture queries: dmidecode, smartctl, lspci, ethtool, ip, bridge, pvesh, pvecm, mokutil, openssl were present on both tested hosts. Missing tools or unsupported hardware can reduce report completeness.
- Optional: sensors, rsvg-convert and ipmitool were absent on both tested hosts; collection and dual-format rendering still completed. Linux hwmon can provide temperature fallback.
- Smooth PNG: existing native Cairo and system sans-serif fonts, or a supported alternate renderer. No Python graphics package is required when native Cairo works. The bitmap fallback creates a PNG on minimal environments but does not meet approved visual quality. No packages are installed by EIIT.

## Outstanding before public distribution

- Fresh-install and non-clustered virtual machine execution verified on Proxmox VE 9.3.1. Additional versions, physical hardware and broader compatibility remain unverified.
- The active replacement repository history was reviewed for sensitive material and personal email metadata. The owner confirmed distribution rights under Apache License 2.0. Retain applicable third-party notices.
- The release-candidate script SHA-256 matched GitHub, the Windows download and both physical hosts: see SHA256SUMS. Reverify the final versioned release artifact before publication.
- Public visibility requires explicit owner authorization.

This is a local read-only audit of infrastructure configuration and reported telemetry, not a penetration test, compliance certification or live vulnerability database scan. Report creation and temporary source extraction write local files. Keep reports and traces private, including after copying them to another system.
