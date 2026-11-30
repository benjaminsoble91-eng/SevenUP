# SevenUP — current status & open threads

Single source of truth for *where the project is now* and *what's left*. Chronological detail lives in
`PORTING_NOTES.md`; this is the consolidated snapshot. Last updated 2026-11-30 (session 4), branch `sevenup-17`.

> **Active device: iPhone 6s Plus, A1634 (iPhone8,2), board N66AP (Samsung A9, CPID 0x8000).**
> The iPhone 7 (D10AP) work is paused in-repo. Target folder: `n66ap-20B82`.

## Device facts (this exact phone, after the 2026-11-30 erase-restore)

| Fact | Value |
| --- | --- |
| ECID | `0x28ccd1e6e9c` |
| Product / board / CPID | iPhone8,2 / n66ap / 0x8000 |
| Stock baseline | iOS 15.8.8 (19H422), still signed by Apple |
| Captured ticket sha256 | `9bbd490f91cc63fa…` |
| Preboot dir hash (SHA-1 of apticket.der) | `4E9063497C92C13C84BEBB256ED336CFD8AB295F` |
| 16.1 kernel raw sha256 (NT7) | `59cc575b13902940…` |
| Pre-restore capture kept at | `work/targets/n66ap-20B82/devices/0x28ccd1e6e9c/stock.pre-restore-2026-11-30/` |

## What is VERIFIED on the phone

