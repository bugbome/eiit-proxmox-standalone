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
    def fields(*keys): return [(k,f(k)) for k in keys]
    panels = [
        ('PROCESSOR & MEMORY', fields('Model name','Visible physical cores','CPU(s)','CPU min MHz','CPU max MHz','Installed physical RAM','RAM used (total-available)','RAM available','Occupied slots identified','Memory slots reported')+[('RAM type',match(raw,r'^[ \t]+Type:[ \t]*([^\r\n]+)')),('Configured speed',match(raw,r'^[ \t]+Configured Memory Speed:[ \t]*([^\r\n]+)'))]),
        ('NETWORK & CONNECTIVITY', [('Management (vmbr0)',match(raw,r'^vmbr0\s+\S+\s+([0-9.]+/\d+)')),('Gateway (vmbr0)',match(raw,r'^default via\s+(\S+)\s+dev\s+vmbr0\b')),('DNS resolver',match(raw,r'^nameserver\s+(\S+)')),('Tailscale address',match(raw,r'^tailscale0\s+\S+\s+([0-9.]+/\d+)'))]+fields('Permanent hardware MAC','Link speed','Duplex (kernel)','MTU (bytes)','Backend state','Reported health warnings')),
        ('STORAGE & FIRMWARE', [('Physical disks',str(len(disk_lines)) if disk_lines else UNKNOWN),('Root filesystem used',root)]+fields('Motherboard','BIOS version')+[(f'Disk {i+1}',d) for i,d in enumerate(disk_lines[:3])]),
        ('SYSTEM HEALTH & NOTES', [('Failed services',match(raw,r'^(\d+) loaded units listed\.')),('Proxmox VE',pve)]+fields('Kernel','Report time')+[('Running containers','See full inventory'),('Scope','Snapshot, not complete diagnosis'),('Missing telemetry','Not proof of good health')]),
        ('POWER & ENERGY INTELLIGENCE',energy+[('Basis','Illustrative; external meter needed'),('Note','CPU/platform domains may overlap')]),
        ('DEVICE & OPERATING SYSTEM',device[1:]+[('PCI GPU',g) for g in gpu[:2]]),
        ('STORAGE HEALTH & RELIABILITY',fields('SMART disks detected','SMART passed','SMART review','SMART unknown')+[(r[0],' | '.join(r[1:])) for r in rows(raw,'EIIT_DISK',8)[:4]]+[(r[0]+'/'+r[1],' | '.join(r[2:])) for r in rows(raw,'EIIT_POOL',5)[:2]]+[('Storage inventory',str(len(rows(raw,'EIIT_STORAGE',3)))+' cached rows'),('SMART','Passed does not guarantee reliability')]),
        ('PROXMOX CLUSTER & QUORUM',fields('Cluster mode','Cluster name','Cluster quorate','Cluster member count','Cluster total votes','Cluster expected votes','Cluster quorum threshold','Service corosync','Service pve-cluster')+[(r[0],' | '.join(r[1:])) for r in rows(raw,'EIIT_NODE',5)[:6]]+[('Note','Cached metrics may be stale')]),
        ('SECURITY POSTURE ASSESSMENT',fields('SSH root login','SSH password authentication','SSH public key authentication','Firewall datacenter enabled','Firewall node enabled','Service pve-firewall','Service proxmox-firewall','Service fail2ban','Cached upgradable packages','Newest APT package index UTC','CPU vulnerable reports','CPU vulnerability entries','Secure Boot','TPM device observed','Reboot-required marker','Local PVE certificate expiry')+[('Scope','Cached updates; no compliance verdict')]),
    ]
    metrics = [('CPU BUSY',f('CPU busy (excludes I/O wait)')),('RAM UTILIZATION',f('RAM utilization')),('CPU PACKAGE TEMP',match(raw,r'^coretemp\s+Package id 0\s+([^\r\n]+)')),('CPU PACKAGE POWER',package)]
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="3200" height="1900" viewBox="0 0 3200 1900">']
    def rect(x,y,w,h,c): svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="{c}"/>')
    def text(x,y,value,size=23,color='#E2E8F0',limit=64):
        value = ''.join(c if c.isprintable() else ' ' for c in str(value))
        if len(value)>limit: value=value[:limit-1]+'…'
        svg.append(f'<text x="{x}" y="{y}" font-family="DejaVu Sans Mono, monospace" font-size="{size}" fill="{color}">{html.escape(value)}</text>')
    rect(0,0,3200,1900,'#0B1220'); rect(0,0,3200,8,'#38BDF8')
    text(40,50,'PROXMOX | INFRASTRUCTURE INTELLIGENCE',28,'#7DD3FC')
    text(40,99,f('Hostname').upper()+' / '+f('Product model'),35,limit=125)
    text(1720,48,f('Report time')+' | PVE '+pve,20,limit=110)
    for i,(k,v) in enumerate(metrics):
        x=40+786*i; rect(x,120,762,100,'#182333'); text(x+20,155,k,23,'#7DD3FC'); text(x+20,201,v,32,limit=36)
    for i,(name,data) in enumerate(panels):
        x=40+(i%3)*1048; y=250+(i//3)*525
        rect(x,y,1024,500,'#182333'); text(x+20,y+40,f'{i+1:02d} / '+name,27,'#7DD3FC',56)
        for j,(k,v) in enumerate(data[:18]):
            yy=y+70+j*23; text(x+20,yy,k,18,'#94A3B8',33); text(x+408,yy,v,18,limit=54)
    text(40,1840,'PRIVATE INFRASTRUCTURE DATA | Review before sharing | Full values and additional rows in six TXT reports.',23,'#FBBF24',180)
    text(40,1875,'Standalone preview | Collector v1.3 | Missing values are not fabricated. No automatic upload.',22,'#94A3B8',180)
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


def png(out):
    src=out/'Hardware-Dashboard.svg'; target=out/'Hardware-Dashboard.png'
    # Prefer the same system-font appearance when an optional renderer exists.
    # A clean host still produces a PNG using the built-in renderer.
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
