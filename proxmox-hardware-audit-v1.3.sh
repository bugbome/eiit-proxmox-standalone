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
