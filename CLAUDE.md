# CLAUDE.md: SevenUP fork (benjaminsoble91-eng/SevenUP, branch `sevenup-17`)

Context handoff from the planning chat. **Read `docs/STATUS.md` first** — the consolidated current state and
every open thread. Then this file, `PORTING_NOTES.md` (the chronological lab notebook) and `app/README.md`.

## What this project is

A fork of dmyslisz/SevenUP. Upstream boots iPadOS 16.1 on an iPhone 7 by
borrowing the same-chip iPad's system, then transplanting the iPhone's
hardware drivers into the iPad kernel (28 hash-pinned stages). It's tethered:
every boot is checkm8 → patched bootloaders → ported kernel.

**Active device: iPhone 6s Plus, A1634 (iPhone8,2).** The iPhone 7 was dropped
because of a hardware fault. Its work (the 20B82 baseline, the 21A329 iOS 17
target) stays in the repo, paused.

## Goals, in order

1. **iOS 16.1** on the 6s Plus, using the iPad 5 (iPad6,11) as donor. Targets:
   `n66ap-20B82` (Samsung A9, CPID 0x8000, donor J71sAP) and `n66map-20B82`
   (TSMC A9, CPID 0x8003, donor J71tAP). Pick one with
   `ideviceinfo -k HardwareModel`.
2. **iOS 16.7.16**, the last iPadOS for the iPad 5 and the newest A9 system
   that exists. Add it as a new target folder.
3. **Moonshot: iOS 17, then maybe 18.** No A9 iPadOS 17 exists, so this means
   porting A9 *chip* support (PMGR, AIC, CPU init and quirks, no PAN on A9, no
   fast/slow core split) into the iPad 6 iPadOS 17.0 kernel (21A329, already
   pinned) and later iPad 7 for 18. Run a **chip-gap check** first: diff the
   iPad 5 16.7 kernel against the iPad 6 17.0 kernel. 26+ is impossible
   (arm64e/PAC needs A12+).

Measure progress by milestones, not calendar time: 16.1 SSHRD boots with SSH →
kernel reaches launchd → SpringBoard → hardware works → 16.7.16 → chip-gap
check.

## Immediate next step

