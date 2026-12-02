# eiit-proxmox-standalone
Portable Proxmox hardware intelligence, system health, security assessment and automated infrastructure reporting without device registration.

## Standalone development preview

Run on an authorized Proxmox host as root, from the extracted repository directory:

```bash
python3 standalone/eiit-standalone.py
```

One execution generates a 3200 × 1900 PNG, a matching SVG dashboard and six text reports. No device registration, Windows runtime, stored credentials or manual conversion. The dashboard follows the Fleet visual style, with smooth fonts when native Cairo or another supported renderer is present. An explicitly reported emergency bitmap fallback preserves PNG generation on minimal hosts.

See [standalone usage, prerequisites and validation](standalone/README.md). This is a private development preview; the new smooth renderer has not yet been validated on physical hosts. Review the code before root execution and never share private audit results without authorization.