- **Stock 15.8.8 SSHRD boots** (SSH over USB). Baseline.
- **Ported iOS 16.1 SSHRD boots** (NT6 and NT7 kernels): SSH up, all NT1–NT7 drivers attach, stable ≥6 min.
- **Charging works** on the port (root cause was NB4's iPhone-7 absent-CHRG bypass; n66 keeps the CHRG lookup).
- **NT7 (speaker amp + Taptic) boots**: `AppleCS35L19Amp` attaches to `audio-speaker@40` and `audio-actuator@41`,
  both reach full power. (Actual sound/haptics need the full system; the ramdisk has no audio stack.)
- **Software reboot works** from a ramdisk (the earlier "off USB" was USB Restricted Mode — press Home + unlock).
- **iOS 16.1 is INSTALLED** on disk1s8 (rootfs + Cryptexes + patches + Preboot + full-system SSH, finalized).

## UPDATE 2026-11-30 (session 6, end): iOS 16.1 REACHES THE HOME SCREEN (setup completed, Wi-Fi works)

Wi-Fi: `ioimageloader.debug.csr-access=1` in system_boot_args lets the Wi-Fi dext skip image verification (FirmwareLoaded = Yes).

## Earlier the same day: iOS 16.1 BOOTS TO THE "HELLO" SCREEN

Fixes in order: SEP needs xART writable (diagnosed via panic-reboot boot args + screen video + RE); the full boot
needs a role-1 System volume for the boot container (`install system-role-placeholder`, empty `SevenUPSystem` at
disk1s1); backboardd needed `install backboardd-proximity-patch` (touch-integrated prox sensor without `Placement`).
Boot with `./run.sh --target n66ap-20B82 boot ios16 --panic-hold`. Full-system SSH on device port 22; live logs via
`idevicesyslog`. Next: touch/Home button, setup flow (no passcode!), activation, hardware checks.

## UPDATE 2026-11-30 (session 6): SEP cause FOUND

The SEP "hang" is a kernel panic caused by the xART volume not being writable. With xART mounted read-write, the SEP
boots and stays up on the stock 15.8.8 kernel (keystore, xART locker, Touch ID drivers all up). See
`docs/sep-research.md` section 7 and PORTING_NOTES "THE SEP STAYS UP". Next: confirm on the 16.1 kernel, then fix the
full-boot path. The section below is the earlier (now superseded) diagnosis.

## THE BLOCKER — full iOS 16.1 hangs on the SEP

`boot ios16` reaches the kernel (verbose text flashes) then goes blank/backlit and never reaches USB.

**Diagnosed cause: the SEP (security enclave).** iOS loads the 15.8.8 sepOS from Preboot early in boot; under our
checkm8 tethered boot the AP freezes seconds after the SEP starts. Reproduced by hand from the 16.1 SSHRD with
`seputil --load`: `SEP accepted TZ0` → `SEP booting` → `SEP accepted IMG4` → `trace boot timer` → `SEP/OS is alive`
→ (xART manifest) → **hang** (off USB, backlit blank, no panic text). xART mounted + `--gigalocker-init` first does
not help.

**DECISIVE (2026-11-30):** the same hang reproduces with **Apple's unmodified 15.8.8 kernel** via
`boot-stock-sshrd --with-sep` (new flag: stock SSHRD + the captured SEP sent at the same step as the 16.1 SSHRD).
→ **The hang is the checkm8 tethered SEP bring-up on this A9, NOT the iOS 16 port.** This matches the yigitzra1n
README ("15.8.8 SEP incompatible") and why A9 tethered setups use turdus_m3rula's SEP handling or go SEP-less.

Evidence: `docs/diagnostics/sep-load-hang-20261130.log`, `…-xart-20261130.log`, and PORTING_NOTES entries dated
2026-11-30 "SEP".

Note the SEP accepts TZ0 and IMG4 and the sepOS *does* boot — so the missing piece is **narrow**, somewhere in the
tethered boot environment the SEP expects (TZ0 region, nonce/anti-replay, or an AP-side setup), not the whole chain.

## OPEN DECISION (user leaning toward keeping the SEP)

1. **Keep the SEP** — reverse-engineer turdus_m3rula's A9 tethered SEP handling + investigate our own device to
   find the exact missing step, then build a minimal equivalent as our own code. Keeps passcode/Touch ID/Apple Pay/
   Data encryption. Risks: closed-source dependency to understand, may be non-trivial, boot path may change.
   - **First steps (Mac + read-only boots):** (a) pin down whether the AP or the SEP hangs, and the precise last
     message before silence; (b) read how the stock 15.8.8 kernel sets up the SEP (TZ0 size, nonce, power, manifest)
     and diff against our tethered boot; (c) locate + RE the turdus_m3rula binary's SEP path. Where (b) and (c)
     agree on a gap = the thing to build.
2. **Go SEP-less** — yigitzra1n's route. Simpler, proven on this phone. **Losses:** no passcode, no Touch ID, no
   Apple Pay, **Data volume unencrypted** (readable off-device), weaker software keystore, and likely some Apple
   account features. Also: an unencrypted Data volume makes Apple's stock restore ramdisk crash, so "return to
   stock" needs to drop the Data volume first (would add a one-press "Return to stock" to the app).

## Other OPEN / UNFINISHED threads

- **iOS 16.7.16 kernel test — READY, not booted.** The whole chain NB1–NB6 + NT1–NT7 builds & packages for the new
  kernel-only target `n66ap-20H392` (profiles carried by `tools/rechain_bindings.py` + `derive_base_sites_chained.py`;
  kernels/ramdisk fetched by `tools/research/ipsw_partial.py`). A one-variable test bundle exists:
  `output/targets/n66ap-20B82/ios16-sshrd-kernel-n66ap-20H392` (the working 16.1 ramdisk with only the 16.7.16 kernel
  swapped in). **Run:** `./run.sh --target n66ap-20B82 boot ios16-sshrd --kernel-from n66ap-20H392` (phone in DFU).
- **16.7.16 full SSHRD — not built.** Needs this phone's capture/device state carried into `n66ap-20H392` and a
  ramdisk build (admin dialog). No IPSW rootfs yet for 20H392 (only the kernel + erase ramdisk were fetched).
- **n66map (TSMC board) — deferred.** `prepare` would extract ~13 GB and the Mac has ~12 GB free; also it's a TSMC
  phone only (this one is Samsung). Needs its own kernel pass against its own iPad kernel.
- **Boot logger — built, not installed.** `bootlog install|remove|fetch` (replaces the SSH2 capture.sh with a C
  logger writing to Preboot). Only useful if launchd gets past the SEP/Data mount — so it's downstream of the SEP
  decision. Engine + `tools/statfs/sevenup-bootlog.c` are committed.
- **NB7 (firmware validation off) — HELD** by choice; the first boots keep img4 validation on (user OK'd).
- **Charger fine-tuning — minor, deferred.** NT5 charging works; items like `IOAccessoryUSBCurrentLimit` / the USB
  host power item were noted as possible follow-ups (PORTING_NOTES), not blockers.
- **The Mac app** (`app/`) now drives the real engine (`RunShBackend`). Done: button confirmations (no typing),
  one-press boot (arms + boots when DFU appears), one-press "Continue setup", live boot progress, startup check,
  state-based DFU timing (normal 8+8, Recovery 10+15, remembered across launches). **Not yet done:** nothing in the
  UI has been exercised against a live boot; "Return to stock" button (needed if we go SEP-less); grouped/collapsible
  Log. See `app/README.md`.

## Bundles on disk (`output/targets/n66ap-20B82/`)

| Folder | Kernel | Note |
| --- | --- | --- |
| `ios16` | NT7 (`59cc575b…`) | full-system boot bundle (disk1s8) — hangs on SEP |
| `ios16-sshrd` | NT7 | 16.1 SSH ramdisk — **boots** |
| `ios16-sshrd-kernel-n66ap-20H392` | 16.7.16 (`a3c9874d…`) | kernel-swap test bundle — untested |
| `ios16-sshrd.prev-3` | NT6 charging-fix | known-good fallback |

## Command cheat-sheet (all RAM-only / read-only unless noted)

```sh
# DFU entry: from normal iOS Side+Home 8s then Home 8s; from Recovery 10s then 15s.
./run.sh --target n66ap-20B82 boot ios16-sshrd            # boot the 16.1 SSH ramdisk
./run.sh --target n66ap-20B82 boot ios16-sshrd --kernel-from n66ap-20H392   # 16.7.16 kernel test
./run.sh --target n66ap-20B82 boot-stock-sshrd --with-sep # stock 15.8.8 kernel + SEP (the SEP repro)
./run.sh --target n66ap-20B82 boot ios16                  # full iOS 16.1 (hangs on SEP)
PYTHONPATH=src .venv/bin/python -m pytest -q tests        # 202 pass
# Automated prompt answering for boots: tools/research/ptyrun.py '[["SUBSTR","reply"]]' <command…>
```

Return to stock at any time: DFU + `idevicerestore -e` to signed 15.8.8 (the bootrom can't be damaged).