**2026-11-30 (session 6): iOS 16.1 REACHES THE HOME SCREEN on the 6s Plus.** Boot it with
`./run.sh --target n66ap-20B82 boot ios16 --panic-hold` (or the app's Boot button). What made it work, in order
(details in `docs/STATUS.md`, `docs/sep-research.md` §7 and PORTING_NOTES session 6):
1. SEP: the xART volume must be writable when the SEP loads (the "SEP hang" was an AppleSEPManager panic hidden by the
   debug boot args; `boot-stock-sshrd --panic-reboot`/`--panic-hold` make panics reboot).
2. Boot container: iOS needs a role-1 System volume in the container → `install system-role-placeholder` (empty
   `SevenUPSystem`, landed in disk1s1; newfs_apfs role letters are lowercase, `s` = System).
3. Display: backboardd crashed on the touch-integrated proximity sensor (no `Placement`) →
   `install backboardd-proximity-patch` (2 NOPs, re-signed like Apple's; `-restore` undoes it).
4. Wi-Fi: the dext's image verification rejected our firmware set → boot-arg `ioimageloader.debug.csr-access=1`.
5. Haptics (PARTIAL, paused 2026-11-30): `install virtualaudio-haptics-patch` (1-byte jump-table redirect in the iPad
   VirtualAudio HAL plug-in; installed, original kept) stops "Invalid Product Type", but there is still no vibration:
   MediaExperience only creates its vibrator if a HAL device `VirtualAudioDevice_Actuator` exists, and the iPad build
   of VirtualAudio never creates it. Planned next: try the iPhone 8 16.1 VirtualAudio (inputs/ipsw/iPhone_4.7_P3_16.1)
   with the same entry-104 redirect. Full trace in PORTING_NOTES ("Haptics, part 2").
6. Apple's removable apps (Tips, Stocks, Calendar…): `install all` now stages the 16.1 builds on Data so the first
   boot's update migration installs them (no extra step for users). This phone was installed before that and has a
   passcode: repair with `install replace-apple-apps` from the 16.1 SSHRD (not yet run). Calculator, Compass and the
   Watch app have no iPad 16.1 build (still iOS 15, still crash). TrollStore helper stays optional (Extras, host-app
   picker, default Tips).
Working: SEP/keybag/Data protection, display, touch, Wi-Fi, sound (speaker), ring/silent switch, charging, setup.
Not working: vibration (above), Bluetooth (`BlueTool: no firmware for this platform`). Untested: Touch ID, cellular,
camera, sensors. A passcode WAS set on purpose by the user during setup (2026-11-30); the SEP unlocks Data after a
full reboot, so treat every boot change as able to lock the user out until a restore. Live logs: `idevicesyslog`; full-system
SSH on device port 22; Wi-Fi driver diagnostics in CoreCapture (/private/var/logs/CrashReporter/CoreCapture/WiFi).
The app (`app/`) has all of this wired in (Boot, Install pipeline, Research → Installed system fixes, Console).

Status (2026-11-29, details and evidence in `PORTING_NOTES.md`): the phone is **N66AP**,
so the target is `n66ap-20B82`. Survey done. Kernel: NB1–NB6 (base patches, ported by
pattern) and NT1–NT6 (PMU, Chestnut, Pinot, touch, charger, codec) build through
`./run.sh --target n66ap-20B82 kernel-build --through NT6` with every upstream-grade check;
none boot-tested. NB7 (firmware validation off) is held; NT7 (CS35L19 amp/Taptic) is scoped
and deferred. Rootfs: a 633-file recipe for both boards reconstructs and verifies end
to end. Tests: `PYTHONPATH=src .venv/bin/python -m pytest -q tests` (make the venv with pytest if missing).

A9 packaging is done (`kernel-build --through NT6 --package`: LZSS IM4P, KPP trailer kept).
KPP plan is a hypothesis. yigitzra1n's "KPP extra" turned out to be the same unchanged trailer we
keep, and it boots via PongoOS (monitor skipped), so it isn't counter-evidence (PORTING_NOTES).
First boot (user chose stock 15.8.8 first): `prepare-stock-sshrd` built the phone-free bundle in
`output/targets/n66ap-20B82/stock-sshrd/` (it needs an interactive admin-password approval for
the ramdisk step). The on-phone step `boot-stock-sshrd` (`--plan` checks everything without USB; A9 sends no `go`)
**booted successfully on 2026-11-29 (session 4): stock 15.8.8 SSHRD up with SSH over USB, `ssh_verified`;
xnu-8020 S8000 iPhone8,2.** The only bug was a wrong post-iBSS Recovery wait (now fixed). Ask before any phone run.
The bootstrap-donor / NT1 path clash is fixed.
**2026-11-29 (session 4): the ported iOS 16.1 SSHRD (NT6 kernel, iPad 5 ramdisk, captured SEP) BOOTS on the phone
with SSH (xnu-8792.42.7 S8000, sw_vers 16.1), stable for at least 6 min, all NT1-NT6 drivers attach.** n66 `capture`
works (A9 Preboot = SHA-1 of apticket.der). **Charging works on the port too** (root cause: NB4's iPhone 7 absent-CHRG
bypass; n66 keeps the CHRG lookup). **NT7 (CS35L19 speaker amp + Taptic) is built and verified phone-free, not boot-tested**
(engine `kernel_amp.py`, profile from `tools/derive_cs35l19_profile.py`; see PORTING_NOTES "NT7"). Bundles: `ios16-sshrd` =
NT7 (untested), `ios16-sshrd.prev-3` = charging-fix NT6 (known good). A full-system boot path (`build ios16`, `boot ios16`)
exists for A9. Software reboot from the stock SSHRD **works** (the earlier "off USB" was USB Restricted Mode: after a
reboot, press Home and unlock before the Mac sees the phone); not yet re-checked from a ported ramdisk. Install needs about 9.4 GiB free on the 16 GB phone (5.46 measured);
the user approved an erase-restore. **NT7 boots** (2026-11-30): AppleCS35L19Amp attaches to audio-speaker@40 and
audio-actuator@41. **iOS 16.7.16 (`n66ap-20H392`, kernel-only research target): the whole chain NB1–NB6 + NT1–NT7 builds**
and packages (IM4P); profiles carried by `tools/rechain_bindings.py` / `derive_base_sites_chained.py`; kernels and the
erase ramdisk fetched by range request (`tools/research/ipsw_partial.py`). Never booted; needs this phone's capture/device
state and a ramdisk build (admin dialog). 202 tests pass.
**2026-11-30: iOS 16.1 is INSTALLED on the phone (disk1s8; stock iOS 15 System volume reclaimed for space via
`install reclaim-stock-system`). But the full boot HANGS** (blank backlit screen, never reaches USB). Root cause
diagnosed: **the SEP.** iOS loads the 15.8.8 SEP from Preboot early in boot; under our checkm8 tethered boot the
phone freezes seconds after the SEP starts (`SEP/OS is alive` → hang). **Decisive: `boot-stock-sshrd --with-sep`
reproduces the hang with Apple's unmodified 15.8.8 kernel too**, so it is the checkm8 tethered SEP bring-up on this
A9, NOT the iOS 16 port. Evidence in `docs/diagnostics/` + PORTING_NOTES "SEP". **Open decision (user leaning toward
keeping the SEP): either reverse-engineer turdus_m3rula's A9 tethered SEP handling and build a minimal equivalent
(Mac-side RE + device investigation to find the exact missing step; the SEP accepts TZ0/IMG4 and boots, so the gap
is narrow), or go SEP-less (loses passcode/Touch ID/Apple Pay/Data encryption; yigitzra1n's route).**
Next, without the phone: SEP RE/investigation per above; n66map pass; boot-test 16.7.16. With the phone (ask first):
every boot, capture, restore. The Mac **app (`app/`) now drives the real engine** (RunShBackend; button
confirmations, one-press boot/setup, live boot progress, state-based DFU timing; see app/README.md).

## Prior art (researched 2026-11-29): read before solving KPP or NT7

- **yigitzra1n** (github.com/yigitocak0-sys/yigitzra1n, MIT): an iOS 16.7.16
  (20H392) tethered port for the **iPhone 6s, N71mAP (TSMC) verified**. The README says
  Samsung N71AP is blocked "to avoid boot loops", but in v1.25 the code only warns and
  continues, with no technical cause given (it blocks the 6s Plus outright). It uses iPad 5 + iPhone 8 16.7.16
  donors and the 15.8.8 bootchain/SEP baseline. It claims display, touch, Wi-Fi/BT,
  **speaker + Taptic + mic**, camera, charging and SSH work; SEP/Touch ID/passcode and
  cellular don't. Its kernel approach is 23 base patches, kext relinks from 15.8.8
  (multitouch, **amp** via `scripts/relink_cs35l19.py`, codec), AppleARMPMU sites, AOP,
  and a **"KPP extra"**, which (read from source at `c590520`) is just the iPad kernel's
  0xC000 monitor trailer re-attached unchanged, like ours. It boots via turdus_m3rula +
  PongoOS, which skips the monitor, so it is not KPP counter-evidence. Full read:
  PORTING_NOTES "yigitzra1n reference read". About 34 commits since Nov 24, 2026, v1.25. **No public proof of
  boot**, and the only public issue (#1, a 6s with local changes) ended in a black
  screen. **Treat its claims as unverified**, but it's the closest reference for our
  **KPP plan** and **NT7**. **Reference only: do NOT run its scripts.** They send
  telemetry by default (`YIGITZRA1N_NO_TELEMETRY=1` opts out). Credit it if we reuse
  ideas.
- **Peter Dobby** reportedly booted iOS 16.0 beta (20A5303i) on an iPhone 6s (N71AP), per
  onejailbreak.com (Oct 29-30, 2026): USB, then touch + 3D Touch working. No public code
  for it. The same article says another user got a 16.7.16 kernel booting on a 6s with
  PMU/NP/KPF patches, with USB problems remaining.
- **OrchardLinux** (Linux, not iOS) has hardware notes for n66: the speaker is a
  CS35L21 run by the CS35L19 driver on I2C1/MCA2, plus S8000 PCIe, AOP and charger
  (SN2400 input limit) findings. Useful for hardware facts.
- **No public iOS 16 port for the iPhone 6s Plus (N66) was found** (two searches on
  2026-11-29: GitHub, Reddit, YouTube, news). A Samsung-A9 6s Plus on iOS 16 would be a
  first. The A9 iOS 16 scene is very active (Oct-Nov 2026), so check again before
  claiming it.

## Engine changes on this branch (see the git log)

- `--target` / `SEVENUP_TARGET`, with per-target profiles in
  `profiles/targets/<t>/`. Build- or device-specific profiles **never** fall back
  to the 16.1 iPhone 7 ones. Shared ones are opted in with
  `shared_profiles` in `target.json`.
- Research mode: an unpinned hash is recorded in
  `work/targets/<t>/research-observed.json`; a pinned hash is still enforced.
  Unported stages refuse to run (`--attempt-unported` to probe). Pin hashes only
  after a boot test.
- `survey`: kernel format, XNU version, transplant verdicts (iPhone 7 recipe),
  and the **driver diff** for any phone.
- iPhone 7 assumptions removed: device checks, confirmations,
  `device_label`, the per-CPID bootstrap ticket (n66 needs `capture` first), and
  a per-target `stock-resources.json` (n66 needs its own N66 list).
- Role names are inherited: `iphone7_bootstrap` / `iphone7_restore` mean "this
  phone's own stock firmware" on the n66 targets.
- Tests: `PYTHONPATH=src python3 -m pytest -q tests`. 3 macOS-only tool tests
  fail on Linux, the same as upstream.

## The Mac app (`app/`)

SwiftUI, macOS 14. **Drives the real engine** (`RunShBackend`: run.sh in a pseudo-terminal, every engine prompt becomes a dialog with named buttons (user's call: no typing in the app); `SEVENUP_MOCK=1` for the preview). First `swift build` and
`./make-app.sh` on 2026-11-29: clean, no warnings; launches and renders. The mock
mirrors the real n66ap state (survey NT1–NT7, 6/14 stages). Screens: Boot, DFU guide (6s
Plus: from normal iOS Side + Home 8 s then Home 8 s, from Recovery 10 s then 15 s; `DFUTiming` in Models.swift), Install, Extras, Research, Log. Wiring
means writing `RunShBackend` against the `SevenUPBackend` protocol (see
`app/README.md`).

**Product decision:** once the port works, the user should never need the
terminal. That means the engine and Python bundled in the app, a first-run Xcode
check, IPSW downloads in the app, confirmations as button dialogs, and updates from
the fork's releases. Build the real wiring only **after** the port boots.

## Extras: all optional, off by default, backed up, removable

- **Jailbreak (checkm8).** Bootrom-based like palera1n, but not palera1n's code.
  The kernel already has rootful patches (stage `H_G_palera_rootful`). Add the
  rootful Procursus bootstrap + Sileo + ElleKit to the system volume. Test on the
  6s Plus once it boots. Unknown: ElleKit injection on a transplanted kernel.
- AssistiveTouch, the TrollStore helper (Tips), full-system SSH.
- The Home button fix was iPhone 7 only. The 6s Plus has a mechanical button.

## Safety rules

- Never `clean --all` without asking. Never boot stock iOS 15 after the port
  migrates Data. Never set a passcode on a ported system.
- **Be extra careful with PMU, charger and battery stages.** Wrong settings are
  the one realistic way software could physically harm the phone. Watch the
  temperature.
- **Keep peripheral firmware updaters blocked.** Wrong firmware pushed to touch,
  Lightning or the gauge could outlive a restore. Note: upstream stage I does *not*
  do this. It turns off img4 validation in AppleFirmwareUpdateKext ("firmware-update
  compatibility" in docs/KERNEL.md). Any real block is a userland/rootfs job. The n66
  equivalent (NB7) is held; the first ramdisk boot keeps validation on (user OK'd).
- The bootrom (checkm8) can't be damaged. DFU + restore to signed stock 15.8.x
  (or a tethered turdus merula restore) is always the way back. The user decided
  SHSH blobs for 15.8.8 are optional; don't push them.
- Restoring the 6s Plus to 15.8.8 wipes its current setup (used for other
  jailbreak projects). Confirm before any restore.

## How the user likes to work

- Give short progress updates during long tasks; don't go silent.
- When something hits a snag, keep working the actual problem instead of jumping
  to a workaround. Don't give up early.
- Never suggest stopping or pausing unless they say so.
- Lively, natural tone: short, genuine, not corny.
- Git commits: keep the `Co-Authored-By: Claude …` line, but **no Claude-Session
  link**.
- When revising a prompt for them to paste elsewhere, send the whole prompt.
- **Before any phone test that could show something on screen (crash, panic, verbose text), ask the user to start
  recording first**, even if you expect the result to stay on screen. Don't promise an outcome you haven't seen
  (2026-11-30: a "it will freeze" call was wrong and the panic text was missed).
