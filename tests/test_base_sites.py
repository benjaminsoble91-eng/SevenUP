import json
import re
import unittest
from pathlib import Path

from iphone7_port import kernel_base
from iphone7_port.core import Project

ROOT = Path(__file__).resolve().parents[1]


class BaseSiteMapTests(unittest.TestCase):
    def test_n66ap_map_covers_every_base_constant(self):
        source = (ROOT / 'src/iphone7_port/kernel_base.py').read_text()
        used = {int(x, 16) for x in re.findall(r'A\((0xfffffff0[0-9a-f]{8})\)', source)}
        offsets = {int(x, 16) for x in re.findall(r'OFFSET\((0x[0-9a-f]+)\)', source)}
        unwrapped = re.findall(r'(?<!A\()0xfffffff0[0-9a-f]{8}', source.partition('def watchdog_usb')[2])
        self.assertEqual(unwrapped, [], 'every base-stage address must go through A()')
        sites, offs = kernel_base.load_sites(Project(ROOT, 'n66ap-20B82'))
        self.assertEqual(set(sites), used)
        self.assertEqual(set(offs), offsets)

    def test_original_kernel_uses_constants_as_written(self):
        self.assertEqual(kernel_base.load_sites(Project(ROOT)), (None, None))
        self.assertEqual(kernel_base.A(0xfffffff006c378a8), 0xfffffff006c378a8)

    def test_n66ap_base_stages_route_only_to_base_patches(self):
        stages = json.loads((ROOT / 'profiles/targets/n66ap-20B82/kernel-stages.json').read_text())['stages']
        for stage in stages:
            if 'base' in stage:
                self.assertIn(stage['base'], {*kernel_base.FUNCTIONS, 'I'})
        held = {s['id']: s['ported'] for s in stages}
        self.assertFalse(held['NB7'], 'stage I equivalent stays held until the user decides')


if __name__ == '__main__':
    unittest.main()
