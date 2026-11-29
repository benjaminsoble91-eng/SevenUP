# SevenUP-17: porting notes (iOS 17 on iPhone 7 Global)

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
