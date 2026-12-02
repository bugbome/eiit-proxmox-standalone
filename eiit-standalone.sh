#!/usr/bin/env bash
# EIIT Proxmox Standalone — self-contained development preview
# Generated from the approved collector, renderer and tests. Review before root execution.
# No registration, credential storage, package installs or permanent installation.
set -euo pipefail
umask 077
export LC_ALL=C
for cmd in python3 bash mktemp mkdir cat rm sha256sum timeout; do
    command -v "$cmd" >/dev/null 2>&1 || { printf 'Required command missing: %s\n' "$cmd" >&2; exit 1; }
done
work=$(mktemp -d /tmp/eiit-standalone.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -p -- "$work/standalone/tests"
cat > "$work/proxmox-hardware-audit-v1.3.sh" <<'EIIT_EMBEDDED_COLLECTOR_V13_END'
#!/usr/bin/env bash
# Proxmox Hardware Intelligence & Live System Audit | v1.3
# Read-only; no package installation, configuration changes or stress testing.
export LC_ALL=C
section() { printf '\n%s\n  %s\n%s\n' '================================================================' "$1" '================================================================'; }
field() { printf '%-27s : %s\n' "$1" "$2"; }
readval() { local v; v=$(cat "$1" 2>/dev/null) && [[ -n $v ]] && printf '%s' "$v" || printf 'Unavailable'; }
has() { command -v "$1" >/dev/null 2>&1; }
optional() { if has "$1"; then "$@" || printf 'Command unavailable or failed.\n'; else printf '%s not installed.\n' "$1"; fi; }
DMI=/sys/class/dmi/id
section 'PROXMOX HARDWARE INTELLIGENCE | v1.3'
field 'Report time' "$(date '+%Y-%m-%d %H:%M:%S %Z')"
field 'Hostname' "$(hostname)"
field 'Manufacturer' "$(readval "$DMI/sys_vendor")"
field 'Product model' "$(readval "$DMI/product_name")"
field 'Motherboard' "$(readval "$DMI/board_name")"
field 'BIOS vendor' "$(readval "$DMI/bios_vendor")"
field 'BIOS version' "$(readval "$DMI/bios_version")"
field 'BIOS date' "$(readval "$DMI/bios_date")"
field 'Kernel' "$(uname -r)"
field 'Operating system' "$(. /etc/os-release 2>/dev/null; printf '%s' "${PRETTY_NAME:-Unavailable}")"
if (( EUID != 0 )); then echo 'NOTE: Run as root on the physical host for full sensor and firmware access.'; fi
section '01 | PROCESSOR & VIRTUALIZATION'
lscpu | grep -E '^(Architecture|CPU op-mode\(s\)|Address sizes|CPU\(s\)|On-line CPU\(s\) list|Off-line CPU\(s\) list|Vendor ID|Model name|CPU family|Model|Thread\(s\) per core|Core\(s\) per socket|Socket\(s\)|Stepping|CPU scaling MHz|CPU MHz|CPU max MHz|CPU min MHz|Virtualization|L[123][di]? cache|NUMA node\(s\)):'
field 'Visible physical cores' "$(lscpu -p=SOCKET,CORE | awk '!/^#/ && !seen[$0]++ {n++} END {print n+0}')"
field 'Microcode' "$(awk -F ': *' '/^microcode/ {print $2; exit}' /proc/cpuinfo)"
field 'Frequency governor (CPU0)' "$(readval /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor)"
section '02 | RAM (PHYSICAL MEMORY) | CAPACITY & UTILIZATION'
if has dmidecode; then
  ram_dmi=$(dmidecode -t 17 2>/dev/null)
  if [[ -n "$ram_dmi" ]]; then
    printf '%s\n' "$ram_dmi" | awk '
      /^Memory Device$/ {slots++}
      /^[[:space:]]+Size:/ {
        if ($2 == "No") empty++
        else if ($2 ~ /^[0-9]+$/ && ($3 == "MB" || $3 == "GB" || $3 == "TB" || $3 == "kB")) {
          populated++
          mib += $2 * ($3 == "TB" ? 1048576 : $3 == "GB" ? 1024 : $3 == "kB" ? 1/1024 : 1)
        } else if ($2 ~ /^[0-9]+$/ && $3 == "Bytes") {populated++; mib += $2/1048576}
        else unknown++
      }
      END {
        if (populated && !unknown && populated+empty == slots) printf "%-27s : %.2f GiB (firmware reported)\n", "Installed physical RAM", mib/1024
        else printf "%-27s : Unavailable or incomplete\n", "Installed physical RAM"
        if (slots) {
          printf "%-27s : %d\n", "Memory slots reported", slots
          printf "%-27s : %d\n", "Occupied slots identified", populated
          printf "%-27s : %d\n", "Empty slots identified", empty
          if (slots-populated-empty > 0) printf "%-27s : %d\n", "Slots with unknown size", slots-populated-empty
        }
      }'
    dmidecode -t 16 2>/dev/null | grep -E 'Maximum Capacity:|Number Of Devices:|Error Correction Type:'
  else echo 'Installed physical RAM and slot details: unavailable from firmware.'; fi
else echo 'Installed physical RAM and slot details: dmidecode not installed.'; fi
awk '
  /^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2; ok=1} /^MemFree:/ {f=$2}
  /^SwapTotal:/ {st=$2} /^SwapFree:/ {sf=$2}
  END {
    printf "%-27s : %.2f GiB\n", "Usable RAM (Linux)", t/1048576
    if (ok && t>0) {
      printf "%-27s : %.2f GiB\n", "RAM used (total-available)", (t-a)/1048576
      printf "%-27s : %.2f GiB\n", "RAM available", a/1048576
      printf "%-27s : %.1f%%\n", "RAM utilization", 100*(t-a)/t
    } else print "RAM available/utilization: unavailable"
    printf "%-27s : %.2f GiB\n", "RAM completely free", f/1048576
    printf "%-27s : %.2f / %.2f GiB used\n", "Swap", (st-sf)/1048576, st/1048576
  }' /proc/meminfo
if [[ -n "${ram_dmi:-}" ]]; then
  printf '\nPHYSICAL RAM MODULE DETAILS\n'
  printf '%s\n' "$ram_dmi" | awk '/^Memory Device$/ {print "\nMemory Device"} /^[[:space:]]+(Size|Form Factor|Locator|Bank Locator|Type|Speed|Configured Memory Speed|Configured Clock Speed|Manufacturer|Part Number|Rank|Data Width|Total Width):/ {print}'
fi
section '03 | STORAGE DEVICES & FILESYSTEMS'
lsblk -e 7 -o NAME,TYPE,SIZE,MODEL,TRAN,ROTA,FSTYPE,MOUNTPOINTS
printf '\nROTA: 0 = non-rotational; 1 = rotational (as reported by kernel).\n\n'
df -hT -l -x tmpfs -x devtmpfs
section '04 | GRAPHICS, NETWORK & STORAGE CONTROLLERS'
if has lspci; then lspci | grep -Ei 'VGA|3D controller|Display controller|Ethernet|Network controller|SATA controller|Non-Volatile|RAID|USB controller' || true; else echo 'lspci not installed.'; fi
section '05 | NETWORK INFRASTRUCTURE & CONNECTIVITY'
printf '\n05A | INTERFACE INVENTORY (PHYSICAL & VIRTUAL)\n'
optional ip -br address
printf '\nCurrent MAC addresses, link states and MTU (bytes):\n'
printf '%-18s %-12s %-20s %-10s %-8s %s\n' 'INTERFACE' 'TYPE' 'CURRENT MAC' 'STATE' 'MTU' 'MASTER'
for nic in /sys/class/net/*; do
  [[ -d "$nic" ]] || continue
  iface=${nic##*/}
  kind=Virtual
  if [[ -d "$nic/bridge" ]]; then kind=Bridge
  elif [[ "$iface" == lo ]]; then kind=Loopback
  elif [[ -e "$nic/device" ]]; then kind=Physical
  fi
  master='-'
  if [[ -L "$nic/master" ]]; then master=$(basename "$(readlink "$nic/master")"); fi
  printf '%-18s %-12s %-20s %-10s %-8s %s\n' "$iface" "$kind" "$(readval "$nic/address")" "$(readval "$nic/operstate")" "$(readval "$nic/mtu")" "$master"
done
printf '\nInterface details (kernel link types, flags and addresses):\n'
optional ip -details link show

