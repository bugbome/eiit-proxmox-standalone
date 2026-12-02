# EIIT Proxmox Standalone — development preview

Portable, on-demand infrastructure auditing. No inventory registration, Windows runtime, SSH key enrollment, agent, or permanent installation. Run only on a Proxmox host you administer.

## Quick start

1. Download the ZIP of this development branch from GitHub (authentication required while the repository is private).
2. Extract it on your workstation. Transfer the repository's unchanged `proxmox-hardware-audit-v1.3.sh` and the `standalone/` directory to a private temporary directory on the Proxmox host, preserving the directory layout.
3. Review both scripts before running them as root.
4. SSH into that host and, from the extracted repository directory, run:

```bash
python3 standalone/eiit-standalone.py
```

Optional output location:

```bash
python3 standalone/eiit-standalone.py --output-dir /root/eiit-reports
```

Requires Python 3, Bash, GNU timeout and the normal Proxmox command-line tools. Optional hardware utilities are handled by the original collector. No packages are installed automatically. The wrapper checks the collector's pinned SHA-256 before running it and imposes a 240-second collection deadline.

## Results

The timestamped local output directory (private permissions) contains:

- Full-Audit.txt
- Energy-Summary.txt
- Device-Summary.txt
- Storage-Report.txt
- Cluster-Report.txt
- Security-Report.txt
- Hardware-Dashboard.svg (3200 x 1900; browser-viewable)
- Hardware-Dashboard.png (only if rsvg-convert or CairoSVG is already available and conversion succeeds)

The full collector output is retained in the full audit; other reports are summaries or extracted sections. The nine-panel dark dashboard is a new Linux renderer, not a pixel-identical Windows export. Power figures labeled illustrative are not measurements. Missing values are not health passes. Security posture is a local snapshot, not a live CVE scan or compliance certification.

Copy the output directory back using SCP or SFTP over your existing authorized SSH connection. Review the private network, hardware and cluster information before sharing. No report is uploaded by the wrapper.

## Validation

Six local synthetic-fixture tests passed, including six report files, structured rows, XML escaping, missing sections, incomplete-audit rejection, 3200 x 1900 PNG conversion and fallback with no PNG renderer. Run the tests with:

```bash
python3 standalone/tests/test_standalone.py -v
```

Live host testing, collector checksum confirmation on the extracted branch archive, visual/data parity with Fleet Edition and broader Proxmox compatibility remain pending. Keep the existing Fleet release intact; do not treat this preview as a stable release. Public visibility has not been enabled.
