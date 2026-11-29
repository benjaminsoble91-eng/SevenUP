"""NT1: N66 (iPhone 6s Plus) D2255 PMU into the A9 iPad 16.1 D2365 allocations.

The generic PMU transplant (kernel_pmu, the same engine as DS2) with N66 values.
Bindings and every address here are derived and proven by
tools/derive_d2255_bindings.py (see PORTING_NOTES.md, NT1). The donor is the
pristine N66 15.8.8 kernel. The D2255 driver bytes are Apple's own for this board.
SAFETY: this is the PMU. A built kernel is not a tested one; follow the NT1 boot
checklist in PORTING_NOTES.md before running it on the phone.
"""

from . import kernel_pmu

OLD = 'com.apple.driver.AppleD2365PMU'
NAME = 'com.apple.driver.AppleD2255PMU'

CONFIG = {
    'slot': OLD,
    'donor': NAME,
    'private_bindings': 68,
    'callback': (0xfffffff005d62510, 0xfffffff005f905a0),
    'private_vtables': [0xfffffff006d21ba0, 0xfffffff006f8b2d0, 0xfffffff006d1afa8],
    'removed_relocations': 943,
    'added_relocations': 906,
    'adrp_profile': {'aligned-page': 9, 'destructive-ADD': 507, 'destructive-LDR': 192, 'page-value-veneer': 9},
    'start_log': (b'AppleD2255PMU::start: %s _pmuIICNub: %p built 21:25:38 Mar  6 2026\n\0',
                  b'\x1b[36mNT1 D2255 provider=%s I2C=%p\x1b[0m\n\0'),
    'start_log_call': 0xfffffff00692fd98,
    'marker': (b'\x1b[31mH1:%.128s\x1b[0m\n\0', b'\x1b[36mN1:%.128s\x1b[0m\n\0'),
    'slide_offsets': 348841,
    'kext_count': 221,
}


def apply(source, donor, profile, work):
    return kernel_pmu.apply(source, donor, profile, work, CONFIG)
