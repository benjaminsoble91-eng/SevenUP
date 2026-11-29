"""n66 capture (SEP/IM4M) runs from the stock-15.8.8 SSHRD, not the D10 15.6 bootstrap path."""

import io
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import Mock, patch

from iphone7_port.core import PortError, Project
from iphone7_port.device import collect

ROOT = Path(__file__).resolve().parents[1]
IDENTITY = {'ECID': '0xabc', 'CPID': '0x8000', 'MODEL': 'n66ap', 'PRODUCT': 'iPhone8,2', 'MODE': 'DFU'}


class CaptureN66Tests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        base = Path(self.temp.name)
        p = Project(ROOT, 'n66ap-20B82')
        p.work, p.output = base / 'work', base / 'output'
        p.work.mkdir(); p.output.mkdir()
        p.record('device', {'identity': IDENTITY})
        p.record('boot-stock-sshrd', {'ecid': IDENTITY['ECID'], 'ssh_verified': True})
        self.p = p
        self._out = redirect_stdout(io.StringIO()); self._out.__enter__()

    def tearDown(self):
        self._out.__exit__(None, None, None)
        self.temp.cleanup()

    def run_collect(self, sw_vers, *, extra_runs=()):
        """Drive collect() far enough to exercise the stage/version/confirm gates, then stop at select_sep."""
        with patch('iphone7_port.device.require_confirmed') as req_conf, \
             patch('iphone7_port.device.confirm_action') as conf, \
             patch('iphone7_port.device.read_stock_version',
                   return_value={'ProductBuildVersion': '19H422', 'ProductVersion': '15.8.8'}), \
             patch('iphone7_port.device.select_sep', side_effect=PortError('stop before SEP transfer')) as sel, \
             patch('iphone7_port.device.SSH') as constructor:
            ssh = constructor.return_value
            ssh.run.side_effect = [sw_vers, '', '/dev/disk0s1s6 on /mnt6 (apfs, local)\n',
                                   'A' * 96 + '\n',
                                   '/mnt6/' + 'A' * 96 + '/usr/standalone/firmware/sep-firmware.img4\n', *extra_runs]
            with self.assertRaises(PortError):
                collect(self.p)
            return req_conf, conf, sel, ssh

    def test_stock_sshrd_path_uses_typed_token_not_the_install_attestation(self):
        req_conf, conf, sel, ssh = self.run_collect('15.8.8\n')
        req_conf.assert_not_called()                      # no 24 h install attestation on the research path
        conf.assert_called_once()
        self.assertEqual(conf.call_args[0][1], 'CAPTURE STOCK SEP')
        sel.assert_called_once()                          # got past stage + version + mount gates
        # mount_filesystems ran once; the separate MOUNT FILESYSTEMS prompt is not used on this path.
        self.assertTrue(any('mount_filesystems' in str(c.args[0]) for c in ssh.run.call_args_list))

    def test_any_15x_restore_ramdisk_string_is_accepted(self):
        # The exact ramdisk sw_vers is not pinned; a 15.x base string must still pass the relaxed guard.
        _, _, sel, _ = self.run_collect('15.7\n')
        sel.assert_called_once()

    def test_full_ios_target_version_is_refused(self):
        with patch('iphone7_port.device.require_confirmed'), patch('iphone7_port.device.confirm_action'), \
             patch('iphone7_port.device.SSH') as constructor:
            ssh = constructor.return_value
            ssh.run.side_effect = ['16.1\n']              # the port target version == full iOS
            with self.assertRaisesRegex(PortError, 'full-iOS'):
                collect(self.p)
            # refused at the version gate, before any mount
            self.assertFalse(any('mount_filesystems' in str(c.args[0]) for c in ssh.run.call_args_list))


if __name__ == '__main__':
    unittest.main()
