# Finding F-001 — First on-device information (screenshots, 2026-11-28)

Source: four screenshots taken on the device by the project owner (My Phone, Storage,
Developer options, Running services). The images themselves are not committed.

## Device identity — RESOLVED

| Item | Value | Status |
|---|---|---|
| Device name | itel A50 | [VERIFIED on device] |
| Model | **itel A667L** (not A667LP) | [VERIFIED on device] — resolves Q-01 |
| SoC (as reported by itelOS) | Unisoc T603 | [VERIFIED on device] |
| Android | 14 | [VERIFIED on device] |
| itelOS version | itel V14.0.1 | [VERIFIED on device] |
| **Build number** | **A667L-SQ373FGIJ-UGo-OP-240829V1477** | [VERIFIED on device] |
| RAM | 2.00 GB physical, **+2.00 GB "expandable"** (itelOS memory extension, shown as "4 GB expandable") | [VERIFIED on device] |
| Storage | 64 GB eMMC | [VERIFIED on device] |
| Screen | 720×1612 | [VERIFIED on device] |
| Battery | 5000 mAh | [VERIFIED on device] |

**Firmware consequence:** the build is **V1477, dated 2024-08-29**. The PAC packages found so
far on third-party sites (e.g. V1390, 2024-07-19) are *older*. Any unbrick PAC must match
V1477 or be a verified same-variant build. Flashing an older build can also hit
anti-rollback protection (a reason to avoid downgrades). Updates Q-09.

## Storage — H4 (storage full) is unlikely

- Used 20.59 GB of 64 GB (32 %). System 9.67 GB, Apps 9.65 GB, Other 739 MB.
- More than 40 GB free, so "near-full storage" is **ruled out** as the main ANR cause.
- eMMC *latency* (as opposed to free space) is still a suspect for H1. It is not affected by free space.

## Bootloader — OEM unlocking toggle is present

- Developer options shows **"OEM unlocking — Allow unlocking bootloader via local account
  verification"**. The toggle is **off** and appears **not greyed out**.
- Meaning: the device declares OEM-unlock support (`ro.oem_unlock_supported`), and the
  platform would allow the flag to be set.
- **What this does NOT prove:** on Unisoc, turning this on only *permits* an unlock. The
  bootloader may still require a vendor-signed token (`unlock_bootloader signature.bin`).
  Q-06 is **partly answered**. The real test is the fastboot behaviour in M4.
- Action: **leave it off** until M4.

## Memory snapshot (Running services, uptime ~74 h)

| Category | Value |
|---|---|
| System | 599 MB |
| Apps | 716 MB |
| Free | 647 MB |
| Sum | ~1962 MB (≈ the RAM visible to Android; carveouts already excluded) |

Observations:
1. **At this moment the phone was not out of memory.** A single snapshot can't show what happens
   during the freezes. The ANR-time bugreport is still needed.
2. **WhatsApp and Telegram: "0 processes and 1 service — Restarting".** Their background service
   processes had been **killed**, and the system was waiting to restart them. This is evidence of
   background kills of messaging apps, either by lmkd or by an itelOS background manager. This is
   directly relevant to the goals "notifications must keep working" and "don't kill aggressively".
   To be confirmed from `am_kill` / `killinfo` events (who killed them and why).
3. **Transsion/itelOS resident services seen:** `Phoenix` (16 MB), `Battery lab` (6.1 MB, running
   74 h), `Uxdetector` (6.4 MB, running 74 h). Individually small. Exact function [UNKNOWN]. Candidates
   for the debloat review in M3, *after* their package names and dependencies are checked.
   The list was only partly visible, so more resident services are likely.

## New hypothesis — H8: flash-backed "memory extension"

itelOS offers **+2 GB "expandable" RAM**. On many Transsion devices this "memory extension" is
**swap backed by internal storage** (a swap file, or zram writeback to a backing device).
[ASSUMPTION — mechanism not yet verified on this device.]

If it is flash-backed, every swap-in under pressure becomes an **eMMC read**, and swap-out
becomes an **eMMC write**. On slow eMMC that is a strong candidate for multi-second main-thread
stalls (H1/H4 family), and therefore for "System UI isn't responding".

To verify (laptop, read-only): `/proc/swaps` (lists swap devices/files and their sizes),
`/sys/block/zram0/backing_dev`, `/sys/block/zram0/bd_stat`. All are already collected by
`zero_collect_baseline.bat` (zram section). One more line will be added for `backing_dev`/`bd_stat`.

Planned experiment (M2, owner's decision, fully reversible from Settings):
1. Capture at least one ANR bugreport with the extension **on** (current state).
2. Turn the extension **off**, reboot, and use the phone normally for 3–5 days. Keep the freeze diary.
3. Compare ANR frequency and app-reload behaviour.
Trade-off: with it off, fewer apps stay in the background (more reloads), but swap stays in RAM (zram) only.

## Update (same day) — memory extension is OFF

Owner reports the itelOS memory extension is **not enabled** (it offers sizes up to 4 GB+).
H8 is therefore **deprioritised**: the freezes happen without flash-backed extra RAM. The "+2.00 GB"
label on the My Phone screen seems to show what the feature *could* add, not what is active.
Still to confirm with `/proc/swaps` (laptop) that no flash-backed swap is active.
