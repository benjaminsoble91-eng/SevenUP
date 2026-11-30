"""Research: derive base-stage sites for a newer A9 iPad kernel by chaining through a verified A9 site map.
The A10 reference kernel is not needed: each reference VA in PREV.json (reference -> A9 old) is re-found from the
A9 old kernel in the A9 new kernel with exactly derive_base_sites' rules (unique masked match, same bytes; exports
by symbol; the OTG interrupt stub by GOT; strings by content; the resolver by BL -> stub -> GOT plus its code).
Keys stay the A10 reference VAs, so kernel_base applies the result unchanged.
usage: PYTHONPATH=src:tools python3 tools/derive_base_sites_chained.py OLD.raw NEW.raw PREV.json OUT.json"""
import json
import struct
import sys

import derive_base_sites as D
from iphone7_port.kc import KC
from iphone7_port.kernel_base import symbols
from port_sites import find_site


def main():
    old, new = KC(sys.argv[1]), KC(sys.argv[2]); prev = json.load(open(sys.argv[3]))
    m = {int(a, 16): int(b, 16) for a, b in prev['sites'].items()}
    site = {}
    for kext, ref in D.CODE:
        status, where, detail = find_site(old, new, kext, m[ref])
        if status != 'FOUND' or detail != 'same instruction bytes':
            D.fail(f'{kext} {ref:#x} (old {m[ref]:#x}): {status} {detail}')
        site[ref] = where
    os_, ns = symbols(old), symbols(new)
    for ref, name in D.EXPORTS.items():
        if os_.get(name) != m[ref]:
            D.fail(f'old {name} is not the mapped {m[ref]:#x}')
        site[ref] = ns[name]
    interrupts = ns['_ml_get_interrupts_enabled']
    otg = [s for s in new.ksegments('com.apple.driver.AppleSynopsysOTGDevice') if s['name'] == '__TEXT_EXEC'][0]
    stubs = [pc for pc in range(otg['addr'], otg['addr'] + otg['size'] - 8, 4)
             if (g := D.stub_got(new, pc)) and struct.unpack('<Q', new.read(g, 8))[0] == interrupts]
    if len(stubs) != 1:
        D.fail(f'{len(stubs)} interrupt-state stubs')
    site[D.INTERRUPT_STUB] = stubs[0]
    for ref, needle in D.STRINGS.items():
        if old.read(m[ref], len(needle)) != needle:
            D.fail(f'old string at {m[ref]:#x}')
        site[ref] = D.string_va(new, needle)
    got = D.stub_got(new, D.bl_target(new, site[D.BUTTON_PC]))
    if got is None or D.stub_got(old, D.bl_target(old, m[D.BUTTON_PC])) != m[D.RESOLVER_GOT]:
        D.fail('button resolver stub')
    resolver = struct.unpack('<Q', new.read(got, 8))[0]
    owner = prev['resolver'].split()[0]
    status, where, detail = find_site(old, new, owner, m[D.RESOLVER], before=0, after=24)
    if status != 'FOUND' or where != resolver:
        D.fail(f'resolver body: {status} {where} vs GOT {resolver:#x}')
    site[D.RESOLVER_GOT], site[D.RESOLVER] = got, resolver
    require_same = set(m) == set(site)
    if not require_same:
        D.fail(f'constant sets differ: {sorted(set(m) ^ set(site))}')
    report = {'schema': 1, 'reference_kernel': prev['reference_kernel'],
              'kernel': 'derived by tools/derive_base_sites_chained.py from the A9 16.1 map; see PORTING_NOTES.md',
              'sites': {hex(a): hex(b) for a, b in sorted(site.items())},
              'offsets': {hex(D.BUTTON_FILE_OFFSET): hex(new.offset(site[D.BUTTON_PC]))},
              'resolver': f'{owner} function at reference {D.RESOLVER:#x} ({detail}, chained)'}
    open(sys.argv[4], 'w').write(json.dumps(report, indent=2) + '\n')
    print(f'{len(site)} constants derived (chained); AppleFirmwareUpdate file offset {new.offset(site[0xfffffff005b0f9b4]):#x}')


if __name__ == '__main__':
    main()