printf '\n05B | PHYSICAL ADAPTERS, PERMANENT MAC & LINK NEGOTIATION\n'
found_nic=0
for nic in /sys/class/net/*; do
  [[ -e "$nic/device" ]] || continue
  found_nic=1
  iface=${nic##*/}
  printf '\n--- %s ---\n' "$iface"
  field 'Current MAC address' "$(readval "$nic/address")"
  field 'Operational state' "$(readval "$nic/operstate")"
  field 'Carrier (1=up, 0=down)' "$(readval "$nic/carrier")"
  speed=$(readval "$nic/speed")
  [[ $speed =~ ^[0-9]+$ ]] && speed="$speed Mb/s" || speed='Unavailable'
  field 'Link speed' "$speed"
  field 'Duplex (kernel)' "$(readval "$nic/duplex")"
  field 'MTU (bytes)' "$(readval "$nic/mtu")"
  if [[ -L "$nic/device/driver" ]]; then
    field 'Kernel driver' "$(basename "$(readlink "$nic/device/driver")")"
  fi
  field 'Hardware device path' "$(readlink -f "$nic/device" 2>/dev/null)"
  if has ethtool; then
    perm=$(timeout 5s ethtool -P "$iface" 2>/dev/null | awk '/^Permanent address:/ {print $3; exit}')
    if [[ ! $perm =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ || $perm == '00:00:00:00:00:00' ]]; then
      perm='Unavailable (not reported by driver)'
    fi
    field 'Permanent hardware MAC' "$perm"
    printf 'Driver and firmware information:\n'
    timeout 5s ethtool -i "$iface" 2>/dev/null || echo 'Driver/firmware query unavailable.'
    printf 'Link negotiation details:\n'
    link_info=$(timeout 5s ethtool "$iface" 2>/dev/null | grep -E '^[[:space:]]*(Speed|Duplex|Auto-negotiation|Supports auto-negotiation|Advertised auto-negotiation|Link partner advertised auto-negotiation|Link detected|Port|MDI-X|Transceiver):')
    if [[ -n "$link_info" ]]; then printf '%s\n' "$link_info"; else echo 'Link negotiation query unavailable (common for wireless adapters).'; fi
  else
    echo 'Permanent MAC, firmware and auto-negotiation: ethtool not installed; no package changes made.'
  fi
done
(( found_nic )) || echo 'No physical network adapters visible in sysfs.'

printf '\n05C | ROUTING & DEFAULT GATEWAYS\n'
if has ip; then
  for family in -4 -6; do
    printf '\n%s default routes (all tables):\n' "$family"
    defaults=$(ip "$family" route show table all default 2>/dev/null)
    if [[ -n "$defaults" ]]; then printf '%s\n' "$defaults"; else echo 'No default route reported, or query unavailable.'; fi
    printf '%s routing tables:\n' "$family"
    ip "$family" route show table all || echo 'Route query unavailable.'
    printf '%s policy routing rules:\n' "$family"
    ip "$family" rule show || echo 'Policy rule query unavailable.'
  done
else echo 'ip command unavailable.'; fi

printf '\n05D | DNS RESOLVER CONFIGURATION\n'
if [[ -r /etc/resolv.conf ]]; then
  field 'Resolver file' "$(readlink -f /etc/resolv.conf)"
  awk '$1 ~ /^(nameserver|search|domain|options)$/ {print}' /etc/resolv.conf
  echo 'Note: A loopback nameserver may be a local DNS stub, not an upstream server.'
else echo '/etc/resolv.conf unavailable.'; fi
if has resolvectl; then
  printf '\nPer-link DNS servers and routing domains (when systemd-resolved is active):\n'
  timeout 5s resolvectl dns 2>/dev/null || echo 'Per-link DNS query unavailable.'
  timeout 5s resolvectl domain 2>/dev/null || echo 'Per-link DNS domain query unavailable.'
fi

printf '\n05E | BRIDGES & VLANs (LIVE KERNEL STATE)\n'
printf 'Linux bridge attributes, including VLAN filtering:\n'
optional ip -details link show type bridge
printf '\nBridge ports and forwarding state:\n'
optional bridge -details link show
printf '\nBridge VLAN membership (PVID, tagged/untagged flags):\n'
optional bridge -details vlan show
printf '\n802.1Q / 802.1ad VLAN interfaces and parent links:\n'
optional ip -details link show type vlan
if has ovs-vsctl; then
  printf '\nOpen vSwitch topology (if configured):\n'
  timeout 5s ovs-vsctl --timeout=4 show 2>/dev/null || echo 'Open vSwitch topology unavailable.'
fi
printf '\nSaved Proxmox/ifupdown network configuration (selected directives):\n'
# Limit output to network-related directives; never print arbitrary hooks or passwords.
# Resolve conventional source/source-directory includes, including relative paths.
if has python3; then
python3 - <<'PYNETCONF'
from pathlib import Path
import glob, shlex, re

seen = set()
allowed = {
    'auto', 'allow-auto', 'allow-hotplug', 'iface', 'address', 'netmask',
    'gateway', 'mtu', 'hwaddress', 'bridge-ports', 'bridge_ports',
    'bridge-stp', 'bridge_stp', 'bridge-fd', 'bridge_fd', 'bridge-vlan-aware',
    'bridge-vids', 'bridge-pvid', 'bridge-access', 'bridge-allow-untagged',
    'vlan-raw-device', 'vlan-id', 'vlan-protocol', 'bond-slaves', 'bond-mode',
    'bond-miimon', 'bond-xmit-hash-policy', 'dns-nameservers', 'dns-search',
    'dns-domain', 'ovs_type', 'ovs_ports', 'ovs_bridge', 'ovs_bonds',
}

def inspect(path, depth=0):
    path = Path(path)
    try:
        real = path.resolve()
        if real in seen or depth > 20 or len(seen) >= 256 or not real.is_file():
            return
        seen.add(real)
        lines = real.read_text(errors='replace').splitlines()
    except OSError:
        print(f'Configuration unreadable: {path}')
        return
    print(f'-- {path} --')
    for raw in lines:
        try:
            parts = shlex.split(raw, comments=True)
        except ValueError:
            continue
        if not parts:
            continue
        key = parts[0]
        if key in ('source', 'source-directory'):
            for pattern in parts[1:]:
                p = Path(pattern)
                if not p.is_absolute():
                    p = path.parent / p
                for match in sorted(glob.glob(str(p))):
                    if key == 'source-directory':
                        d = Path(match)
                        if d.is_dir():
                            for child in sorted(d.iterdir()):
                                if re.fullmatch(r'[A-Za-z0-9_-]+', child.name):
                                    inspect(child, depth+1)
                    else:
                        inspect(match, depth+1)
        elif key in allowed:
            print('  ' + ' '.join(parts))

inspect('/etc/network/interfaces')
if not seen:
    print('No readable /etc/network/interfaces configuration.')
if Path('/etc/network/interfaces.new').exists():
    print('NOTICE: /etc/network/interfaces.new exists; pending configuration may differ from live state. Not applied or displayed.')
PYNETCONF
else
  echo 'Python 3 unavailable; showing selected directives in main file only.'
  if [[ -r /etc/network/interfaces ]]; then
    awk '$1 ~ /^(auto|allow-hotplug|iface|address|netmask|gateway|mtu|bridge-ports|bridge-vlan-aware|bridge-vids|bridge-pvid|vlan-raw-device|vlan-id)$/ {sub(/[[:space:]]+#.*/, ""); print}' /etc/network/interfaces
  else echo 'Main configuration unavailable.'; fi
fi
echo 'Saved host configuration and live VLAN state may differ. External switch VLANs are not discovered.'

printf '\n05F | NETWORK ERROR & DROP COUNTERS\n'
echo 'Cumulative kernel counters, not a live packet-loss percentage.'
printf '%-18s %14s %14s %12s %12s %12s %12s\n' 'INTERFACE' 'RX PACKETS' 'TX PACKETS' 'RX ERRORS' 'TX ERRORS' 'RX DROPS' 'TX DROPS'
for nic in /sys/class/net/*; do
  [[ -d "$nic" ]] || continue
  printf '%-18s %14s %14s %12s %12s %12s %12s\n' "${nic##*/}" \
    "$(readval "$nic/statistics/rx_packets")" "$(readval "$nic/statistics/tx_packets")" \
    "$(readval "$nic/statistics/rx_errors")" "$(readval "$nic/statistics/tx_errors")" \
    "$(readval "$nic/statistics/rx_dropped")" "$(readval "$nic/statistics/tx_dropped")"
done

printf '\n05G | TAILSCALE CONNECTIVITY (LOCAL STATUS)\n'
if has tailscale; then
  if has systemctl; then field 'tailscaled service' "$(systemctl is-active tailscaled 2>/dev/null || true)"; fi
  if has python3; then
    timeout 8s tailscale status --json 2>/dev/null | python3 -c '
import json, sys
try:
    d=json.load(sys.stdin)
    if not isinstance(d,dict): raise ValueError()
except (ValueError, OSError):
    print("Tailscale local status unavailable (daemon stopped, access denied or query timed out).")
    sys.exit(0)
s=d.get("Self") or {}
print("Backend state:", d.get("BackendState") or "Unavailable")
print("Local online flag:", s.get("Online", "Unavailable"))
print("Tailscale IPs:", ", ".join(d.get("TailscaleIPs") or s.get("TailscaleIPs") or []) or "Unavailable")
health=d.get("Health")
if isinstance(health,list):
    print("Reported health warnings:", len(health))
    for item in health: print(" -", item)
else: print("Health warnings: not reported")
print("Peer inventory intentionally omitted; no active peer or internet reachability test performed.")
'
  else
    echo 'Python 3 unavailable; JSON status not displayed to avoid exposing peer inventory.'
    timeout 5s tailscale ip 2>/dev/null || echo 'Tailscale IP unavailable.'
  fi
