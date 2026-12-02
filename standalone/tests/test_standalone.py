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
            with patch.object(ei.shutil,'which',return_value=None),patch.dict(sys.modules,{'cairosvg':None}):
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
if __name__=='__main__': unittest.main()
