# SevenUP fork: porting notes

## Current focus: iPhone 6s Plus → iOS 16.1 (iPhone 7 dropped)

The development iPhone 7 has hardware problems, so the iPhone 7 work (16.1
baseline, the 21A329 iOS 17 research target) is kept but paused. The active
device is an **iPhone 6s Plus, A1634 (iPhone8,2)**.

**Why iOS 16 is the ceiling.** The donor has to be an iPad with the same chip.
The A9 iPad 5 (iPad6,11) got iPadOS 16 and stopped, so no A9 system newer than
16 exists.

**Donor firmware.** The iPad 5's iPadOS 16.1 (20B82) is the *same IPSW file* the
iPhone 7 port already pins: `iPad_64bit_TouchID_ASTC_16.1_20B82_Restore.ipsw`
covers iPad 5 (J71sAP / J71tAP) and iPad 6.

**A9 has two chip makers, so there are two targets.** The board, CPID and the
matching iPad 5 variant all have to agree:

| Target | Phone board | CPID | iPad 5 donor board |
| --- | --- | --- | --- |
| `n66ap-20B82` | N66AP (Samsung S8000) | 0x8000 | J71sAP |
| `n66map-20B82` | N66mAP (TSMC S8003) | 0x8003 | J71tAP |

To find out which one you have: `ideviceinfo -k HardwareModel`.

**Firmware.** The phone's stock and bootstrap firmware is iPhone8,2 iOS 15.8.8
(19H422), `iPhone_5.5_15.8.8_19H422_Restore.ipsw`, pinned with MD5/SHA1/SHA256
from ipsw.me. It's still signed. The iPhone 8 16.1 donor stays for phone-only
userland pieces.

**What's different from the iPhone 7**
- The Home button is mechanical, like the iPad 5's, so the iPhone 7's
  Home-button problem most likely doesn't exist here.
- RAM matches: both have 2GB.
- None of the 28 iPhone 7 kernel stages apply. The A9 needs its own recipe. Start
  from `survey`, which compares the 6s Plus 15.8.8 kernel to the iPad 5 16.1
  kernel and lists the **phone-only kexts** (transplant candidates) and the
  **iPad-only kexts** (possible slots).
- No bundled bootstrap ticket exists for CPID 0x8000/0x8003. Run `capture` on
  the phone first so its own IM4M is used.
- `stock-resources.json` (the D10 hardware-file list) doesn't apply. The 6s Plus
  needs its own N66 list (multitouch, audio tunings, camera, wireless), built
  from the 15.8.8 IPSW plus a capture.
- Engine role names are inherited: `iphone7_bootstrap` / `iphone7_restore` mean
  "this phone's own stock firmware" on the n66 targets.

**6s Plus roadmap**
1. `ideviceinfo -k HardwareModel` to pick the target.
2. Fresh restore to 15.8.8, activate, no passcode. This wipes the phone's current
   setup, so back up anything wanted first.
3. `./run.sh --target <n66…>-20B82 prepare`, then `survey`. Record the driver diff
   here.
4. Design `kernel-stages.json`: base patches first, then one transplant stage per
   needed phone-only driver (PMU, display, touch, audio, Touch ID, battery,
   baseband-related, …).
5. Build the N66 stock-resources list, then capture.
6. First milestone: the 16.1 SSHRD boots on the 6s Plus with SSH.

### Survey: n66ap-20B82 (2026-11-29)

The phone is **N66AP** (Samsung S8000, CPID 0x8000), so the target is `n66ap-20B82`.

| Kernel | Format | XNU | Kexts |
| --- | --- | --- | --- |
| iPad 5 16.1 (`kernelcache.release.ipad6f`) | legacy prelinked | xnu-8792.42.7, RELEASE_ARM64_S8000 | 221 |
| 6s Plus 15.8.8 (`kernelcache.release.n66`) | legacy prelinked | xnu-8020.241.44, RELEASE_ARM64_S8000 | 219 |
| iPhone 8 16.1 | legacy prelinked | xnu-8792.42.7, RELEASE_ARM64_T8015 | 241 |

