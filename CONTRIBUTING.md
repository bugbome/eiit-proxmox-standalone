# Contributing to EIIT

Contributions are welcome once the repository is opened for public collaboration. Until then, coordinate with the maintainer.

## Workflow

1. Discuss the problem and intended behavior before significant changes.
2. Work in a separate branch. Keep changes focused, document limitations and provide a clear commit message.
3. Edit the readable collector, renderer or tests first. When changing embedded sources, regenerate the single-file launcher and confirm that all three embedded payloads match their source bytes. If the collector changes, update its pinned SHA-256 in both the renderer and launcher.
4. Run `bash -n eiit-standalone.sh` and `bash eiit-standalone.sh --self-test`. Test relevant hardware behavior on authorized lab systems; do not disrupt production or expose real infrastructure data.
5. Verify both PNG and SVG, missing-data behavior, report permissions and temporary-file cleanup. Recompute `SHA256SUMS` for any changed release artifact.
6. Submit a pull request with test evidence, security/privacy implications and compatibility limitations. Maintainer review is required by project policy; branch enforcement is not implied.

## Design and privacy

Preserve the approved nine-panel dashboard unless a design change is explicitly agreed. Do not introduce credential storage, registration, automatic package installation, unsolicited network transmission or configuration changes. Prefer local read-only discovery and report unknown values honestly.

Use synthetic or fully redacted fixtures. Never commit live audit outputs, private keys, access tokens, traces or private inventory. The ignore file is a safeguard, not a substitute for reviewing staged changes.

## License

Submit only material you are authorized to contribute, under Apache License 2.0. Identify third-party material and retain its applicable license and notices. See [LICENSE](LICENSE), [NOTICE](NOTICE) and [SECURITY.md](SECURITY.md).
