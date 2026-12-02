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
