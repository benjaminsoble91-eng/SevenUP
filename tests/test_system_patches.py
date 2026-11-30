"""backboardd proximity patch: the pure byte patch (no phone, no real binary)."""

import hashlib
import struct
import unittest

from iphone7_port.core import PortError
from iphone7_port.system_patches import NOP, PATCHES, patch_bytes


def fake_binary():
    data = bytearray(0x50000)
    struct.pack_into('<I', data, 0x436c4, 0xb40007a0)
    struct.pack_into('<I', data, 0x436d4, 0x54000721)
    return bytes(data)


class PatchBytesTests(unittest.TestCase):
    def spec(self, data):
        return {**PATCHES['backboardd-proximity'], 'original_sha256': hashlib.sha256(data).hexdigest()}

    def test_nops_exactly_the_two_branches(self):
        data = fake_binary()
        out = patch_bytes(data, self.spec(data))
        self.assertEqual(struct.unpack_from('<I', out, 0x436c4)[0], NOP)
        self.assertEqual(struct.unpack_from('<I', out, 0x436d4)[0], NOP)
        self.assertEqual(sum(1 for a, b in zip(data, out) if a != b), 8)

    def test_refuses_another_build(self):
        data = fake_binary()
        with self.assertRaises(PortError):
            patch_bytes(data, PATCHES['backboardd-proximity'])     # real hash, fake bytes

    def test_refuses_unexpected_instruction(self):
        data = bytearray(fake_binary())
        struct.pack_into('<I', data, 0x436d4, 0x12345678)
        with self.assertRaises(PortError):
            patch_bytes(bytes(data), self.spec(bytes(data)))

    def test_pinned_original_and_edits(self):
        spec = PATCHES['backboardd-proximity']
        self.assertEqual(spec['original_sha256'][:16], '636a605a903541a0')
        self.assertEqual([e[0] for e in spec['edits']], [0x436c4, 0x436d4])


class WiFiBootArgTests(unittest.TestCase):
    def test_full_system_skips_wifi_image_verification(self):
        import json
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        for target in ('n66ap-20B82', 'n66map-20B82'):
            args = json.loads((root / f'profiles/targets/{target}/target.json').read_text())['system_boot_args'].split()
            self.assertIn('ioimageloader.debug.csr-access=1', args)
            self.assertNotIn('wlan.factory=1', args)
