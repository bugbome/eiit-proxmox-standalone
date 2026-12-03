# EIIT Proxmox Standalone — Beginner's User Guide (SOP)

**Standard Operating Procedure (SOP):** EIIT-UG-001  
**Guide revision:** 1.0  
**Software version covered:** `v1.0.0-beta.1` (public beta)  
**Audience:** First-time users, students, homelab operators and infrastructure professionals  
**License:** [Apache License 2.0](../LICENSE)

> You do not need to be a Linux expert, a developer, or a GitHub member to use EIIT. This guide teaches both what to do and why you are doing it. Read each step before copying commands. Only run commands on a Proxmox server you own or have explicit permission to administer.

## Contents

- [1. What EIIT does](#1-what-eiit-does)
- [2. What you need before starting](#2-what-you-need-before-starting)
- [3. Understand the two command environments](#3-understand-the-two-command-environments)
- [4. Find the official release and download the files](#4-find-the-official-release-and-download-the-files)
- [5. Check the downloaded filenames](#5-check-the-downloaded-filenames)
- [6. Connect to Proxmox](#6-connect-to-proxmox)
- [7. Transfer the files to Proxmox](#7-transfer-the-files-to-proxmox)
- [8. Verify the executable](#8-verify-the-executable)
- [9. Run the optional self-tests](#9-run-the-optional-self-tests)
- [10. Run your first audit](#10-run-your-first-audit)
- [11. Download the reports to Windows](#11-download-the-reports-to-windows)
- [12. Open and understand the reports](#12-open-and-understand-the-reports)
- [13. Alternative download directly on Proxmox](#13-alternative-download-directly-on-proxmox)
- [14. Troubleshooting](#14-troubleshooting)
- [15. Repeat an audit or remove the downloaded toolkit](#15-repeat-an-audit-or-remove-the-downloaded-toolkit)
- [16. Completion checklist and further learning](#16-completion-checklist-and-further-learning)

## 1. What EIIT does

Enterprise Infrastructure Intelligence Toolkit (EIIT) is an on-demand auditing and reporting tool for Proxmox Virtual Environment (Proxmox VE). Think of it as a technician that reads information from your server and produces a written report and visual dashboard. It is not a continuously running monitoring service.

The standalone edition packages the collection and reporting components inside one shell script. It generates a snapshot of available hardware, storage, local security posture, cluster information and energy telemetry. It is designed for local, read-only assessment of infrastructure settings, but it does create temporary files and report files on disk. It does not install packages automatically or intentionally upload reports. No agent, device registration, GitHub account, Git installation, or external EIIT account is required.

```text
Public GitHub release
        |
        | Download script and checksum file
        v
Your Windows computer (PowerShell)
        |
        | Secure Copy Protocol (SCP) over SSH
        v
Your authorized Proxmox host (Linux shell)
        |
        | Verify -> optional self-test -> live audit
        v
Eight local report files
        |
        | SCP back to your Windows computer
        v
Open dashboard and review reports
```

**Scope:** The software was tested on two physical Proxmox VE 9.2.11 x86-64 hosts and a fresh offline Proxmox VE 9.3.1 virtual machine. Other versions and hardware are not guaranteed. This is a beta, not independent security certification. See [validation and compatibility](VALIDATION.md) and the [security policy](../SECURITY.md).

## 2. What you need before starting

| Requirement | Why it matters |
| --- | --- |
| A Windows 10/11 computer with PowerShell and OpenSSH Client (`ssh` and `scp`) | To download, transfer and retrieve the files. |
| An authorized Proxmox VE host | EIIT runs on the host, not inside a normal Windows computer or a guest virtual machine. |
| The Proxmox host's reachable Internet Protocol (IP) address | This identifies the server to connect to. |
| Authorized root access and an enabled SSH service | The audit requires administrator-level access to collect host information. |
| Bash, Python 3, GNU `timeout`, `sha256sum` and normal Proxmox command-line tools | These are the execution and verification dependencies. |
| Internet access on the Windows computer | To download the release; the Proxmox host itself can be offline from the internet. |
| Free space for temporary files and reports | EIIT creates files during an audit. |

**Find your server's IP address:** If you normally open Proxmox at `https://192.168.1.50:8006`, the IP in this example is `192.168.1.50`. Your own address will be different. Port `8006` is normally for the browser management interface, not SSH. The examples assume SSH uses its default port, 22. If an administrator configured a different port, use their documented port (`ssh -p PORT` and `scp -P PORT`).

A normal local network IP works when your workstation can reach the host. Tailscale is optional; it is not required. Do not expose SSH to the public internet just to use EIIT. If you are offsite, use an existing authorized remote-access solution.

Open Windows PowerShell from the Start menu and check that the transfer tools exist:

```powershell
Get-Command ssh, scp
```

Expected: both commands are listed as applications. If one is missing, see [troubleshooting](#14-troubleshooting).

## 3. Understand the two command environments

A terminal is a window where you type commands. The **prompt** tells you which computer is currently receiving those commands.

| Where you are | Example prompt | Commands used here |
| --- | --- | --- |
| Windows PowerShell | `PS C:\Users\Student>` | `Get-Item`, `ssh`, `scp`, `Invoke-Item`, `explorer` |
| Proxmox Linux shell | `root@pve-example:~#` | `hostname`, `pveversion`, `cd /root`, `sha256sum`, `bash`, `ls`, `exit` |

Do not type the prompt itself. Copy only the commands in the code blocks. Do not type example output as a command.

**Secure Shell (SSH)** lets you control your Linux server from Windows. After you run `ssh`, the same window now accepts Linux commands. Type `exit` to return to Windows. **Secure Copy Protocol (SCP)** transfers files over that existing SSH service. In this guide, run `scp` from Windows, not from inside Proxmox.

A password may not show any characters or asterisks as you type in SSH. This is normal. Press Enter after typing it. Never put a real password into a command or share it in screenshots.

## 4. Find the official release and download the files

**Where:** Web browser on your Windows computer.

1. Open the [public project repository](https://github.com/bugbome/eiit-proxmox-standalone). You do not need to sign in.
2. Read the [README](../README.md) and check the [official release page](https://github.com/bugbome/eiit-proxmox-standalone/releases/tag/v1.0.0-beta.1). The pre-release designation means this is beta software.
3. Open **Assets** on the release page. Download the executable and checksum file using the links below. If your browser asks where to save them, choose Downloads. Use a fresh folder if you already have files with the same names.

| Asset | Purpose | Download |
| --- | --- | --- |
| `eiit-standalone.sh` | The executable shell script (64,489 bytes) | [Download script](https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1/eiit-standalone.sh) |
| `SHA256SUMS` | Expected SHA-256 checksum (85 bytes) | [Download checksum](https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1/SHA256SUMS) |
| `LICENSE` | License terms | [Download license](https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1/LICENSE) |
| `NOTICE` | Copyright and attribution | [Download notice](https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1/NOTICE) |

Only the script and checksum file are needed for execution and integrity checking. Read the license and notice, and include applicable licensing and attribution materials if redistributing the software. You do not need either of the automatically generated source code archives to run the standalone edition.

Use both files from the **same release**. Do not mix a script from the `main` development branch with a checksum from a different release. Do not double-click or execute the downloaded script on Windows.

## 5. Check the downloaded filenames

**Where:** Windows PowerShell (`PS C:\...>`).

```powershell
Set-Location "$env:USERPROFILE\Downloads"
Get-ChildItem -File | Where-Object { $_.Name -like 'eiit-standalone*' -or $_.Name -like 'SHA256SUMS*' } | Select-Object Name, Length
```

Expected example (the checksum filename may differ):

```text
Name                Length
----                ------
eiit-standalone.sh   64489
SHA256SUMS.txt           85
```

Some browsers save an extensionless text file as `SHA256SUMS.txt`. Both `SHA256SUMS` and `SHA256SUMS.txt` work. There is **no need to rename the checksum file**. Use its real filename in subsequent commands.

Windows File Explorer can hide extensions. To display them in Windows 11, select **View > Show > File name extensions**; in Windows 10, use the **View** tab and enable **File name extensions**. PowerShell's `Name` column shows the actual filename regardless of Explorer's settings.

If a name includes `(1)`, or if you see multiple copies, identify the correct release files first. Move only the intended script and checksum into a fresh folder and use `Set-Location` to enter it. Do not guess which copy is correct. The script must be named exactly `eiit-standalone.sh` because the checksum lists that name. If your browser appended `.txt` to the script itself, confirm its origin and rename it to `eiit-standalone.sh` before verification. Never open and resave the script in a text editor to change its contents.

## 6. Connect to Proxmox

**Where:** Windows PowerShell.

In the same PowerShell window, enter the actual local IP address when prompted. Do not type `https://`, `:8006` or an example address unless it is actually yours.

```powershell
$ServerIP = Read-Host 'Enter your Proxmox IP address'
ssh "root@$ServerIP"
```

The first command stores the address in a variable named `$ServerIP` so you do not have to repeatedly type it. The second command opens a secure remote session. If SSH reports a new host key, verify its fingerprint with your administrator or via the trusted Proxmox console before accepting it. Do not blindly accept a changed key. The host's ED25519 public-key fingerprint, if that key type is shown, can be checked from the trusted host console with `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`.

After authentication the prompt changes to something like `root@pve-example:~#`. Verify the host before proceeding.

**Where:** Proxmox Linux shell.

```bash
hostname
pveversion
whoami
command -v bash python3 timeout sha256sum
```

Expected: your intended hostname, a Proxmox version, `root`, and command paths. Stop if you are on the wrong machine or a dependency is missing. Do not run EIIT on a regular Linux guest and assume it is a Proxmox host.

Create a private working directory. This guide uses a dedicated folder rather than mixing the toolkit with other files in `/root`.

```bash
mkdir -m 700 /root/eiit-first-run
```

Expected: no output on success. The `700` permissions mean the owner alone can read, write and enter the directory. If it already exists, stop and inspect it; use a new directory or deliberately reuse a known-safe one instead of overwriting unfamiliar files. The remaining examples assume `/root/eiit-first-run`.

Return to Windows before transferring files:

```bash
exit
```

Expected: `Connection to ... closed.` followed by a Windows `PS C:\...>` prompt.

## 7. Transfer the files to Proxmox

**Where:** Windows PowerShell, not the Proxmox shell. Continue in the same window so `$ServerIP` and your download location are retained.

If the checksum filename is `SHA256SUMS.txt`, use:

```powershell
scp eiit-standalone.sh SHA256SUMS.txt "root@${ServerIP}:/root/eiit-first-run/"
```

If the checksum filename is `SHA256SUMS`, use this instead:

```powershell
scp eiit-standalone.sh SHA256SUMS "root@${ServerIP}:/root/eiit-first-run/"
```

Run **only the command that matches the filename observed in Step 5**. If the PowerShell window was closed, set `$ServerIP` again using Step 6 and return to the download folder using Step 5 before copying. Enter the SSH password when prompted.

Expected example:

```text
eiit-standalone.sh   100%   63KB
SHA256SUMS.txt       100%     85
```

A 100% transfer for the script alone is not sufficient; make sure both files completed. A `stat local ... No such file or directory` message indicates a local filename or location mismatch, not necessarily a server problem. Check Step 5 and retry using the correct filename.

Reconnect to Proxmox:

```powershell
ssh "root@$ServerIP"
```

## 8. Verify the executable

**Where:** Proxmox Linux shell.

```bash
cd /root/eiit-first-run
ls -l
```

You should see the script and whichever checksum filename you transferred. A SHA-256 checksum is a digital fingerprint of a file. Even a small content change will normally produce a different fingerprint.

If you transferred `SHA256SUMS.txt`, run:

```bash
sha256sum -c SHA256SUMS.txt
```

If you transferred `SHA256SUMS`, run this instead:

```bash
sha256sum -c SHA256SUMS
```

Expected:

```text
eiit-standalone.sh: OK
```

You can also display the script's fingerprint directly:

```bash
sha256sum eiit-standalone.sh
```

Expected for **v1.0.0-beta.1 only**:

```text
e18a7efa73d34d5c5fc451c4f6797fb9a53791d0ac9fd411a521123af07a5e2d  eiit-standalone.sh
```

**Stop if the checksum fails.** Download both assets again from the same official release; do not edit the checksum to make a failing file pass.

A checksum verifies consistency with the published artifact, not the publisher's identity or that the program is harmless. Root access can affect the entire host. Review the [versioned script](https://github.com/bugbome/eiit-proxmox-standalone/blob/v1.0.0-beta.1/eiit-standalone.sh), [collector](https://github.com/bugbome/eiit-proxmox-standalone/blob/v1.0.0-beta.1/proxmox-hardware-audit-v1.3.sh), [renderer](https://github.com/bugbome/eiit-proxmox-standalone/blob/v1.0.0-beta.1/standalone/eiit-standalone.py) and [tests](https://github.com/bugbome/eiit-proxmox-standalone/blob/v1.0.0-beta.1/standalone/tests/test_standalone.py). If you cannot evaluate the source, ask a trusted administrator to review it and test on a non-production host first. Do not run unfamiliar root-level code merely because it is on GitHub.

## 9. Run the optional self-tests

**Where:** Proxmox Linux shell, inside `/root/eiit-first-run`, after verification and source review.

```bash
bash eiit-standalone.sh --self-test
```

`bash` is the command interpreter that reads the script. `--self-test` tells EIIT to check its own processing using synthetic (made-up) test data instead of conducting a live infrastructure audit.

Expected summary (the elapsed time varies):

```text
Ran 8 tests in ...s

OK
```

One test deliberately disables smooth rendering and may show `WARNING: smooth renderer unavailable; PNG uses emergency bitmap lettering.` This is expected during the fallback test if the final test summary reports success. A live-run fallback warning is different: it means the actual dashboard has reduced visual quality. Native Cairo testing may be skipped if the library is absent; do not describe skipped tests as passed. Stop and investigate actual test failures or errors before continuing.

## 10. Run your first audit

**Where:** Proxmox Linux shell, still in the working directory.

```bash
bash eiit-standalone.sh
```

No `chmod +x` is needed because `bash` reads the script directly. The audit may take time depending on the host and its available hardware utilities. Do not interrupt the command just because output pauses.

Expected example (not your actual path):

```text
PNG renderer: native Cairo (smooth fonts)
Reports saved locally: /root/eiit-first-run/EIIT-pve-example-20260101T120000Z-ab12cd34
SVG and PNG dashboards generated.
```

Your hostname, Coordinated Universal Time (UTC) timestamp and random suffix will differ. Copy the **entire path after `Reports saved locally:`** and keep it for Step 11. Do not include the words `Reports saved locally:` when copying the path. A unique report directory is created for each audit. If a warning indicates incomplete checks, read `Full-Audit.txt`; successful file generation does not mean every hardware or security check passed.

To check the output on Linux, run this command and paste the path when prompted:

```bash
read -r -p 'Paste the report directory path: ' REPORT_DIR
ls -lh -- "$REPORT_DIR"
```

Expected: eight files listed (see Step 12). If you see a path error, check the copied path against the printed result. Do not rerun the audit merely to retrieve an existing folder.

## 11. Download the reports to Windows

First, **exit the SSH session**:

```bash
exit
```

Check that the prompt is now `PS C:\...>`. The next commands are Windows PowerShell commands, **not Linux commands**. If you run them inside Linux, you may accidentally copy the files back to the server instead of Windows.

Run this in Windows PowerShell. When asked, paste the exact report folder path printed in Step 10. The `Read-Host` prompt means you do not need to manually edit a complex SCP command.

```powershell
$ReportPath = Read-Host 'Paste the full Proxmox report directory path'
$ReportPath = $ReportPath.Trim().TrimEnd('/')
$LocalReports = Join-Path $env:USERPROFILE 'Downloads\EIIT-Reports'
New-Item -ItemType Directory -Path $LocalReports -Force | Out-Null
scp -r "root@${ServerIP}:$ReportPath" "$LocalReports"
if ($LASTEXITCODE -ne 0) { throw 'SCP failed. Check the address, path and permissions.' }
$LocalRun = Join-Path $LocalReports (($ReportPath -split '/')[-1])
Get-ChildItem -LiteralPath $LocalRun -File | Select-Object Name, Length
```

The commands use a dedicated local reports folder, recursively copy the entire server report directory and list the transferred files. Before running the copy command, make sure the path is the specific `EIIT-...` report folder from Step 10, not its parent directory or an unrelated path. If `$ServerIP` was lost, re-enter it with `$ServerIP = Read-Host 'Enter your Proxmox IP address'` first.

Expected: all eight files transfer at 100%, followed by a list of eight files. Verify that all eight are present and that none of the expected reports is empty. `scp` transfers a copy; the original remains on the server.

## 12. Open and understand the reports

**Where:** Windows PowerShell.

```powershell
explorer "$LocalRun"
Invoke-Item (Join-Path $LocalRun 'Hardware-Dashboard.png')
```

The first command opens the report folder in File Explorer. The second opens the PNG dashboard in your default image viewer. You can also double-click the PNG in Explorer. Open the SVG in a browser if you prefer a scalable view. Open text reports in Notepad or a trusted text editor.

| Generated file | What it tells you in plain English |
| --- | --- |
| `Hardware-Dashboard.png` | A 3200 × 1900 visual overview that can be opened like a photograph. |
| `Hardware-Dashboard.svg` | A scalable version of the dashboard that stays sharp when zoomed in. |
| `Full-Audit.txt` | The detailed collection output; start here when troubleshooting missing information. |
| `Device-Summary.txt` | An overview of the server and its hardware. |
| `Energy-Summary.txt` | Available power telemetry and clearly labeled illustrative energy projections. |
| `Storage-Report.txt` | Information about storage devices, configuration and available health indicators. |
| `Cluster-Report.txt` | Available Proxmox cluster and quorum information; a standalone host may not belong to a cluster. |
| `Security-Report.txt` | Local security information such as CPU vulnerability mitigations; not a full security certification. |

**Interpret with care:** A missing sensor reading is not a successful health check. Energy projections are estimates, not proof of wall-outlet power consumption. Self-Monitoring, Analysis and Reporting Technology (SMART) indicators are useful but cannot guarantee a disk will not fail. Cluster quorum is the minimum voting agreement required for certain cluster operations; it is not applicable to every standalone installation. Local security findings are not a substitute for a current vulnerability assessment.

Reports can include hostnames, IP addresses, hardware identifiers, storage details and security information. Keep them private, including on Windows where access depends on local permissions. Avoid synchronized/shared folders unless authorized. Remove sensitive details before sharing screenshots or opening public issues. Use synthetic data for public demonstrations.

**You have finished your first audit.** You do not need to install another application to view the reports.

## 13. Alternative download directly on Proxmox

This alternative is for users whose Proxmox host already has internet access and `curl`. It skips the browser download and Windows-to-Linux upload. It is not required for the main workflow; do not mix the two methods in the same working directory.

**Where:** Proxmox Linux shell, after connecting and verifying your host as in Step 6. Use a new private directory. If the directory already exists, choose a different one.

```bash
mkdir -m 700 /root/eiit-direct && cd /root/eiit-direct &&
BASE='https://github.com/bugbome/eiit-proxmox-standalone/releases/download/v1.0.0-beta.1' &&
curl -fL "$BASE/eiit-standalone.sh" -o eiit-standalone.sh &&
curl -fL "$BASE/SHA256SUMS" -o SHA256SUMS &&
sha256sum -c SHA256SUMS
```

`curl` downloads files; `-f` reports HTTP errors as failures, `-L` follows redirects, and `-o` specifies the output filename. The `&&` operators stop the sequence if a preceding command fails. Do not use `curl ... | bash` to execute unreviewed internet content. No download here executes EIIT. After a successful checksum, review the source as in Step 8, then follow Steps 9–12. The report path will now begin `/root/eiit-direct/`; enter that exact path in Step 11. If the server has no internet access, use Steps 4–12 instead. No additional package installation is required by EIIT.

## 14. Troubleshooting

| What you see | What it means | What to do |
| --- | --- | --- |
| `ssh` or `scp` is not recognized | Windows OpenSSH Client is unavailable or not on the command path. | In Windows Settings, find **Optional features**, locate **OpenSSH Client**, install it if authorized, reopen PowerShell and run `Get-Command ssh, scp`. On managed workstations, ask your administrator. |
| SSH timeout or connection refused | Host, network, SSH service or port may be unavailable. | From Windows run `Test-NetConnection -ComputerName $ServerIP -Port 22`; check the IP and authorized network path. Use the configured port if different. Do not disable firewall rules or expose SSH publicly to bypass the issue. |
| Host key changed | SSH cannot confirm that this is the same trusted server. | Stop and verify the new fingerprint through a trusted console or administrator before changing known-host entries. |
| `Permission denied` | Authentication or permissions failed. | Confirm the authorized user, password/key, SSH policy and root access with the administrator. Do not weaken access controls. |
| `stat local "SHA256SUMS": No such file or directory` | The local file may actually be `SHA256SUMS.txt` or in a different directory. | Use Step 5 to check the real filename and Step 7 to select the correct command. |
| `sha256sum: ... No such file or directory` | Wrong Linux directory or filename. | Run `pwd` and `ls -l`; use the exact checksum name in Step 8. |
| Checksum `FAILED` | The script does not match the expected release fingerprint. | Stop. Download the correct release pair again and review the source. |
| `pveversion` not found | You may not be on the Proxmox host. | Verify the intended host; do not run the script on Windows or a regular guest. |
| Smooth renderer warning in self-test | The fallback path is deliberately exercised. | Check the final test summary; this warning alone is not a failure. |
| Smooth renderer warning during live audit | The fallback renderer is in use. | Expect reduced PNG quality; use the SVG/text reports. No automatic dependency installation is performed. |
| `Collector incomplete` or nonzero exit | Collection or rendering failed. | Read the error, inspect any retained output, consult validation and report a sanitized issue. Do not assume the audit passed. |
| `Reports saved locally:` but folder not on Windows | Reports are still on Proxmox until copied. | Exit SSH; run Step 11 in Windows PowerShell. |
| `100%` shown but prompt is `root@...#` | You may have copied server-to-server instead of server-to-Windows. | Type `exit`, confirm the `PS C:\...>` prompt, and retry. Do not rerun the audit. Inspect any accidentally created server-side copy before removing it. |
| PNG missing but SVG/TXT present | PNG conversion may have failed while retaining other reports. | Check the program's exit status and messages, inspect the SVG and text, and report the failure if needed. |

For users who prefer a manual download command rather than Step 11's variable-based workflow, the following is an **example**, not a command to copy unchanged:

```powershell
scp -r root@192.168.1.50:/root/eiit-first-run/EIIT-pve-example-20260101T120000Z-ab12cd34 "$env:USERPROFILE\Downloads"
```

Replace both the IP address and entire report path with your own. The IP and report name shown here are fictional. The command belongs in Windows PowerShell.

## 15. Repeat an audit or remove the downloaded toolkit

To run another audit later, connect to the same host, return to the working directory and verify the script against the same trusted checksum again. Run `bash eiit-standalone.sh` after reviewing the source and successful verification. Each successful audit generates a new timestamped directory rather than updating an existing dashboard continuously.

To choose a different output location, use the documented option from the Proxmox shell:

```bash
bash eiit-standalone.sh --output-dir /root/eiit-reports
```

The printed output path will now be inside `/root/eiit-reports`. Use that exact path when retrieving the files in Step 11.

EIIT is not installed as a permanent service. No uninstaller is required. After preserving any reports you need, you can remove only the downloaded script and checksum from the working directory. First confirm your location and filenames with `pwd` and `ls -l`. From `/root/eiit-first-run`, for example:

```bash
rm -i -- eiit-standalone.sh SHA256SUMS.txt
```

If the checksum file has no extension, substitute `SHA256SUMS`. The `-i` flag prompts before deleting each file. This command does not remove generated report directories. Do not delete reports, use recursive deletion or remove unrelated files without confirming what must be retained. Temporary embedded source files are cleaned up on normal exit or handled interruption; an abrupt termination can leave files behind.

## 16. Completion checklist and further learning

- [ ] I accessed the official repository and selected the intended release.
- [ ] I downloaded the matching executable and checksum and confirmed their real filenames.
- [ ] I connected to an authorized Proxmox host and checked its identity.
- [ ] I transferred both files and verified the SHA-256 fingerprint.
- [ ] I reviewed the source or obtained a trusted technical review before root execution.
- [ ] I ran the optional self-tests and understood any warnings or skipped tests.
- [ ] I completed the live audit and recorded the actual report directory.
- [ ] I exited SSH before copying reports back to Windows.
- [ ] I verified the eight report files and opened the dashboard.
- [ ] I protected sensitive infrastructure information before sharing anything.

### What you learned

| Term | Plain-English meaning |
| --- | --- |
| GitHub repository | A project folder on GitHub containing source code, documentation and version history. |
| Release | A named distribution of a specific software version. |
| Beta | A working but still limited-validation version that may contain defects. |
| Shell script | A text file containing commands a shell interpreter can execute. |
| Root | The Linux administrator account with extensive privileges. |
| SSH | Secure Shell; a secure remote command session. |
| SCP | Secure Copy Protocol; a way to copy files using SSH. |
| SHA-256 | Secure Hash Algorithm 256-bit; a digital fingerprint used for integrity checks. |
| Telemetry | Measurements and status information collected from a system. |
| Audit | A point-in-time inspection, not continuous monitoring. |
| PNG / SVG | Portable Network Graphics / Scalable Vector Graphics; two image formats. |

### Getting help or contributing

Read the [security policy](../SECURITY.md), [validation record](VALIDATION.md), [developer documentation](../standalone/README.md) and [contribution guidelines](../CONTRIBUTING.md). Use [GitHub Issues](https://github.com/bugbome/eiit-proxmox-standalone/issues) for ordinary issues if enabled. Include the release version, Proxmox version, relevant sanitized error and steps to reproduce. Follow the security policy for security concerns. Never upload private infrastructure reports, credentials or access tokens.

### Guide validation scope

The browser-download workflow was exercised on a Windows workstation and a Proxmox VE 9.2.11 physical host using a normal local IP address, with a browser-added `.txt` checksum extension, successful SHA-256 verification, eight passing self-tests, native Cairo dashboard rendering, all eight reports transferred over SCP, and a dashboard opened on Windows. This guide corrects the onboarding gaps observed during that exercise. The dedicated working directory, variable-based PowerShell retrieval, and direct-download alternative are documented refinements; they were not separately replayed end to end during that session. Compatibility remains limited to the published validation scope.

**Documentation principle:** Teach the reader to understand the operation, recognize success, diagnose common mistakes and protect the environment, not merely memorize commands.