All three are legacy prelinked, so the existing `kc.KC` and transplant engine can read
them with no fileset reader. The iPad kernel is built for the same S8000 die.
The donor gap is 15 → 16, the same kind of jump as the iPhone 7 port (15.6 → 16.1).

Driver diff: 15 phone-only, 17 iPad-only, 204 shared. SEP, Touch ID and the
mechanical Home button are not in the diff (they're shared).

| Hardware | Phone-only kexts (6s Plus) | Likely iPad slot(s) |
| --- | --- | --- |
| PMU (safety-critical) | AppleD2255PMU | AppleD2365PMU (same move as DS2) |
| Charger / battery (safety-critical) | AppleSN2400Charger, AppleC26Charger | (BT1 already moved SN2400 for the iPhone 7) |
| Display | ApplePinotLCD, AppleChestnutDisplayPMU | AppleDPDisplay, AppleANXDPTX, IODisplayPortFamily |
| Touch | AppleMultitouchSPIN66 | AppleMultitouchSPIC1F15 |
| Audio | AppleCS42L71Audio (codec, done for iPhone 7 as MC1), AppleCS35L19Amp (speaker), IOBorealisOwl | AppleCS42L81Audio, AppleOrion |
| Wi-Fi | AppleBCMWLANFirmware.Hashstore | BCMWLANFirmware4355.Hashstore (the iPad 5 has a different Wi-Fi chip) |
| Cellular | AppleBasebandN71, AppleBasebandPCI, AppleBasebandPCIMAVControl, AppleBasebandPCIMAVPDP, ProvInfoIOKit | AppleBasebandN61, usb.hsic.cellular |

The other iPad-only kexts can become slots if nothing needs them: AppleALSColorSensor,
AppleEmbeddedBluetoothMultitouch, usb.serial, usb.cdc.acm, driverkit.serial, IONetworkFamily (check
for dependents first), kec.Compression.

### n66ap kernel recipe draft (2026-11-29)

Tools (read-only): `tools/slot_fit.py` (does each donor segment fit the slot segment,
does anything depend on the slot) and `tools/dt_match.py` (which drivers match nodes in
the N66 DeviceTree). Raw kernels and the DT are in `work/targets/n66ap-20B82/research/`.

**The real gap.** These N66 DeviceTree nodes match no driver in the iPad 5 kernel:
`i2c0/pmu` (D2255), `i2c0/display-pmu` (Chestnut), `mipi-dsim/lcd` (Pinot),
`i2c1/tigris` (SN2400), `spi1/audio-codec` (CS42L71), `i2c1/audio-speaker` and
`i2c1/audio-actuator` (CS35L19: speaker and Taptic), and `baseband-pcie`. Touch
only matches the generic SPU, and the iPad's BasebandN61 would bind to the phone's
`/device-tree/baseband`.

**Not needed:** IOBorealisOwl has no N66 node. Wi-Fi is a BCM4350, which the iPad's
generic `AppleBCMWLANBusInterfacePCIe` matches, so the 4350 firmware is a rootfs task.
C26Charger is the Lightning accessory protocol, not a charger IC.

**Touch is codeless.** AppleMultitouchSPIN66 has no executable. It's only the
`C1,N66,2` personality for the shared AppleMultitouchSPI, so it's a prelink XML edit.

**Slots.** None of the chosen slots match an N66 node or have dependents. The PMU fits
D2365 with zero bytes to spare in `__DATA` (1160/1160).

| Stage | Donor (source) | Slot |
| --- | --- | --- |
| NB1–NB4 | base: no-PMU watchdog/USB, USB logging, rootful, **firmware updater block** | in place |
| NT1 ⚠️ | D2255PMU (15.8.8) | D2365PMU |
| NT2 | ChestnutDisplayPMU (iPhone 8 16.1, the CH1 donor) | BasebandN61 (also stops the wrong baseband bind) |
| NT3 | PinotLCD (iPhone 8 16.1) | usb.cdc.acm |
| NT4 | MultitouchSPIN66 personality | XML only |
| NT5 ⚠️ | SN2400Charger (15.8.8) | Orion |
| NT6 | CS42L71Audio (15.8.8) | DPDisplay |
| NT7 | CS35L19Amp (15.8.8) | CS42L81Audio |

Deferred: cellular (N71; BasebandPCI fits no slot and needs an appended allocation
like CH1), C26Charger, ProvInfoIOKit. AppleANXDPTX (the largest slot) and
ALSColorSensor are still free.

Every stage is `ported: false` with a new id, so `kernel-build` refuses all of them,
even with `--attempt-unported`. That was tested. `survey` now classifies the drafted
recipe: all 7 transplants are PORTABLE. KPlooshFinder runs cleanly on the A9 iPad kernel
(the research input hash is recorded, unpinned). `n66map-20B82` (TSMC) needs its own
pass against its own iPad kernel.

---

# iPhone 7 notes (paused): iOS 17 on iPhone 7 Global

The lab notebook for the `sevenup-17` branch. Every change, boot attempt,
panic and next idea goes here, newest entries at the bottom of the log.

## How SevenUP gets iOS 16.1 onto an iPhone 7

SevenUP doesn't patch an iPhone 7 IPSW. It boots the **iPad 6 (iPad7,5 / J71b)
iPadOS 16.1 system** on the phone. The iPad 6 uses the same A10 (T8010) chip.
The iPhone-only hardware comes from other kernels:

| Piece | Source |
| --- | --- |
| iBSS / iBEC / DeviceTree | iPhone 7 15.6 (D10), so the boot chain matches the real board |
| SEP firmware + IM4M ticket | Captured from the user's own activated 15.8.8 install |
| Kernel base | iPad 16.1 kernel after KPlooshFinder |
| iPhone drivers | Transplanted kext by kext from the iPhone 7 15.6 kernel and the iPhone 8 16.1 kernel |
| Root filesystem + Cryptexes | iPad 16.1, plus 667 compatibility files rebuilt from IPSWs and captured stock resources |

### The kernel: 28 stages, 10 driver transplants

A transplant puts a donor driver into the space of an iPad kext the phone
doesn't need (the "slot"). Then it rebinds the driver's symbols, vtables,
class sizes and typed allocations to the iPad kernel's ABI.

| Stage | Donor driver | From | Slot replaced in iPad kernel |
| --- | --- | --- | --- |
| CH1 | AppleChestnutDisplayPMU | iPhone 8 16.1 | (appended) |
| DS2 | AppleD2333PMU (iPhone 7 PMU) | iPhone 7 15.6 | AppleD2365PMU |
| AU3 | AppleCS35L26Amp | iPhone 8 16.1 | AppleOrion |
| AU4 | AppleVirtualMCA | iPhone 7 15.6 | AppleDPDisplay |
| AU6 | AppleAD81006 | iPhone 8 16.1 | AppleCS42L83Audio |
| MG1 | AppleMaggieARCAudio | iPhone 7 15.6 | IOgPTPPlugin |
| BT1 | AppleSN2400Charger (battery) | iPhone 7 15.6 | AppleUSBCardReader |
| MC1 | AppleCS42L71Audio (codec/mic) | iPhone 7 15.6 | AppleANXDPTX |
| HU9-HU12 | AppleHIDTransportUART (Home button) | iPhone 7 15.6 | IODisplayPortFamily |
| HC1, HC3 | AppleHomerDriver | iPhone 7 15.6 | AppleALSColorSensor |

The other stages are in-place patches: D-O (watchdog, USB logging, rootful
mounts, firmware update, buttons), CH2, AG1, AU5, AK1/AK2 (legacy SEP request
compatibility), MC1D/MC2D (panic capture).

### Why iOS 17 isn't "change the version number"

Everything is pinned to one exact iPad 16.1 kernel:

- each of the 28 stages checks a full SHA256 of its input and output
- `src/` has **211** absolute kernel addresses
- the ABI profiles have about **5,000** more, mostly `microphone-abi.json`
  (2,645), `homer-uart-abi.json` (863) and `virtualmca-bindings.json` (830)
- `rootfs-recipes.json` maps 667 files for build 20B82

A different iPad kernel moves all of those addresses. The safety checks are
the good news: base patches verify the original bytes before writing
(`Unexpected original bytes at 0x...`), and transplants check bounds and
hashes. A 16.1 recipe run against a 17.0 kernel fails loudly at the first
wrong address. It doesn't quietly produce a broken kernel, and every failure
points to the next thing to port.

## Strategy for iOS 17

- **Target: iPad7,5 iPadOS 17.0 (21A329).** It's the same J71b donor family
  and the earliest 17 build, which keeps the gap from 16.1 as small as
  possible.
- **Keep the iPhone 8 16.1 donor.** The iPhone 8 never got iOS 17. Its three
  drivers (Chestnut, CS35L26, AD81006) are transplanted across a version gap
  anyway: SevenUP already moves iPhone 7 15.6 drivers into a 16.1 kernel. A
  16.1 → 17.0 jump is the same kind of move. Try an iPhone XR/XS 17.0 donor
  only if a 16.1 driver can't be bound to the 17 kernel.
- **Keep the iPhone 7 15.6 donor and boot chain**, unchanged.
- **Port one stage at a time** and boot-test before pinning its hash.

### Biggest unknown: the kernel format

`kc.KC` and the transplant engine only read **legacy prelinked**
kernelcaches (`__PRELINK_INFO` XML). The 16.1 A10 kernel is in that format.
If the iPad 17.0 kernel is an `MH_FILESET` kernelcache instead, a fileset
reader has to be written before anything else. `survey` checks this first.

## What this branch adds (tooling)

- **Targets.** `./run.sh --target 21A329 ...` or `SEVENUP_TARGET=21A329`.
  The default is still 20B82, with byte-identical behavior. Target files are
  in `profiles/targets/<build>/`.
  - Build-specific profiles **never fall back** to the 16.1 copies. A missing
    one stops with "has not been ported to 21A329".
  - Only `stock-resources.json`, `dependencies.lock.json` and
    `toolchain-reference.json` are shared.
  - State is isolated in `work/targets/<build>/` and `output/targets/<build>/`.
  - `clean --all` on a research target leaves the shared IPSWs, logs and the
    16.1 workspace alone.
- **Research mode** (`"research": true` in `target.json`). A null hash means
  "not pinned yet": the build is recorded in
  `work/targets/21A329/research-observed.json` instead of failing. Pinned
  hashes are still enforced exactly.
- **Stage gating.** Stages marked `"ported": false` refuse to run.
  `kernel-build --attempt-unported` runs the 16.1 recipe anyway to find the
  first mismatching address.
- **`survey`** (no phone). It decodes the target and donor kernels and reports
  the format, XNU version, kext count, and a verdict for every transplant:
  `PORTABLE`, `NATIVE` (the iPad 17 kernel already has the driver),
  `NEW SLOT NEEDED` (the replaced kext is gone) or `BLOCKED` (the donor is
  missing). The report is saved to `work/targets/21A329/survey.json`.
- Install, SSHRD and rootfs version checks now read the build/version from the
  target profile instead of literal `16.1` / `20B82`.
- `tests/test_targets.py`.

## Roadmap

1. **Finish the 16.1 install first.** It's the known-good baseline for every
   comparison.
2. **Pin the 17.0 IPSW.** Resolve the exact byte size and URL
   (`api.ipsw.me/v4/ipsw/iPad7,5/21A329`) into
   `profiles/targets/21A329/sources.lock.json`. MD5/SHA1/SHA256 are already
   pinned from ipsw.me.
3. `./run.sh --target 21A329 prepare` → `./run.sh --target 21A329 survey`.
   Record the results below.
4. Pin `ipad_target` hashes in `kernel-reference.json` after the first
   successful `kernel-input ipad_target`.
5. **Base stages D-O.** Find each patch site in the 17.0 kernel by pattern,
   not by address. Mark a stage `ported: true` only after review.
6. **Minimal boot milestone:** a 17.0 SSHRD with only the base stages
   (verbose boot, no PMU) → kernel reaches launchd → SSH over USB.
7. Transplants, in order of what the boot needs: DS2 (PMU) → CH1
   (display) → BT1 (battery) → HU9-HC3 (Home) → audio (AU3-AU6, MG1, MC1).
   Re-derive each ABI profile against 21A329 under
   `profiles/targets/21A329/`.
8. Rootfs: regenerate `rootfs-recipes.json` / `rootfs-reference.json` for
   21A329 and diff the 667 compatibility files against 16.1.
9. Full iOS 17 boot → Setup Assistant (no passcode) → hardware bring-up table.

## Optional extras (planned)

Every extra is off by default, backs up what it changes, and has an uninstall.
Each is tested on 16.1 first and then carried to 17.

- **Jailbreak (checkm8).** Bootrom-based like palera1n, but its own stack. palera1n's own boot chain can't boot the port,
  but the kernel already has rootful patches (stage `H_G_palera_rootful`) and
  relaxed code signing. What's missing is userland: install the rootful
  Procursus bootstrap, Sileo and ElleKit onto disk1s8. Biggest unknown: whether
  ElleKit tweak injection works on the transplanted kernel.
- **Home button fix.** Check whether presses reach the kernel (ioreg, hidutil,
  log stream). If they arrive but are ignored, the fix is in userland (the
  device config inherited from the iPad's mechanical button, or backboardd);
  if they don't arrive, it's the HU9-HC3 transplant.

## Hardware status (iOS 17)

| Feature | Status |
| --- | --- |
| Boots | not attempted |

## Log

- 2026-11-29: Forked SevenUP at `2da372c` (Intel host support merge). Read the
  full kernel chain and mapped the transplant table above. Added target
  selection, research mode, stage gating, `survey`, and the 21A329 target
  scaffold. Upstream tests: 118 pass; 3 macOS-only tool tests fail on Linux
  (same as unmodified upstream). Next: survey on the Mac mini once the 17.0
  IPSW is downloaded.
- 2026-11-29: iPhone 7 dropped (hardware fault). The active device is now the
  iPhone 6s Plus A1634. Removed iPhone 7 assumptions from the engine (device
  checks, confirmations, per-CPID bootstrap ticket, per-target stock-resources),
  added the `n66ap-20B82` / `n66map-20B82` research targets and the survey
  driver diff, and switched the app to the 6s Plus (Home + Side DFU timing).
- 2026-11-29: Mac mini. Phone is N66AP, so the target is `n66ap-20B82`. Pinned the 15.8.8
  IPSW size and URL from ipsw.me in both n66 locks. `prepare` verified all four sources.
  `survey`: all three kernels are legacy prelinked, and there are 15 phone-only kexts (table in
  "Survey: n66ap-20B82" above). Next: check slot sizes and design `kernel-stages.json`.
- 2026-11-29: Slot-fit and DeviceTree pass. Added `tools/slot_fit.py` and `tools/dt_match.py`,
  drafted the n66ap recipe (NB1–NB4 base, NT1–NT7 transplants, all unported), and made `survey`
  classify a drafted recipe. 126 tests pass on macOS. Next: port NB1–NB4 by pattern for the
  first SSHRD boot.