else echo 'Tailscale client not installed on this host.'; fi
section '06 | TEMPERATURES & FAN SENSORS'
if has sensors && sensors; then :; else
  found=0
  for f in /sys/class/hwmon/hwmon*/temp*_input; do
    [[ -r "$f" ]] || continue
    v=$(cat "$f" 2>/dev/null) || continue
    [[ $v =~ ^-?[0-9]+$ ]] || continue
    label=$(cat "${f%_input}_label" 2>/dev/null) || label=${f##*/}
    printf '%-18s %-22s %s\n' "$(readval "${f%/*}/name")" "$label" "$(awk -v x="$v" 'BEGIN {printf "%.1f C",x/1000}')"
    found=1
  done
  (( found )) || echo 'No readable temperature sensors exposed.'
fi
section '07 | LIVE CPU UTILIZATION & POWER (5-SECOND SAMPLE)'
if has python3; then
python3 - <<'PY'
from pathlib import Path
import time

def cpu():
    v = list(map(int, Path('/proc/stat').read_text().splitlines()[0].split()[1:9]))
    return sum(v), v[3] + v[4]

def read(p):
    return p.read_text().strip()

# Prefer one powercap backend per package to avoid double counting.
base = Path('/sys/class/powercap')
paths = sorted([*base.glob('*/energy_uj'), *base.glob('*/*/energy_uj')],
               key=lambda p: ('mmio' in str(p), str(p)))
zones = {}
for e in paths:
    try:
        name = read(e.parent / 'name')
        if not (name.startswith('package-') or name in ('psys', 'platform')):
            continue
        int(read(e))
        maximum = int(read(e.parent / 'max_energy_range_uj'))
        if maximum > 0:
            zones.setdefault(name, (e, maximum))
    except (OSError, ValueError):
        continue

def sample():
    result = {}
    for name, (e, maximum) in zones.items():
        try:
            result[name] = (int(read(e)), time.monotonic())
        except (OSError, ValueError):
            pass
    return result

c0 = cpu()
a = sample()
time.sleep(5)
b = sample()
c1 = cpu()
total, idle = c1[0]-c0[0], c1[1]-c0[1]
if total > 0:
    print(f'CPU busy (excludes I/O wait): {100*(total-idle)/total:.1f}%')
clocks = []
for p in Path('/sys/devices/system/cpu').glob('cpu[0-9]*/cpufreq/scaling_cur_freq'):
    try:
        clocks.append(int(read(p))/1000)
    except (OSError, ValueError):
        pass
if clocks:
    print(f'Reported CPU frequency (MHz): min {min(clocks):.0f}, max {max(clocks):.0f}, mean {sum(clocks)/len(clocks):.0f}')
packages = []
for name in sorted(a.keys() & b.keys()):
    v0,t0 = a[name]; v1,t1 = b[name]
    elapsed = t1-t0
    if elapsed <= 0:
        continue
    delta = v1-v0
    if delta < 0:
        delta += zones[name][1]
    if delta < 0:
        continue
    watts = delta/1e6/elapsed
    print(f'{name}: {watts:.2f} W average (hardware energy telemetry)')
    if name.startswith('package-'):
        packages.append(watts)
expected = [n for n in zones if n.startswith('package-')]
if packages and len(packages) == len(expected):
    print(f'Combined observed CPU package power: {sum(packages):.2f} W')
elif packages:
    print('Combined CPU package power: incomplete readings')
else:
    print('CPU package power: unavailable (no readable supported energy counters)')
print('Wall-outlet power: not measured by CPU energy counters.')
PY
else echo 'Python 3 unavailable; live CPU and power sample skipped.'; fi
if has ipmitool && { [[ -c /dev/ipmi0 ]] || [[ -c /dev/ipmi/0 ]] || [[ -c /dev/ipmidev/0 ]]; }; then
  printf '\nOptional management-controller system power (not necessarily wall power):\n'
  timeout 8s ipmitool dcmi power reading 2>/dev/null || echo 'System power telemetry unavailable.'
else echo 'Management-controller system power: unavailable on this host.'; fi
section '08 | SYSTEM HEALTH & PROXMOX INVENTORY'
uptime
if has systemctl; then systemctl --failed --no-pager --plain; fi
printf '\nProxmox version:\n'; optional pveversion
printf '\nVirtual machines:\n'; optional qm list
printf '\nLinux containers:\n'; optional pct list
if has python3; then
python3 - <<'PYEXTRA'
import os, re, json, shutil, subprocess, socket, datetime
from pathlib import Path

def run(args, seconds=10):
    if not shutil.which(args[0]): return None, '', 'command missing: '+args[0]
    try:
        p=subprocess.run(args, capture_output=True, text=True, errors='replace', timeout=seconds, env={**os.environ,'LC_ALL':'C'})
        return p.returncode,p.stdout,p.stderr.strip()
    except (OSError,subprocess.TimeoutExpired) as e: return None,'',str(e)

def obj(args, seconds=10):
    rc,out,err=run(args,seconds)
    try: return rc,json.loads(out),err
    except (ValueError,TypeError): return rc,None,err

def clean(v):
    return re.sub(r'[\x00-\x1f\x7f]+',' ',str(v)).strip() if v is not None else 'Unavailable'
def field(k,v): print(f'{k:<33}: {clean(v)}')
def detail(label,args,seconds=10):
    rc,out,err=run(args,seconds)
    print('\n'+label+':')
    print(out.strip() or 'No output.')
    if rc!=0: print('Query unavailable or nonzero exit:',rc,clean(err))
    return rc,out

def number(v): return isinstance(v,(int,float)) and not isinstance(v,bool)
def fmt(v,suffix=''): return str(v)+suffix if number(v) else 'N/A'
def sec(label): print('\n'+'='*64+'\n  '+label+'\n'+'='*64)

def storage():
    sec('09 | STORAGE HEALTH & RELIABILITY [DASHBOARD 07]')
    rc,data,err=obj(['lsblk','-d','-J','-o','NAME,TYPE,TRAN,ROTA,MODEL'])
    rc_inventory=rc
    disks=[d for d in (data or {}).get('blockdevices',[]) if d.get('type')=='disk'] if isinstance(data,dict) and rc==0 else []
    field('SMART disks detected',len(disks) if rc==0 and isinstance(data,dict) else 'Unavailable')
    passed=warn=unknown=0
    for disk in disks:
        name=disk.get('name',''); tran=disk.get('tran') or ''
        if not re.fullmatch(r'[\w.-]+',name): unknown+=1; continue
        dev='/dev/'+name
        cmd=['smartctl','-j','-a']
        # Do not intentionally wake sleeping ATA disks. No guarantee for USB bridges.
        if tran in ('ata','sata'): cmd+=['-n','standby,2']
        rc,d,err=obj(cmd+[dev],15)
        d=d if isinstance(d,dict) else {}
        nv=d.get('nvme_smart_health_information_log') or {}
        smart=(d.get('smart_status') or {}).get('passed')
        critical=nv.get('critical_warning'); wear=nv.get('percentage_used'); media=nv.get('media_errors')
        # SMART bits 3-7 convey health/history; bits 0-2 indicate command/data problems.
        if smart is False or (number(critical) and critical!=0) or (number(media) and media>0) or (number(wear) and wear>=100) or (isinstance(rc,int) and rc & 248): status='Review'; warn+=1
        elif smart is True and isinstance(rc,int) and not rc & 7: status='Passed'; passed+=1
        else: status='Unknown'; unknown+=1
        temp=nv.get('temperature',(d.get('temperature') or {}).get('current'))
        hours=nv.get('power_on_hours',(d.get('power_on_time') or {}).get('hours'))
        written=nv.get('data_units_written'); tb=f'{written*512000/1e12:.2f} TB' if number(written) else 'N/A'
        # NVMe percentage_used is endurance consumed, not predicted remaining time.
        wearstr=fmt(wear,'%')
        print('EIIT_DISK | '+' | '.join(clean(v).replace('|','/') for v in [name,status,fmt(temp,' C'),wearstr,fmt(hours,' h'),tb,fmt(media),fmt(critical)]))
        field('Drive model '+name,d.get('model_name') or disk.get('model') or 'Unavailable')
        field('SMART exit '+name,rc)
        field('NVMe spare / threshold '+name,fmt(nv.get('available_spare'),'%')+' / '+fmt(nv.get('available_spare_threshold'),'%'))
        field('NVMe unsafe shutdowns '+name,fmt(nv.get('unsafe_shutdowns')))
        field('NVMe error log entries '+name,fmt(nv.get('num_err_log_entries')))
        for a in (d.get('ata_smart_attributes') or {}).get('table',[]):
            if a.get('id') in (5,9,187,188,190,194,196,197,198,199,202,231,233,241,242):
                field('ATA '+name+' '+str(a.get('name')), (a.get('raw') or {}).get('string','N/A'))
        if status=='Unknown': field('SMART query note '+name,err or 'Missing/partial data, sleeping drive or unsupported device')
    valid_disk_inventory = rc_inventory == 0 and isinstance(data,dict)
    field('SMART passed',passed if valid_disk_inventory else 'Unavailable'); field('SMART review',warn if valid_disk_inventory else 'Unavailable'); field('SMART unknown',unknown if valid_disk_inventory else 'Unavailable')
    print('NVMe wear is percentage of rated endurance used; SATA vendor-specific wear is not converted to lifespan. SMART Passed does not guarantee reliability.')
    rc,lvs,err=obj(['lvs','--reportformat','json','-o','vg_name,lv_name,lv_size,segtype,data_percent,metadata_percent'],12)
    pools=[]
    if rc==0 and isinstance(lvs,dict):
        for report in lvs.get('report',[]):
            for lv in report.get('lv',[]):
                if lv.get('segtype','').strip()=='thin-pool':
                    pools.append(lv)
                    print('EIIT_POOL | '+' | '.join(clean(lv.get(k) or 'N/A').replace('|','/') for k in ('vg_name','lv_name','lv_size','data_percent','metadata_percent')))
    field('Thin pools detected',len(pools) if rc==0 and isinstance(lvs,dict) else 'Unavailable')
    rc,d,err=obj(['pvesh','get','/cluster/resources','--type','storage','--output-format','json'],12)
    node=socket.gethostname().split('.')[0]
    print('\nProxmox cached storage inventory (local node; may be stale):')
    if rc==0 and isinstance(d,list):
        for r in d:
            if r.get('node')!=node: continue
            total=r.get('maxdisk'); used=r.get('disk'); pct=f'{100*used/total:.1f}%' if number(total) and total>0 and number(used) else 'N/A'
            print('EIIT_STORAGE | '+' | '.join(clean(v).replace('|','/') for v in (r.get('storage') or r.get('id'),r.get('status'),pct)))
    else: print('Cached storage query unavailable:',clean(err))
    if shutil.which('zpool'): detail('ZFS pool status (if present)',['zpool','status','-x'])

def cluster():
    sec('10 | PROXMOX CLUSTER & QUORUM [DASHBOARD 08]')
    cfg=Path('/etc/pve/corosync.conf')
    if not Path('/etc/pve').is_dir(): mode='Unavailable (not a PVE host)'
    elif cfg.is_file(): mode='Configured cluster'
    else: mode='No cluster configuration observed'
    field('Cluster mode',mode)
    rc,out=detail('Cluster status',['pvecm','status'])
    def get(k):
        m=re.search(r'^'+re.escape(k)+r'\s*:\s*(.+)$',out,re.M); return m.group(1).strip() if rc==0 and m else 'Unavailable'
    for k,label in [('Name','Cluster name'),('Nodes','Cluster member count'),('Quorate','Cluster quorate'),('Expected votes','Cluster expected votes'),('Total votes','Cluster total votes'),('Quorum','Cluster quorum threshold')]: field(label,get(k))
    detail('Current membership',['pvecm','nodes'])
    rc,d,err=obj(['pvesh','get','/cluster/resources','--type','node','--output-format','json'],12)
    if rc==0 and isinstance(d,list):
        for r in d:
            cpu=r.get('cpu'); mem=r.get('mem'); mx=r.get('maxmem'); up=r.get('uptime')
            pct=lambda v: f'{v*100:.1f}%' if number(v) else 'N/A'
            print('EIIT_NODE | '+' | '.join(clean(v).replace('|','/') for v in (r.get('node'),r.get('status'),pct(cpu),pct(mem/mx) if number(mem) and number(mx) and mx>0 else 'N/A',f'{up/3600:.1f} h' if number(up) else 'N/A')))
        field('Cluster inventory nodes',len(d))
    else: field('Cluster inventory nodes','Unavailable')
    for service in ('pve-cluster','corosync','pve-ha-crm','pve-ha-lrm'):
        rc,out,err=run(['systemctl','is-active',service]); field('Service '+service,out.strip() or 'Unavailable')
    if Path('/etc/pve/ceph.conf').is_file(): detail('Ceph status',['ceph','-s'],12)
    else: print('No local Ceph configuration observed.')
    print('Cluster resource statistics are cached and may be stale. A quorum device may contribute votes without being a compute node.')

def security():
    sec('11 | SECURITY POSTURE ASSESSMENT [DASHBOARD 09]')
    rc,out,err=run(['/usr/sbin/sshd','-T'])
    vals={}
    if rc==0: vals=dict(line.split(None,1) for line in out.splitlines() if len(line.split(None,1))==2)
    for k,label in [('permitrootlogin','SSH root login'),('passwordauthentication','SSH password authentication'),('pubkeyauthentication','SSH public key authentication'),('kbdinteractiveauthentication','SSH keyboard interactive'),('permitemptypasswords','SSH empty passwords')]: field(label,vals.get(k,'Unavailable'))
    print('SSH values are default effective configuration, not connection-specific Match rules or Tailscale SSH policy.')
    node=socket.gethostname().split('.')[0]
    for endpoint,label in [('/cluster/firewall/options','Firewall datacenter enabled'),(f'/nodes/{node}/firewall/options','Firewall node enabled')]:
        rc,d,err=obj(['pvesh','get',endpoint,'--output-format','json'])
        value=d.get('enable') if rc==0 and isinstance(d,dict) else None
        field(label, 'Yes' if value in (1,True,'1') else 'No' if value in (0,False,'0') else 'Not explicitly reported')
    for service in ('pve-firewall','proxmox-firewall','fail2ban','ssh','pveproxy'):
        rc,out,err=run(['systemctl','is-active',service]); field('Service '+service,out.strip() or 'Unavailable')
    detail('Legacy firewall runtime status',['pve-firewall','status'])
    print('Firewall service state is not proof of effective packet filtering. External firewall policy not assessed.')
    vuln=Path('/sys/devices/system/cpu/vulnerabilities'); entries=[]
    if vuln.is_dir():
        for p in sorted(vuln.iterdir()):
            try: entries.append((p.name,p.read_text().strip()))
            except OSError: pass
    field('CPU vulnerability entries',len(entries) if entries else 'Unavailable')
    field('CPU vulnerable reports',sum(v.lower().startswith('vulnerable') for _,v in entries) if entries else 'Unavailable')
    for k,v in entries: field('CPU '+k,v)
    rc,out,err=run(['mokutil','--sb-state']); field('Secure Boot',out.strip() if rc==0 and out.strip() else 'Unavailable')
    field('TPM device observed','Yes' if any(Path('/dev').glob('tpm[0-9]*')) else 'No device observed')
    rc,out,err=run(['apt','list','--upgradable'],15)
    updates=[line for line in out.splitlines() if '/' in line and '[upgradable from:' in line]
    field('Cached upgradable packages',len(updates) if rc==0 else 'Unavailable')
    files=list(Path('/var/lib/apt/lists').glob('*_Packages*')) if Path('/var/lib/apt/lists').is_dir() else []
    try: latest=max(p.stat().st_mtime for p in files); field('Newest APT package index UTC',datetime.datetime.fromtimestamp(latest,datetime.timezone.utc).strftime('%Y-%m-%d %H:%M'))
    except (ValueError,OSError): field('Newest APT package index UTC','Unavailable')
    print('Local package cache only; no repository refresh or CVE lookup. Zero cached upgrades does not prove fully patched.')
    if rc==0:
        for line in updates: print(line)
    field('Reboot-required marker','Present' if Path('/run/reboot-required').exists() else 'Not present (not definitive)')
    cert=Path(f'/etc/pve/nodes/{node}/pveproxy-ssl.pem'); cert=cert if cert.is_file() else Path(f'/etc/pve/nodes/{node}/pve-ssl.pem')
    rc,out,err=run(['openssl','x509','-in',str(cert),'-noout','-enddate']); field('Local PVE certificate expiry',out.strip().removeprefix('notAfter=') if rc==0 and out.strip() else 'Unavailable')
    detail('Local listening TCP/UDP sockets (not external reachability)',['ss','-lntu'])
    print('Read-only local posture snapshot. No exploit scan, external reachability test, patch verification, or compliance certification.')

for f in (storage,cluster,security):
    try: f()
    except Exception as e: print('SECTION PARTIAL: '+f.__name__+': '+clean(e))
PYEXTRA
else
  echo 'Python 3 missing: advanced storage, cluster and security checks unavailable.'
fi
section 'AUDIT COMPLETE | NO CONFIGURATION CHANGES'
EIIT_EMBEDDED_COLLECTOR_V13_END
cat > "$work/standalone/eiit-standalone.py" <<'EIIT_EMBEDDED_RENDERER_END'
#!/usr/bin/env python3
"""EIIT Proxmox Standalone preview. No inventory, installation or telemetry upload."""
import argparse
import datetime as dt
import hashlib
import html
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

COLLECTOR = 'proxmox-hardware-audit-v1.3.sh'
SHA256 = 'cc4a7c0786a92dc2a56e82a9bdc94bbb41015e5f8a245660a2326849c992d7b8'
START = 'PROXMOX HARDWARE INTELLIGENCE | v1.3'
END = 'AUDIT COMPLETE | NO CONFIGURATION CHANGES'
UNKNOWN = 'Unavailable'
SECTIONS = [
    ('09 | STORAGE HEALTH & RELIABILITY [DASHBOARD 07]', 'Storage-Report.txt'),
    ('10 | PROXMOX CLUSTER & QUORUM [DASHBOARD 08]', 'Cluster-Report.txt'),
    ('11 | SECURITY POSTURE ASSESSMENT [DASHBOARD 09]', 'Security-Report.txt'),
]


def match(raw, pattern):
    m = re.search(pattern, raw, re.M)
    return m.group(1).strip() if m and m.group(1).strip() else UNKNOWN


def field(raw, key):
    return match(raw, r'^[ \t]*' + re.escape(key) + r'[ \t]*:[ \t]*([^\r\n]+)')


def valid(raw):
    lines = [line.strip() for line in raw.splitlines()]
    return START in lines and END in lines and lines.index(START) < lines.index(END)


def rows(raw, tag, count):
    return [p[1:] for line in raw.splitlines() if line.startswith(tag + ' | ')
            for p in [[s.strip() for s in line.split('|')]] if len(p) == count + 1]


def reports(raw, out):
    if not valid(raw):
        raise ValueError('Missing collector start/completion markers')
    f = lambda k: field(raw, k)
    def write(name, value):
        (out / name).write_text(value.rstrip() + '\n', encoding='utf-8')
    write('Full-Audit.txt', raw)
    for i, (heading, name) in enumerate(SECTIONS):
        nxt = SECTIONS[i+1][0] if i+1 < len(SECTIONS) else END
        a = re.search(r'(?m)^[ \t]*' + re.escape(heading) + r'[ \t]*$', raw)
        b = re.search(r'(?m)^[ \t]*' + re.escape(nxt) + r'[ \t]*$', raw[a.end():]) if a else None
        write(name, raw[a.start():a.end()+b.start()] if a and b else 'Section unavailable. See Full-Audit.txt.')
    disks = re.findall(r'^\S+[ \t]+disk[ \t]+([0-9.]+)([BKMGTPE]?)[ \t]+', raw, re.M)
    disk_lines = re.findall(r'^\S+[ \t]+disk[ \t]+([^\r\n]+)', raw, re.M)
    units = 'BKMGTPE'
    capacity = ('~%.1f GiB raw' % sum(float(n)*1024**(units.index(u or 'B')-3) for n,u in disks)) if disks and len(disks)==len(disk_lines) else UNKNOWN
    gpu = re.findall(r'^[0-9A-Fa-f:.]+[ \t]+(?:VGA compatible controller|3D controller|Display controller):[ \t]*([^\r\n]+)', raw, re.M)
    pve = match(raw, r'^pve-manager/([^/\s]+)')
    root = match(raw, r'^\S+\s+\S+\s+\S+\s+\S+\s+\S+\s+(\d+%)[ \t]+/[ \t]*$')
    package = f('Combined observed CPU package power')
    platform = match(raw, r'^(?:psys|platform):[ \t]*(\d+(?:\.\d+)?[ \t]+W) average \(hardware energy telemetry\)')
    controller = match(raw, r'^[ \t]*Instantaneous power reading:[ \t]*(\d+(?:\.\d+)?[ \t]+Watts?)')
    device = [(k,f(k)) for k in ['Hostname','Manufacturer','Product model','Operating system','Kernel','Architecture','CPU op-mode(s)','Installed physical RAM','Usable RAM (Linux)','BIOS date']] + [('Proxmox VE',pve),('Raw disk capacity',capacity),('Root filesystem used',root),('PCI graphics controllers',str(len(gpu)) if gpu else UNKNOWN)]
    energy = [('CPU package power',package),('Platform power',platform),('Controller power',controller),('Wall-outlet power','Not measured'),('Illustrative whole-PC scenario','10-25 W (not hardware-derived)'),('Projected energy','7.20-18.00 kWh / 30 days'),('Projected cost','$1.08-$2.70 at $0.15/kWh')]
    write('Energy-Summary.txt','POWER & ENERGY INTELLIGENCE\n'+'\n'.join(k+': '+v for k,v in energy)+'\nIllustration assumes 24/7 constant power; excludes fees and taxes. CPU and platform domains may overlap; do not add. External meter required for wall power.')
    write('Device-Summary.txt','DEVICE & OPERATING SYSTEM\n'+'\n'.join(k+': '+v for k,v in device+[("PCI GPU",g) for g in gpu])+'\nGPU memory and OS installation date are not established by this audit.')
    # Fleet-inspired layout: one shared scene for SVG and PNG.
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="3200" height="1900" viewBox="0 0 3200 1900">']
    BG, PANEL, CYAN, HEAD, LABEL, WHITE, GREEN, GOLD = ('#0B1220','#182333','#38BDF8','#7DD3FC','#94A3B8','#E2E8F0','#4ADE80','#FBBF24')
    def rect(x,y,w,h,c):
        svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}"/>')
    def text(x,y,value,size=23,color=WHITE,w=976,bold=False):
        value = ''.join(c if c.isprintable() else ' ' for c in str(value))
        # Conservative proportional width budget; full values remain in TXT.
        def width(v):
            return sum(0.30 if c in ' ilI.,:;!|/' else 0.88 if c in 'MW@%#' else 0.64 if c.isupper() else 0.57 for c in v)*size
        if width(value)>w:
            while value and width(value+'…')>w:
                value=value[:-1]
            value+='…'
        weight='bold' if bold else 'normal'
        svg.append(f'<text x="{x}" y="{y}" font-family="Segoe UI, Liberation Sans, DejaVu Sans, Arial, sans-serif" font-size="{size}" font-weight="{weight}" data-max-width="{w}" fill="{color}">{html.escape(value)}</text>')
    def panel(x,y,h,title):
        rect(x,y,1024,h,PANEL); rect(x,y,4,h,CYAN)
        text(x+24,y+40,title,26,HEAD,976,True)
    def item(x,y,label,value,size=23):
        text(x,y,label,21,LABEL,365)
        text(x+373,y,value,size,WHITE,603,True)
    def items(x,y,entries,step=32):
        for i,(k,v) in enumerate(entries): item(x,y+i*step,k,v)
    def note(x,y,v,color=LABEL):
        text(x,y,v,20,color,976)
    def table(x,y,headers,data,widths,smart=False):
        positions=[x+sum(widths[:i]) for i in range(len(widths))]
        for xx,ww,h in zip(positions,widths,headers): text(xx,y,h,19,HEAD,ww-8,True)
        for i,row in enumerate(data):
            for j,(xx,ww,v) in enumerate(zip(positions,widths,row)):
                color=(GREEN if v=='Passed' else GOLD if v=='Review' else LABEL) if smart and j==1 else WHITE
                text(xx,y+40+i*36,v,21,color,ww-8,smart and j==1)
    def tile(x,y,k,v,n,c):
        rect(x,y,480,106,BG); text(x+14,y+27,k,19,LABEL,452,True)
        text(x+14,y+66,v,32,c,452,True); text(x+14,y+94,n,17,LABEL,452)
    rect(0,0,3200,1900,BG); rect(0,0,3200,8,CYAN)
    text(40,49,'PROXMOX | INFRASTRUCTURE INTELLIGENCE',25,HEAD,1500,True)
    text(40,98,f('Hostname').upper()+' / '+f('Product model'),38,'#F8FAFC',3120,True)
    text(1600,46,f('Report time')+' | Proxmox VE '+pve+' | Standalone',21,LABEL,1560)
    metrics=[('CPU BUSY',f('CPU busy (excludes I/O wait)')),('RAM UTILIZATION',f('RAM utilization')),('CPU PACKAGE TEMPERATURE',match(raw,r'^coretemp\s+Package id 0\s+([^\r\n]+)')),('CPU PACKAGE POWER',package)]
    for i,(k,v) in enumerate(metrics):
        x=40+786*i; rect(x,116,762,110,PANEL)
        text(x+20,145,k,22,LABEL,722); text(x+20,189,v,38,'#F1F5F9',722,True)
        m=re.match(r'^(\d+(?:\.\d+)?)%',v)
        if i<2 and m:
            rect(x+20,210,722,6,'#334155')
            pct=max(0,min(100,float(m.group(1))))
            if pct: rect(x+20,210,max(1,round(722*pct/100)),6,CYAN)
    panel(40,250,340,'01 / PROCESSOR & MEMORY')
    items(64,329,[
        ('Processor',f('Model name')),('Physical cores / threads',f('Visible physical cores')+' / '+f('CPU(s)')),
        ('CPU frequency (MHz)',f('CPU min MHz')+' - '+f('CPU max MHz')),('Installed memory',f('Installed physical RAM')),
        ('Used / available RAM',f('RAM used (total-available)')+' / '+f('RAM available')),
        ('Memory slots in use',f('Occupied slots identified')+' / '+f('Memory slots reported')),
        ('Memory type / speed',match(raw,r'^[ \t]+Type:[ \t]*([^\r\n]+)')+' / '+match(raw,r'^[ \t]+Configured Memory Speed:[ \t]*([^\r\n]+)'))],36)
    panel(1088,250,340,'02 / NETWORK & CONNECTIVITY')
    items(1112,329,[
        ('Management (vmbr0)',match(raw,r'^vmbr0\s+\S+\s+([0-9.]+/\d+)')),('Default gateway',match(raw,r'^default via\s+(\S+)\s+dev\s+vmbr0\b')),
        ('DNS resolver',match(raw,r'^nameserver\s+(\S+)')),('Permanent MAC (first NIC)',f('Permanent hardware MAC')),
        ('Link / duplex / MTU',f('Link speed')+' / '+f('Duplex (kernel)')+' / '+f('MTU (bytes)')),
        ('Tailscale address',match(raw,r'^tailscale0\s+\S+\s+([0-9.]+/\d+)')),
        ('Tailscale / warnings',f('Backend state')+' / '+f('Reported health warnings'))],36)
    panel(2136,250,340,'03 / STORAGE & FIRMWARE')
    items(2160,329,[('Physical disks detected',str(len(disk_lines)) if disk_lines else UNKNOWN),('Root filesystem used',root),('Motherboard',f('Motherboard')),('BIOS version',f('BIOS version'))],33)
    text(2160,461,'DEVICE INVENTORY (first 3 disks)',20,LABEL,976,True)
    for i,d in enumerate(disk_lines[:3]): text(2160,492+i*30,re.sub(r'\s{2,}',' | ',d.strip()),21,WHITE,976)
    if not disk_lines: note(2160,492,'Unavailable; see Full-Audit.txt.')
    panel(40,614,462,'04 / SYSTEM HEALTH & NOTES')
    containers=re.findall(r'^[ \t]*\d+[ \t]+running[ \t]+(\S+)[ \t]*$',raw,re.M)
    items(64,693,[('Failed system services',match(raw,r'^(\d+) loaded units listed\.')),('Running containers',', '.join(containers) if containers else 'See full inventory'),('Kernel',f('Kernel')),('Report time',f('Report time')),('Proxmox VE',pve)],36)
    note(64,890,'Power details and projections: see section 05.',GOLD)
    for i,v in enumerate(['Network: first physical adapter; full details in Full-Audit.txt.','Container names shown when parsed; see full inventory.','Snapshot only; not a complete hardware health diagnosis.','Unknown values are not evidence of good health.']): note(64,935+i*32,v)
    panel(1088,614,462,'05 / POWER & ENERGY INTELLIGENCE')
    tile(1112,669,'CPU PACKAGE POWER',package,'5-second hardware sample',LABEL if package==UNKNOWN else GREEN)
    tile(1608,669,'PLATFORM POWER (PSYS)',platform,'Energy domain; not wall power',LABEL if platform==UNKNOWN else GREEN)
    tile(1112,785,'WALL-OUTLET POWER','Not measured','External meter required',LABEL)
    tile(1608,785,'WHOLE-PC POWER SCENARIO','10 - 25 W','Illustrative; not measured',GOLD)
    tile(1112,901,'PROJECTED MONTHLY ENERGY','7.20 - 18.00 kWh','Illustrative range; 24/7 for 30 days',GOLD)
    tile(1608,901,'PROJECTED MONTHLY COST (USD)','$1.08 - $2.70','$0.15/kWh; excludes fees and taxes',GOLD)
    note(1112,1031,'CPU and platform domains may overlap; never add them.')
    note(1112,1057,'Controller power: '+controller+' | See Energy-Summary.txt.')
    panel(2136,614,462,'06 / DEVICE & OPERATING SYSTEM')
    root_match=re.search(r'^\S+[ \t]+\S+[ \t]+(\S+)[ \t]+(\S+)[ \t]+\S+[ \t]+\d+%[ \t]+/[ \t]*$',raw,re.M)
    root_capacity=(root_match[2]+' used / '+root_match[1]+' total') if root_match else UNKNOWN
    items(2160,693,[('Operating system',f('Operating system')),('System architecture',f('Architecture')),('CPU supported modes',f('CPU op-mode(s)')),('Usable memory (Linux)',f('Usable RAM (Linux)')),('Raw disk capacity',capacity),('Root filesystem',root_capacity),('BIOS release date',f('BIOS date')),('Graphics controllers',str(len(gpu)) if gpu else 'Not reported')],32)
    text(2160,950,'GRAPHICS HARDWARE (PCI inventory)',20,LABEL,976,True)
    for i,g in enumerate(gpu[:2]): text(2160,982+i*30,g,22,WHITE,976,True)
    if not gpu: note(2160,982,'No PCI graphics controller reported; see full audit.')
    note(2160,1056,'GPU memory not measured; raw disk capacity is not free VM storage.')
    panel(40,1100,710,'07 / STORAGE HEALTH & RELIABILITY')
    items(64,1179,[('SMART drives detected',f('SMART disks detected')),('Passed / Review / Unknown',f('SMART passed')+' / '+f('SMART review')+' / '+f('SMART unknown'))],34)
    smart_rows=rows(raw,'EIIT_DISK',8)
    table(64,1258,['Device','SMART','Temp.','Wear used','Power-on','Written','Media errors','Critical flags'],smart_rows[:4],[124,114,100,106,136,122,126,148],True)
    if not smart_rows: note(64,1298,'No SMART rows returned; review Storage-Report.txt.')
    text(64,1473,'LOCAL LVM THIN POOLS (first 2; all in TXT)',22,HEAD,976,True)
    pools=rows(raw,'EIIT_POOL',5)
    for i,r in enumerate(pools[:2]): text(64,1515+i*35,r[0]+'/'+r[1]+' | '+r[2]+' | Data: '+r[3]+' | Metadata: '+r[4],21,WHITE,976)
    if not pools: note(64,1515,'No thin-pool rows returned; see detailed report.')
    for i,v in enumerate(['Proxmox cached storage entries: '+str(len(rows(raw,'EIIT_STORAGE',3)))+' reported.','NVMe wear is endurance used, not remaining time.','Passed SMART does not guarantee drive reliability.','First 4 drives shown; N/A = unavailable or unsupported.','SATA vendor-specific wear is not converted.','Full inventory, spare capacity and errors: Storage-Report.txt.']): note(64,1594+i*32,v)
    panel(1088,1100,710,'08 / PROXMOX CLUSTER & QUORUM')
    items(1112,1179,[('Cluster mode',f('Cluster mode')),('Cluster name',f('Cluster name')),('Quorate',f('Cluster quorate')),('Member count',f('Cluster member count')),('Votes (total / expected)',f('Cluster total votes')+' / '+f('Cluster expected votes')),('Quorum threshold',f('Cluster quorum threshold')),('Corosync / cluster FS',f('Service corosync')+' / '+f('Service pve-cluster'))],32)
    text(1112,1415,'NODE INVENTORY (cached; first 6)',22,HEAD,976,True)
    nodes=rows(raw,'EIIT_NODE',5)
    table(1112,1450,['Node','Status','CPU','RAM','Uptime'],nodes[:6],[330,160,140,140,206])
    if not nodes: note(1112,1490,'Node inventory unavailable; see full cluster report.')
    # Six rows finish at 1670; notes follow below.
    for i,v in enumerate(['Quorum votes can include a quorum device.','Cached node metrics may be stale.','Full membership, HA and Ceph status: Cluster-Report.txt.']): note(1112,1714+i*32,v)
    panel(2136,1100,710,'09 / SECURITY POSTURE ASSESSMENT')
    security=[('SSH root login','SSH root login'),('SSH password auth','SSH password authentication'),('SSH public key auth','SSH public key authentication'),('Datacenter firewall flag','Firewall datacenter enabled'),('Node firewall flag','Firewall node enabled')]
    entries=[(label,f(key)) for label,key in security]+[('Firewall services',f('Service pve-firewall')+' / '+f('Service proxmox-firewall'))]+[(label,f(key)) for label,key in [('Fail2ban service','Service fail2ban'),('Cached package upgrades','Cached upgradable packages'),('Newest APT index (UTC)','Newest APT package index UTC'),('CPU vulnerable reports','CPU vulnerable reports'),('CPU entries checked','CPU vulnerability entries'),('Secure Boot','Secure Boot'),('TPM device observed','TPM device observed'),('Reboot-required marker','Reboot-required marker'),('Local PVE certificate expiry','Local PVE certificate expiry')]]
    items(2160,1179,entries,32)
    note(2160,1670,'SSH defaults exclude Match rules; firewall flags do not prove filtering.',GOLD)
    for i,v in enumerate(['Cached updates are not a live patch or CVE check.','CPU status is limited to kernel-reported entries.','Full listeners and evidence: Security-Report.txt. No compliance verdict.']): note(2160,1703+i*32,v)
    rect(40,1832,3120,2,'#334155')
    text(40,1865,'LOCAL AUDIT EXPORT / Full-Audit.txt + Energy, Device, Storage, Cluster & Security reports',22,HEAD,3120,True)
    text(40,1890,'PRIVATE INFRASTRUCTURE DATA | REVIEW BEFORE SHARING | Long values and additional rows: see full TXT reports.',18,LABEL,3120)
    svg.append('</svg>'); write('Hardware-Dashboard.svg','\n'.join(svg))


# Built-in raster renderer for the limited SVG vocabulary emitted by reports().
# No external packages or fonts. Bitmap lettering is intentionally different
# from the SVG's system fonts, but both formats use the same data and layout.
def builtin_png(src, target):
    import struct
    import zlib
    import xml.etree.ElementTree as ET

    # Five-column, seven-row bitmap glyphs, encoded as five-bit row values.
    glyphs = {
        'A':(14,17,17,31,17,17,17),'B':(30,17,17,30,17,17,30),
        'C':(14,17,16,16,16,17,14),'D':(30,17,17,17,17,17,30),
        'E':(31,16,16,30,16,16,31),'F':(31,16,16,30,16,16,16),
        'G':(14,17,16,23,17,17,15),'H':(17,17,17,31,17,17,17),
        'I':(14,4,4,4,4,4,14),'J':(7,2,2,2,18,18,12),
        'K':(17,18,20,24,20,18,17),'L':(16,16,16,16,16,16,31),
        'M':(17,27,21,21,17,17,17),'N':(17,25,21,19,17,17,17),
        'O':(14,17,17,17,17,17,14),'P':(30,17,17,30,16,16,16),
        'Q':(14,17,17,17,21,18,13),'R':(30,17,17,30,20,18,17),
        'S':(15,16,16,14,1,1,30),'T':(31,4,4,4,4,4,4),
        'U':(17,17,17,17,17,17,14),'V':(17,17,17,17,17,10,4),
        'W':(17,17,17,21,21,21,10),'X':(17,17,10,4,10,17,17),
        'Y':(17,17,10,4,4,4,4),'Z':(31,1,2,4,8,16,31),
        'a':(0,0,14,1,15,17,15),'b':(16,16,22,25,17,17,30),
        'c':(0,0,14,17,16,17,14),'d':(1,1,13,19,17,17,15),
        'e':(0,0,14,17,31,16,14),'f':(6,9,8,28,8,8,8),
        'g':(0,0,15,17,15,1,14),'h':(16,16,22,25,17,17,17),
        'i':(4,0,12,4,4,4,14),'j':(2,0,6,2,2,18,12),
        'k':(16,16,18,20,24,20,18),'l':(12,4,4,4,4,4,14),
        'm':(0,0,26,21,21,21,21),'n':(0,0,22,25,17,17,17),
        'o':(0,0,14,17,17,17,14),'p':(0,0,30,17,30,16,16),
        'q':(0,0,15,17,15,1,1),'r':(0,0,22,25,16,16,16),
        's':(0,0,15,16,14,1,30),'t':(8,8,28,8,8,9,6),
        'u':(0,0,17,17,17,19,13),'v':(0,0,17,17,17,10,4),
        'w':(0,0,17,17,21,21,10),'x':(0,0,17,10,4,10,17),
        'y':(0,0,17,17,15,1,14),'z':(0,0,31,2,4,8,31),
        '0':(14,17,19,21,25,17,14),'1':(4,12,4,4,4,4,14),
        '2':(14,17,1,2,4,8,31),'3':(30,1,1,14,1,1,30),
        '4':(2,6,10,18,31,2,2),'5':(31,16,16,30,1,1,30),
        '6':(14,16,16,30,17,17,14),'7':(31,1,2,4,8,8,8),
        '8':(14,17,17,14,17,17,14),'9':(14,17,17,15,1,1,14),
        ' ':(0,0,0,0,0,0,0),'.':(0,0,0,0,0,12,12),
        ',':(0,0,0,0,4,4,8),':':(0,4,4,0,4,4,0),
        ';':(0,4,4,0,4,4,8),'-':(0,0,0,31,0,0,0),
        '_':(0,0,0,0,0,0,31),'/':(1,2,2,4,8,8,16),
        '\\':(16,8,8,4,2,2,1),'|':(4,4,4,4,4,4,4),
        '(':(2,4,8,8,8,4,2),')':(8,4,2,2,2,4,8),
        '[':(14,8,8,8,8,8,14),']':(14,2,2,2,2,2,14),
        '%':(25,25,2,4,8,19,19),'$':(4,15,20,14,5,30,4),
        '+':(0,4,4,31,4,4,0),'=':(0,0,31,0,31,0,0),
        '?':(14,17,1,2,4,0,4),'!':(4,4,4,4,4,0,4),
        '#':(10,10,31,10,31,10,10),'&':(12,18,20,8,21,18,13),
        '@':(14,17,23,21,23,16,14),'~':(0,0,9,22,0,0,0),
        '<':(2,4,8,16,8,4,2),'>':(8,4,2,1,2,4,8),
        '"':(10,10,0,0,0,0,0),"'":(4,4,0,0,0,0,0),
        '*':(0,21,14,31,14,21,0),'°':(6,9,9,6,0,0,0),
        '…':(0,0,0,0,0,21,0),'–':(0,0,0,31,0,0,0),
        '—':(0,0,0,31,0,0,0),
    }
    root = ET.parse(src).getroot()
    width, height = int(root.attrib['width']), int(root.attrib['height'])
    if (width, height) != (3200,1900):
        raise ValueError('Unexpected dashboard dimensions')
    stride = width*3
    pixels = bytearray(stride*height)

    def fill(x0,y0,x1,y1,color):
        x0,y0=max(0,x0),max(0,y0)
        x1,y1=min(width,x1),min(height,y1)
        if x0>=x1 or y0>=y1:
            return
        row=color*(x1-x0)
        for yy in range(y0,y1):
            offset=yy*stride+x0*3
            pixels[offset:offset+len(row)]=row

    for element in root:
        a=element.attrib
        color=bytes.fromhex(a['fill'].lstrip('#'))
        tag=element.tag.rsplit('}',1)[-1]
        x,y=int(a['x']),int(a['y'])
        if tag=='rect':
            fill(x,y,x+int(a['width']),y+int(a['height']),color)
        elif tag=='text':
            size=int(a['font-size'])
            sx=size*0.10
            sy=size*0.115
            top=y-7*sy
            for i,char in enumerate(element.text or ''):
                bitmap=glyphs.get(char,glyphs['?'])
                left=x+i*6*sx
                for row,bits in enumerate(bitmap):
                    for col in range(5):
                        if bits & (16 >> col):
                            fill(round(left+col*sx),round(top+row*sy),
                                 round(left+(col+1)*sx),round(top+(row+1)*sy),color)
        else:
            raise ValueError('Unsupported dashboard element: '+tag)

    def chunk(tag,data):
        return (struct.pack('>I',len(data))+tag+data+
                struct.pack('>I',zlib.crc32(tag+data)&0xffffffff))
    compressor=zlib.compressobj(6)
    compressed=[]
    for y in range(height):
        compressed.append(compressor.compress(b'\x00'+pixels[y*stride:(y+1)*stride]))
    compressed.append(compressor.flush())
    target.write_bytes(b'\x89PNG\r\n\x1a\n'+
        chunk(b'IHDR',struct.pack('>IIBBBBB',width,height,8,2,0,0,0))+
        chunk(b'IDAT',b''.join(compressed))+chunk(b'IEND',b''))


def native_cairo_png(src, target):
    """Render our own rect/text scene with the host's native Cairo library.
    No pip module or package installation. Uses system sans-serif fonts.
    """
    import ctypes as C
    import ctypes.util
    import xml.etree.ElementTree as ET
    name=C.util.find_library('cairo') or 'libcairo.so.2'
    lib=C.CDLL(name)
    P=C.c_void_p; I=C.c_int; D=C.c_double; S=C.c_char_p
    def bind(name, args, result=None):
        fn=getattr(lib,'cairo_'+name); fn.argtypes=args; fn.restype=result
        return fn
    surface_create=bind('image_surface_create',[I,I,I],P)
    surface_status=bind('surface_status',[P],I)
    create=bind('create',[P],P); status=bind('status',[P],I)
    destroy=bind('destroy',[P]); surface_destroy=bind('surface_destroy',[P])
    rgb=bind('set_source_rgb',[P,D,D,D]); rectangle=bind('rectangle',[P,D,D,D,D])
    fill=bind('fill',[P]); move=bind('move_to',[P,D,D])
    font=bind('select_font_face',[P,S,I,I]); size=bind('set_font_size',[P,D])
    show=bind('show_text',[P,S]); save=bind('save',[P]); restore=bind('restore',[P])
    clip=bind('clip',[P]); write_png=bind('surface_write_to_png',[P,S],I)
    class Extents(C.Structure):
        _fields_=[(n,D) for n in ('x_bearing','y_bearing','width','height','x_advance','y_advance')]
    extent=bind('text_extents',[P,S,C.POINTER(Extents)])
    root=ET.parse(src).getroot()
    w,h=int(root.attrib['width']),int(root.attrib['height'])
    if (w,h)!=(3200,1900): raise ValueError('Unexpected dashboard dimensions')
    surface=surface_create(0,w,h); ctx=None
    try:
        if surface_status(surface): raise RuntimeError('Cairo surface creation failed')
        ctx=create(surface)
        if status(ctx): raise RuntimeError('Cairo context creation failed')
        for element in root:
            a=element.attrib; tag=element.tag.rsplit('}',1)[-1]
            x,y=int(a['x']),int(a['y'])
            rgb(ctx,*(v/255 for v in bytes.fromhex(a['fill'].lstrip('#'))))
            if tag=='rect':
                rectangle(ctx,x,y,int(a['width']),int(a['height'])); fill(ctx)
            elif tag=='text':
                fs=int(a['font-size']); maxw=int(a.get('data-max-width',w-x))
                font(ctx,b'sans-serif',0,1 if a.get('font-weight')=='bold' else 0)
                size(ctx,fs); value=element.text or ''; e=Extents()
                def fits(v):
                    extent(ctx,v.encode('utf-8'),C.byref(e))
                    return max(e.x_advance,e.x_bearing+e.width)<=maxw
                if not fits(value):
                    while value and not fits(value+'…'): value=value[:-1]
                    value+='…'
                save(ctx)
                rectangle(ctx,x,y-fs*1.25,maxw,fs*1.55); clip(ctx)
                move(ctx,x,y); show(ctx,value.encode('utf-8')); restore(ctx)
            else: raise ValueError('Unsupported dashboard element: '+tag)
        if status(ctx) or write_png(surface,os.fsencode(target)):
            raise RuntimeError('Native Cairo PNG rendering failed')
    finally:
        if ctx: destroy(ctx)
        surface_destroy(surface)


def png(out):
    src=out/'Hardware-Dashboard.svg'; target=out/'Hardware-Dashboard.png'
    # Native Cairo provides smooth typography without a Python graphics package.
    try:
        native_cairo_png(src,target)
        print('PNG renderer: native Cairo (smooth fonts)')
        return True
    except (OSError,RuntimeError,ValueError,AttributeError):
        target.unlink(missing_ok=True)
    # Use optional renderers when available.
    if shutil.which('rsvg-convert'):
        try:
            subprocess.run(['rsvg-convert','-o',str(target),str(src)],check=True,timeout=60)
            return True
        except (OSError,subprocess.SubprocessError):
            target.unlink(missing_ok=True)
    try:
        import cairosvg
        cairosvg.svg2png(url=str(src),write_to=str(target))
        return True
    except Exception:
        target.unlink(missing_ok=True)
    print('WARNING: smooth renderer unavailable; PNG uses emergency bitmap lettering.')
    builtin_png(src,target)
    return True


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output-dir',type=Path,default=Path.cwd())
    args=p.parse_args()
    os.umask(0o077)
    if os.geteuid()!=0 or not shutil.which('pveversion'):
        p.error('Run as root on an authorized Proxmox host.')
    collector=Path(__file__).resolve().parent.parent/COLLECTOR
    try:
        if hashlib.sha256(collector.read_bytes()).hexdigest()!=SHA256: raise ValueError('Collector checksum mismatch')
        subprocess.run(['bash','-n',str(collector)],check=True,timeout=15)
        result=subprocess.run(['timeout','--kill-after=5s','240s','bash',str(collector)],capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=250)
        if result.returncode or not valid(result.stdout): raise ValueError(f'Collector incomplete (exit {result.returncode}); no dashboard published')
        args.output_dir.mkdir(parents=True,exist_ok=True)
        name=re.sub(r'[^A-Za-z0-9_.-]','_',field(result.stdout,'Hostname'))[:80]
        stamp=dt.datetime.now(dt.timezone.utc).strftime('%Y%m%dT%H%M%SZ')
        out=Path(tempfile.mkdtemp(prefix=f'EIIT-{name}-{stamp}-',dir=args.output_dir))
        reports(result.stdout,out)
        try: converted=png(out)
        except Exception as exc:
            (out/'Hardware-Dashboard.png').unlink(missing_ok=True); print('PNG conversion failed:',exc); converted=False
        print('Reports saved locally:',out.resolve())
        print('SVG and PNG dashboards generated.' if converted else 'PNG generation failed; SVG and text reports retained.')
        if result.stderr or 'SECTION PARTIAL:' in result.stdout: print('Warning: collector reported incomplete checks; review Full-Audit.txt.')
        return 0 if converted else 1
    except (OSError,ValueError,subprocess.SubprocessError) as exc:
        print('EIIT failed:',exc); return 1


if __name__=='__main__':
    raise SystemExit(main())
EIIT_EMBEDDED_RENDERER_END
cat > "$work/standalone/tests/test_standalone.py" <<'EIIT_EMBEDDED_TESTS_END'
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET
import struct

spec=importlib.util.spec_from_file_location('eiit',Path(__file__).resolve().parents[1]/'eiit-standalone.py')
ei=importlib.util.module_from_spec(spec); spec.loader.exec_module(ei)
RAW='''PROXMOX HARDWARE INTELLIGENCE | v1.3
Hostname : synthetic-node
Product model : Test & <model>
Model name : Synthetic CPU
Installed physical RAM : 32 GiB
RAM utilization : 42%
Combined observed CPU package power : 5 W
sda disk 500G Example SSD
pve-manager/9.0.0/test
09 | STORAGE HEALTH & RELIABILITY [DASHBOARD 07]
SMART passed : 1
EIIT_DISK | sda | Passed | 30 C | N/A | 10 h | N/A | 0 | N/A
10 | PROXMOX CLUSTER & QUORUM [DASHBOARD 08]
Cluster quorate : Yes
EIIT_NODE | synthetic-node | online | 5% | 42% | 12 h
11 | SECURITY POSTURE ASSESSMENT [DASHBOARD 09]
SSH root login : yes
CPU vulnerable reports : 0
AUDIT COMPLETE | NO CONFIGURATION CHANGES
'''
class Tests(unittest.TestCase):
    def test_markers(self):
        self.assertTrue(ei.valid(RAW)); self.assertFalse(ei.valid(RAW.replace(ei.END,'')))
    def test_fields_and_rows(self):
        self.assertEqual(ei.field(RAW,'RAM utilization'),'42%')
        self.assertEqual(ei.field(RAW,'missing'),'Unavailable')
        self.assertEqual(len(ei.rows(RAW,'EIIT_DISK',8)),1)
        self.assertEqual(ei.rows('EIIT_DISK | bad','EIIT_DISK',8),[])
    def test_reports(self):
        with tempfile.TemporaryDirectory() as d:
            out=Path(d); ei.reports(RAW,out)
            self.assertEqual(len(list(out.glob('*.txt'))),6)
            self.assertIn('SMART passed : 1',(out/'Storage-Report.txt').read_text())
            self.assertNotIn('Cluster quorate',(out/'Storage-Report.txt').read_text())
            self.assertIn('Cluster quorate : Yes',(out/'Cluster-Report.txt').read_text())
            self.assertIn('CPU vulnerable reports : 0',(out/'Security-Report.txt').read_text())
            self.assertIn('~500.0 GiB raw',(out/'Device-Summary.txt').read_text())
            self.assertIn('Not measured',(out/'Energy-Summary.txt').read_text())
            svg=ET.parse(out/'Hardware-Dashboard.svg').getroot()
            self.assertEqual((svg.attrib['width'],svg.attrib['height']),('3200','1900'))
            self.assertIn('Test & <model>', ''.join(svg.itertext()))
            if ei.png(out):
                data=(out/'Hardware-Dashboard.png').read_bytes()
                self.assertEqual(data[:8],b'\x89PNG\r\n\x1a\n')
                self.assertEqual(struct.unpack('>II',data[16:24]),(3200,1900))
    def test_missing_sections(self):
        with tempfile.TemporaryDirectory() as d:
            out=Path(d); ei.reports(ei.START+'\n'+ei.END,out)
            self.assertIn('Section unavailable',(out/'Security-Report.txt').read_text())
    def test_incomplete_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            out=Path(d)
            with self.assertRaises(ValueError): ei.reports(RAW.replace(ei.END,''),out)
            self.assertEqual(list(out.iterdir()),[])
    def test_no_renderer(self):
        import sys
        import zlib
        with tempfile.TemporaryDirectory() as d:
            out=Path(d); ei.reports(RAW,out)
            with patch.object(ei,'native_cairo_png',side_effect=OSError('simulated missing Cairo')),patch.object(ei.shutil,'which',return_value=None),patch.dict(sys.modules,{'cairosvg':None}):
                self.assertTrue(ei.png(out))
            data=(out/'Hardware-Dashboard.png').read_bytes()
            self.assertEqual(data[:8],b'\x89PNG\r\n\x1a\n')
            self.assertEqual(struct.unpack('>II',data[16:24]),(3200,1900))
            pos=8; payload=[]
            while pos<len(data):
                n=struct.unpack('>I',data[pos:pos+4])[0]
                tag=data[pos+4:pos+8]; chunk=data[pos+8:pos+8+n]
                self.assertEqual(zlib.crc32(tag+chunk)&0xffffffff,struct.unpack('>I',data[pos+8+n:pos+12+n])[0])
                if tag==b'IDAT': payload.append(chunk)
                pos+=12+n
            pixels=zlib.decompress(b''.join(payload))
            self.assertEqual(len(pixels),1900*(1+3200*3))
            self.assertEqual(pixels[1:4],bytes.fromhex('38BDF8'))
            self.assertIn(bytes.fromhex('182333'),pixels)
            self.assertIn(bytes.fromhex('E2E8F0'),pixels)
    def test_fleet_style(self):
        with tempfile.TemporaryDirectory() as d:
            out=Path(d); ei.reports(RAW,out)
            svg=ET.parse(out/'Hardware-Dashboard.svg').getroot()
            texts={e.text:e.attrib for e in svg if e.tag.endswith('}text')}
            for name in ('05 / POWER & ENERGY INTELLIGENCE','CPU PACKAGE POWER','PLATFORM POWER (PSYS)','WHOLE-PC POWER SCENARIO','PROJECTED MONTHLY ENERGY','PROJECTED MONTHLY COST (USD)','07 / STORAGE HEALTH & RELIABILITY','08 / PROXMOX CLUSTER & QUORUM'):
                self.assertIn(name,texts)
            self.assertEqual(texts['7.20 - 18.00 kWh']['fill'],'#FBBF24')
            self.assertEqual(texts['$1.08 - $2.70']['fill'],'#FBBF24')
            self.assertEqual(texts['5 W']['fill'],'#4ADE80')
            self.assertEqual(texts['Passed']['fill'],'#4ADE80')
            self.assertEqual(texts['5 W']['font-weight'],'bold')
            self.assertIn('Segoe UI',texts['5 W']['font-family'])
            self.assertEqual(texts['05 / POWER & ENERGY INTELLIGENCE']['x'],'1112')
            self.assertEqual(texts['05 / POWER & ENERGY INTELLIGENCE']['y'],'654')
    def test_native_cairo(self):
        import ctypes.util
        if not ctypes.util.find_library('cairo'):
            self.skipTest('Native Cairo not found; smooth font validation pending')
        with tempfile.TemporaryDirectory() as d:
            out=Path(d); ei.reports(RAW,out)
            target=out/'Hardware-Dashboard.png'
            ei.native_cairo_png(out/'Hardware-Dashboard.svg',target)
            data=target.read_bytes()
            self.assertEqual(data[:8],b'\x89PNG\r\n\x1a\n')
            self.assertEqual(struct.unpack('>II',data[16:24]),(3200,1900))
            self.assertGreater(len(data),10000)
if __name__=='__main__': unittest.main()
EIIT_EMBEDDED_TESTS_END

# Verify the original collector before running any audit or self-test.
printf '%s  %s\n' 'cc4a7c0786a92dc2a56e82a9bdc94bbb41015e5f8a245660a2326849c992d7b8' "$work/proxmox-hardware-audit-v1.3.sh" | sha256sum --check --status || { echo 'Embedded collector checksum mismatch.' >&2; exit 1; }
if [[ $# -eq 1 && $1 == --self-test ]]; then
    bash -n "$work/proxmox-hardware-audit-v1.3.sh"
    python3 -B "$work/standalone/tests/test_standalone.py" -v
else
    python3 -B "$work/standalone/eiit-standalone.py" "$@"
fi
