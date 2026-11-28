# ZERO OS — Technical Feasibility Study & Development Roadmap

**Target:** itel A50, model A667L, 2 GB RAM, Android 14 (Go edition), Unisoc
**Document status:** v0.1, first issue for review. Nothing in here has been tested on the device yet.
**Date:** 2026-11-28

---

## 0. How to read this document

Every technical claim has one of these labels:

| Label | Meaning |
|---|---|
| **[VERIFIED]** | Confirmed by a primary or consistent source (AOSP docs, several matching spec sources). |
| **[REPORTED]** | Seen in third-party sources (forums, firmware sites, spec aggregators). Not confirmed on *your* unit. |
| **[ASSUMPTION]** | A sound engineering inference that we must confirm on the device. |
| **[UNKNOWN]** | We do not know yet. A Phase 8 task exists to find out. |

The most important result of this study is in **§2.1. Whether ZERO OS can be a real
custom OS on this phone depends on one question we have not answered yet: can the
bootloader be unlocked?** Everything else is engineering. That question is a gate, and
this roadmap is built around it.

---

## Executive summary

1. **Hardware:** sources agree the A667L uses a **Unisoc T603** SoC with a
   **PowerVR GE8322** GPU, a 720×1612 display and eMMC storage. They disagree on the
   CPU cluster layout and process node, so we will read both from the device.
2. **Community support is close to zero.** I found no LineageOS device tree, no
   custom recovery, no published kernel source and no confirmed bootloader unlock
   method for the A667L.
3. **Unlocking the bootloader is the critical risk.** Unisoc phones need a
   vendor-signed unlock token. Many itel owners report `Unlock bootloader fail.` with
   the public signing method, and one forum post from an A50 (T603) owner asking for
   the key has no answer. A Unisoc BootROM vulnerability (CVE-2022-38694) has public
   unlock tooling for *some* Unisoc chips. I could not confirm that the T603 is one of
   them.
4. **If we can unlock:** the realistic route is **not** a from-scratch AOSP port. It is
   a ZERO OS **system image built from AOSP 14 source** (Treble/GSI-style) that runs on
   the phone's **stock vendor, kernel and firmware**. Project Treble requires this phone
   to boot a GSI, because it launched on Android 14. This gives a real custom OS with our
   own framework, System UI, memory policy and app set, and it keeps hardware support.
5. **If we cannot unlock:** ZERO OS cannot replace the system image. The fallback is
   **"ZERO OS Lite"**: no-root work over ADB (debloat, `device_config` memory policy,
   animation and background limits, a lightweight launcher) plus a clear write-up of
   what is impossible without unlock. This still helps the phone, but it is not an
   operating system.
6. **We should not start by assuming RAM causes the System UI ANRs.** On 2 GB eMMC
   phones, ANRs often come from *storage I/O stalls* (code pages being re-read from slow
   flash under memory pressure), *CPU contention* (background dexopt, OEM services) or
   *binder or lock contention in system_server*. We will find out from bugreports and
   Perfetto traces before changing anything.
7. **No performance numbers are promised.** Phase 6 defines *how* we measure. Targets
   are set only after we have baseline data from your phone.

---

# PHASE 1 — Device Research

## 1.1 Known hardware profile

| Item | Value | Status |
|---|---|---|
| Marketing name | itel A50 | [VERIFIED] |
| Model number | **A667L**, build `A667L-SQ373FGIJ-UGo-OP-240829V1477`, itelOS V14.0.1 | [VERIFIED on device] (F-001) |
| SoC | Unisoc T603 | [VERIFIED] — consistent across GSMArena, Beebom, Kimovil, Mobiledokan |
| CPU layout | Sources conflict: "2×A75 + 6×A55" vs "8×A55 (4×1.8 GHz + 4×1.2 GHz)" | [UNKNOWN] — read `/proc/cpuinfo` and cpufreq policies |
| Process node | Sources conflict: 12 nm / 22 nm / 28 nm | [UNKNOWN] — does not matter much for us |
| GPU | PowerVR GE8322 (IMG) | [REPORTED] (Wikipedia, unite4buy) |
| RAM | 2 GB physical (a 4 GB variant exists) | [VERIFIED] for your unit per your brief |
| Storage | eMMC | [VERIFIED] per your brief; eMMC latency is a major factor (see Phase 5) |
| Display | 6.6", 720×1612 | [VERIFIED] |
| Battery | 5000 mAh, 10 W | [VERIFIED] |
| Android | 14 (Go edition) | [VERIFIED] |
| Board platform name (`ro.board.platform`) | Unknown. The T603 is *not* confirmed to be part of the UMS9230 (T606/T616, "qogirl6") family | [UNKNOWN] |
| Kernel version / GKI | Unknown. A device that launched on Android 14 with kernel 5.10+ normally uses a GKI kernel | [ASSUMPTION] — check `uname -r` |
| Partition scheme | Expected: dynamic partitions (`super`), AVB 2.0, possibly Virtual A/B | [ASSUMPTION] — check props |

## 1.2 Expected partition layout (Unisoc-specific)

Unisoc phones use partition names that differ from Qualcomm/MediaTek. Based on other
Unisoc Android 12–14 devices, we expect something like the list below. **[ASSUMPTION]
— the real list comes from the device or from the PAC firmware's XML.**

| Group | Typical partitions | Notes |
|---|---|---|
| Boot chain | `splloader`, `uboot`, `sml`, `trustos`, `teecfg` | Signed by the vendor. **Never modify.** |
| Verified boot | `vbmeta`, `vbmeta_system`, `vbmeta_vendor`, `vbmeta_system_ext`, `vbmeta_product`, `vbmeta_odm` | AVB metadata |
| Kernel | `boot`, `init_boot` (Android 13+ launches), `vendor_boot`, `dtbo` | GKI split |
| OS | `super` → `system`, `system_ext`, `product`, `vendor`, `vendor_dlkm`, `odm`, `system_dlkm` | Dynamic partitions |
| **Device-unique (critical)** | `prodnv`, `miscdata`, `l_fixnv1`, `l_fixnv2`, `l_runtimenv1`, `l_runtimenv2` | **IMEI, RF calibration, modem NV. Losing these can permanently break cellular. Must be backed up and never overwritten with another phone's copy.** |
| Modem / radio | `l_modem`, `l_ldsp`, `l_gdsp`, `pm_sys`, `wcnmodem` (Wi-Fi/BT firmware) | |
| Data | `metadata`, `cache`, `userdata`, `misc` | |

## 1.3 Firmware availability

- **[REPORTED]** Third-party firmware sites list SPD/Unisoc **`.pac`** stock packages
  for the A667L, for example `Itel_A50_A667L_OP_V1390_240719_SPD.zip`, and
  separately for the A667LP. These are **not official itel/Transsion downloads**, and
  their integrity cannot be checked against an official hash.
- **[VERIFIED — general Unisoc behaviour]** A `.pac` can be flashed with Unisoc's
  *Research Download* / *Upgrade Download* (SPD Flash Tool) through the SoC's
  download mode. That mode lives in the BootROM/FDL stage, so it usually still works
  when Android or even the bootloader is broken. **This is our main unbrick path, but
  only if we have a PAC that exactly matches your variant and build.**
- **Rule:** we only use a PAC whose model and build match your phone's
  `ro.build.fingerprint` / `ro.build.display.id`. If no exact match exists, we use the
  closest *same-variant* build and **never** allow it to write the device-unique
  partitions in §1.2.

## 1.4 Bootloader unlocking — research findings

| Method | What it is | Status for A667L |
|---|---|---|
| `fastboot flashing unlock` | Standard AOSP unlock | **[ASSUMPTION] will be refused.** Unisoc bootloaders normally need a signed token. Needs testing once *OEM unlocking* is confirmed in Developer options. |
| Unisoc identifier-token method | `fastboot oem get_identifier_token` → sign the token with an RSA key → `fastboot flashing unlock_bootloader signature.bin` | **[REPORTED] fails on many itel models** (P36 Pro, S23, others) with `FAILED (remote: Unlock bootloader fail.)`. The public key used by the tutorials is not itel's. An A50 (T603) owner asked for the key on Hovatek with no answer. |
| BootROM exploit, CVE-2022-38694 (TomKing062 tooling) | Uses a Unisoc BootROM flaw to load a patched bootloader and unlock | **[UNKNOWN] for T603.** Public sources name SC9863A, T310, T610, T618, UMS9230, UMS512. **The T603 is not on any list I found.** Even where supported, this is the riskiest step in the project. |
| OEM unlock service | itel/Transsion official unlock portal | **[UNKNOWN] — none found.** |

**Conclusion:** bootloader unlock is **unproven**. It is the main feasibility risk and
must be investigated *read-only* first (see Phase 8).

## 1.5 Kernel source, vendor binaries, device trees, ROM projects

| Asset | Finding |
|---|---|
| Kernel source for A667L | **None found.** Transsion is obliged under the GPL to provide kernel source on request. We should request it formally (Phase 8). |
| GKI escape route | **[ASSUMPTION]** If the device runs an Android GKI kernel (e.g. `android14-5.15` or `android14-6.1`), the core kernel source *is* public (Android Common Kernel). Only the vendor modules in `vendor_dlkm`/`vendor_boot` are proprietary, and we keep those as binaries. This would make kernel work possible without Transsion's source. |
| Vendor binaries (HALs, GPU driver, modem, camera) | Only obtainable from the stock firmware (PAC, or reading the device's own partitions). We will **keep these as-is**. |
| LineageOS / custom ROM device tree for A667L | **None found.** |
| Related Transsion/Unisoc work | An **Evolution-X device tree for the itel S666LN** (a Unisoc Transsion phone) exists. It is a useful *reference* for Transsion-on-Unisoc quirks (e.g. dropping Transsion `tranfs` init actions). It is not directly usable. |
| Community Unisoc kernels | UMS9230 (T606/T616) has community kernels and mainline work. Useful only if the T603 turns out to share the platform, which is unconfirmed. |
| Custom recovery (TWRP/OrangeFox) | **None found.** |

## 1.6 Technical obstacles (ranked)

1. **Bootloader lock with vendor-signed token** — may block all system modification.
2. **No kernel source / device tree** — limits us to stock kernel + GSI-style build unless GKI applies.
3. **eMMC + 2 GB RAM** — hardware ceiling. Software can reduce waste but not remove it.
4. **Device-unique NV partitions** — the main real-world brick risk on Unisoc is losing IMEI/calibration, not a dead bootloader.
5. **Unofficial firmware only** — no trusted official images or hashes.
6. **Play Integrity / banking apps** — an unlocked bootloader fails hardware-backed integrity. Some banking/payment apps will stop working. This is a product decision you need to accept.
7. **Google apps licensing** — AOSP builds have no Google apps. We cannot redistribute GMS. Users can choose: no Google, microG, or installing GApps themselves.

---

# PHASE 2 — Feasibility Assessment

## 2.1 Can we realistically build a new Android OS for this device?

**Conditional yes.**

- **If the bootloader unlocks:** yes. A custom AOSP-based system image on the stock
  vendor layer is a well-proven technique (Treble/GSI). It is realistic for one person
  with cloud build time. A full from-scratch port (own device tree, own kernel, own
  vendor) is **not** realistic at the start without kernel source.
- **If it does not unlock:** no. Without unlock, AVB/dm-verity rejects any modified
  `system`/`vendor`/`boot`. We can only optimise the stock OS within ADB's
  permissions (ZERO OS Lite).

## 2.2 Approach comparison

| # | Approach | Hardware support | Effort | Risk | Performance ceiling | Verdict |
|---|---|---|---|---|---|---|
| 1 | **Full AOSP port** (own `device/itel/A667L` tree, own kernel build, vendor blobs extracted) | Best long-term, but every HAL must be wired by hand | Very high (months) | High | Highest | **Later goal**, not the starting point |
| 2 | **LineageOS device tree** | n/a | n/a | n/a | n/a | **Not available.** No tree exists. Lineage *source* stays a candidate base for #3 |
| 3 | **ZERO OS system image on stock vendor (Treble/GSI architecture)** — built from AOSP 14 source with Treble compatibility patches, our own SystemUI, launcher, memory policy, app set | Good. Stock vendor/kernel provide drivers; known GSI quirks are fixable with overlays/props | Medium | Medium (needs unlock) | High: we control everything above the vendor line | **RECOMMENDED primary route** |
| 4 | **Modify stock firmware** (unpack `super`, delete apps, edit props, repack) | Perfect (it *is* stock) | Low–medium | Medium (needs unlock) | Medium: still carries Transsion's framework changes and services | **Useful as an early step** (fast results, good A/B comparison) but not the end goal |
| 5 | **Custom System UI on stock** | n/a without unlock (SystemUI is a privileged system app) | — | — | — | Only possible inside #1/#3/#4 |
| 6 | **ZERO OS Lite** (no unlock: ADB debloat + `device_config` + settings + launcher) | Perfect | Low | Very low | Limited | **Do now** in parallel. It also improves the baseline data |

### Recommendation

**Stage A (now, no risk):** ZERO OS Lite on the stock firmware. Baseline measurements and
root-cause analysis of the System UI ANR.
**Stage B (gate):** bootloader unlock feasibility, investigated read-only first.
**Stage C (if unlocked):** Approach #4 (modified stock) to validate flashing, recovery and
quick wins, then **Approach #3 (ZERO OS system image from AOSP source)** as the real OS.
**Stage D (optional, long-term):** move to a proper device tree (#1) if kernel source or
a matching GKI build becomes available. Use that tree as the template for future devices.

## 2.3 Which Android version?

**Android 14 (AOSP `android-14.0.0` QPR3 branch line), matching the stock vendor.**

- The stock vendor partition implements the Android 14 vendor interface. Running a
  system image of the **same** version gives the fewest HAL/VINTF mismatches.
- Treble allows a newer system on an older vendor in principle. In practice, Android
  15/16 on a 14 vendor adds risk (HAL deprecations, new framework–vendor
  expectations, 16 KB page-size work). Re-evaluate **after** ZERO OS 14 is stable.
- An older version (e.g. 12/13) is **not** an option: the vendor/kernel are 14, and
  newer versions also have better low-RAM features (cached-app freezer, improved lmkd,
  PSI tuning).

**Base source:** AOSP 14 plus the TrebleDroid (phhusson) patch set, which fixes common
vendor quirks for GSIs. **Alternative:** LineageOS 21 source (Android 14) as the base. It is
better maintained for custom builds, but it adds features we would then remove.
**Decision deferred to M5** (see `decisions.md`, D-003).

## 2.4 Components that must come from the original firmware

| Component | Source | Why |
|---|---|---|
| Boot chain (`splloader`, `uboot`, `sml`, `trustos`, `teecfg`) | Stock, untouched | Vendor-signed. Modifying = hard brick risk |
| `vendor`, `odm`, `vendor_dlkm`, `vendor_boot` | Stock | All proprietary HALs: GPU (PowerVR), display, camera, audio, sensors, Wi-Fi/BT, GNSS, RIL |
| Modem/radio firmware & NV partitions | Stock, untouched, backed up | Cellular, IMEI, calibration |
| Kernel (`boot`) | Stock first; later a rebuilt GKI if KMI-compatible | No source yet |
| `dtbo` | Stock | Board description |
| `system`, `system_ext`, `product` | **ZERO OS (built by us)** | This is the OS we are building |

## 2.5 Biggest technical risks

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Bootloader cannot be unlocked | **High** | Blocks Stages C/D | Read-only checks first; ZERO OS Lite delivers value regardless |
| Loss of IMEI/calibration during flashing | Medium if careless | Severe (no cellular) | Back up NV partitions; never flash a PAC with NV-write options enabled; document restore |
| Unbrick PAC doesn't match variant | Medium | High | Confirm variant; get the matching PAC *before* any write; test that the tool can at least connect and read |
| GSI-specific hardware bugs (camera, VoLTE, brightness curves, fingerprint) | High | Medium | Hardware validation matrix (Phase 7). Fix via overlays/props. Camera and VoLTE are the usual hard cases |
| Stock kernel limits memory work (no MGLRU, no PSI, old zram) | Medium | Medium | Check kernel features in M1. Tune within what exists |
| Build infrastructure cost / laptop limits | Medium | Medium | Cloud build hours only for full builds; everything else local (Phase 4) |
| Banking/Play Integrity failures after unlock | Certain | User-facing | Document as a known trade-off; your decision |
| Unknown A667L vs A667LP differences | Medium | Medium | Identify variant before choosing firmware |

---

# PHASE 3 — Architecture

## 3.1 Layer diagram

```
┌──────────────────────────────────────────────────────────────────────────┐
│ APPLICATIONS                                                              │
│  User apps · minimal core set (Dialer, Messages, Contacts, Camera,        │
│  Files, Settings, Clock, Calculator) · optional: microG / user GApps      │
├──────────────────────────────────────────────────────────────────────────┤
│ ZERO SYSTEM UI LAYER            (system_ext / product — BUILT BY US)      │
│  ZeroUI (SystemUI fork): status bar · shade · QS · nav · volume · lock    │
│  ZeroLauncher (Launcher3-Go based) — owns RECENTS (Quickstep)             │
├──────────────────────────────────────────────────────────────────────────┤
│ ANDROID FRAMEWORK                (system — AOSP 14, BUILT BY US)          │
│  system_server: AMS/ActivityManager · WMS · PMS · PowerManager · Input    │
│  ART runtime (dex2oat policy) · HWUI/RenderThread · Binder                │
│  ┌─ ZERO MEMORY POLICY (configuration, not a new daemon) ──────────────┐ │
│  │ lmkd props · AM device_config · cached-app freezer · compaction     │ │
│  │ task_profiles/cgroups · uclamp · dalvik heap · dexopt scheduling    │ │
│  │ init.zero.rc: zram, swappiness, vm tunables, I/O scheduler          │ │
│  └─────────────────────────────────────────────────────────────────────┘ │
│  Native daemons: lmkd · surfaceflinger · servicemanager · logd (trimmed) │
├──────────────── Treble line: VINTF / AIDL & HIDL HAL interfaces ─────────┤
│ VENDOR LAYER                     (vendor/odm — STOCK, UNTOUCHED)          │
│  PowerVR GE8322 driver/gralloc · HWC · camera HAL · audio HAL · RIL       │
│  sensors · GNSS · Wi-Fi/BT (wcn) · power/thermal HAL · keymint/TEE        │
├──────────────────────────────────────────────────────────────────────────┤
│ KERNEL                           (boot/vendor_boot/vendor_dlkm — STOCK)   │
│  GKI core (if GKI) + Unisoc vendor modules · zram · PSI · cgroup v2      │
│  freezer · MGLRU (if present) · eMMC block layer                          │
├──────────────────────────────────────────────────────────────────────────┤
│ FIRMWARE / BOOT CHAIN            (STOCK — NEVER MODIFIED)                 │
│  BootROM → splloader → uboot (AVB) → TrustOS · modem · NV partitions      │
└──────────────────────────────────────────────────────────────────────────┘
```

## 3.2 How the components interact (the paths that matter for responsiveness)

1. **Touch → frame:** kernel input driver → `InputDispatcher` (system_server) → focused
   window's app main thread → RenderThread → GPU (vendor gralloc/driver) →
   SurfaceFlinger → HWC → display. **An ANR "Input dispatching timed out" means the
   app's main thread did not take an input event within 5 s.** For SystemUI, the cause
   is anywhere on its main thread: binder calls into system_server, disk reads, page
   faults, lock waits or CPU starvation.
2. **Memory pressure loop:** kernel PSI detects stalls → `lmkd` reads PSI + `oom_score_adj`
   (set by ActivityManager from process importance) → kills the lowest-importance
   process. ActivityManager also freezes cached apps (cgroup freezer) and compacts them
   (moving anonymous memory into zram).
3. **Recents:** in Android 10+ Quickstep, **the launcher implements recents**. If the
   launcher is killed or is slow, recents is slow. This is why the launcher must be
   protected and lightweight, not just SystemUI.
4. **Persistent processes:** SystemUI is `persistent=true`, and system_server gives it
   oom_adj `PERSISTENT_PROC_ADJ` (-800), so lmkd will almost never kill it. **It can
   still be slowed:** its *file-backed* pages (code, resources) can be evicted and must
   be re-read from eMMC. This is why "SystemUI isn't responding" can happen even when
   SystemUI is never killed.

## 3.3 Design principles

- **Configuration over new code.** Use AOSP's own low-RAM mechanisms (lmkd, freezer,
  compaction, Go configs) and tune them. Do not add a new "RAM booster" daemon. Such
  daemons cost memory and usually fight lmkd.
- **Remove, don't hide.** Unneeded packages are not built into the image, rather than
  being disabled at runtime.
- **One owner per job.** No duplicate services (one launcher, one store, one
  updater, one analytics stack, preferably none).
- **Measure every change.** Each policy change is A/B tested against the baseline (Phase 6).
- **Portability.** Device-specific files go in `device/itel/<codename>`. Everything
  ZERO-specific goes in `vendor/zero` with **RAM-tier profiles** (`zero_2gb.mk`,
  `zero_3gb.mk`, `zero_4gb.mk`) so future devices reuse the policy.

## 3.4 Proposed source tree (Stage C onward)

```
zero-os/
├── .repo/manifests/zero.xml          # AOSP 14 + TrebleDroid + ZERO repos
├── device/itel/A667L/                # device config, overlays, fstab overrides, props
├── vendor/zero/
│   ├── config/  zero_common.mk  zero_2gb.mk  zero_3gb.mk  zero_4gb.mk
│   ├── overlay/                      # framework-res, SystemUI, Settings overlays
│   ├── prebuilt/etc/init/init.zero.rc
│   ├── sepolicy/
│   └── packages/                     # removal lists, minimal app set
├── packages/apps/ZeroUI/             # SystemUI fork (or SystemUI + overlays at first)
├── packages/apps/ZeroLauncher/       # Launcher3 Go variant
└── tools/                            # baseline, benchmark and soak scripts
```

---

# PHASE 4 — Development Environment

## 4.1 What runs where

| Task | Where | Why |
|---|---|---|
| ADB/fastboot, data collection, ZERO OS Lite | **Windows** (native platform-tools) | USB is simplest on native Windows |
| SPD Flash Tool (Research/Upgrade Download), Unisoc USB drivers | **Windows** | Windows-only tools |
| Firmware unpacking & analysis (PAC, super, boot images, props, rc files) | **WSL2 Ubuntu** | Linux tools; small disk/RAM needs |
| Perfetto trace analysis | **Browser** (ui.perfetto.dev) — trace stays local in the browser | Free |
| Full AOSP builds | **Rented cloud Linux VM, by the hour** (or a native Linux PC if you have one with ≥32 GB RAM) | AOSP needs ~400 GB disk and ≥32 GB RAM (64 GB preferred) for a reasonable build time |

**About building AOSP on your laptop:** do not plan on it unless the laptop has ≥32 GB
RAM and ≥500 GB free SSD. Under WSL2 with 8–16 GB RAM, a full build will be extremely
slow or fail from memory exhaustion. Building only the system image still needs the full
source checkout.

**Cost-conscious build plan:** rent a large on-demand (or spot/preemptible) Linux VM only
while building. Keep the source and `ccache` on a persistent disk you can attach to the
next VM, and delete compute when idle. Check current provider pricing yourself. I will
not quote prices that change. Once ccache is warm, incremental builds are much shorter.

## 4.2 Windows setup (Stage A — needed now)

1. **Android SDK Platform-Tools** (ADB + fastboot): download the official zip from
   `developer.android.com/tools/releases/platform-tools`, extract to `C:\platform-tools`,
   and add it to `PATH`:
   ```bat
   setx PATH "%PATH%;C:\platform-tools"
   ```
   Open a **new** terminal, then check: `adb version`.
2. **USB driver:** itel phones in normal ADB mode usually work with Windows' built-in
   driver. If `adb devices` shows nothing, install the Unisoc/SPRD USB driver (also needed
   later for download mode). **Only download drivers from a source you trust. Scan them.**
3. **Phone:** Settings → About phone → tap *Build number* 7× → Developer options →
   enable **USB debugging**. **Do not** change *OEM unlocking* yet. We only *look* at it.
4. **Perfetto:** nothing to install. The phone records the trace; you open it at
   `ui.perfetto.dev`.

## 4.3 WSL2 setup (Stage A/B — firmware analysis)

In an **Administrator** PowerShell:
```powershell
wsl --install -d Ubuntu-24.04
```
Then, inside Ubuntu:
```bash
sudo apt update
sudo apt install -y git python3 python3-pip python3-venv unzip p7zip-full \
     android-sdk-libsparse-utils erofs-utils e2fsprogs xxd file
# simg2img (sparse→raw) comes from android-sdk-libsparse-utils.
# lpunpack (split super.img), avbtool, unpack_bootimg come from AOSP tools.
# We will fetch exact versions in M4 and record them in docs/tooling.md.
mkdir -p ~/zero/{firmware,extracted,tools}
```
Firmware files go under `~/zero/firmware/<source-name>/`, **each in its own folder**,
and are treated as untrusted until checked.

## 4.4 Build machine setup (Stage C — later)

Ubuntu 22.04/24.04 LTS, ≥16 cores, ≥64 GB RAM, ≥500 GB SSD. We will document the exact
`repo init` manifest, packages and `lunch` target in M5 once the base (AOSP+TrebleDroid
or LineageOS 21) is decided. I am not writing those commands now on purpose: they depend
on decisions we haven't made.

## 4.5 Workflow

```
 Phone ──USB── Windows (adb, SPD tool) ──\\wsl$── WSL2 (analysis, scripts)
                    │                                   │
                    └──── git push ──── GitHub repo ────┘
                                            │
                              cloud build VM (git pull → build → artifacts)
```
- All scripts, configs, decisions and results are committed to this repo.
- Raw device dumps (bugreports, partition backups) are **never committed**. They contain
  personal data and IMEIs. Keep them on your PC plus one offline backup copy.

---

# PHASE 5 — System UI Engineering

## 5.1 Hypotheses for "System UI isn't responding"

We will **test** each of these. None of them is assumed.

| # | Hypothesis | Mechanism | Evidence that confirms it |
|---|---|---|---|
| H1 | **Memory thrashing → I/O stalls** | Under pressure, the kernel drops SystemUI's *file-backed* pages (dex/oat code, resources). Every touch re-reads them from eMMC. The main thread blocks in page faults (state `D`/uninterruptible) | ANR trace: main thread in `Native`/`D` state or in `filemap_fault`. High `workingset_refault` in `/proc/vmstat`. PSI `memory`/`io` *full* stalls high. Perfetto shows long `D` slices on the SystemUI main thread |
| H2 | **system_server contention** | SystemUI's main thread makes a binder call to system_server, which is stuck on a lock (AMS/WMS global lock), GC or slow OEM code | ANR trace: SystemUI main thread in `BinderProxy.transact`. system_server traces show threads blocked on a monitor held by another thread |
| H3 | **CPU contention** | Background dexopt, app updates, OEM services or a misconfigured cpuset/uclamp starve SystemUI | `dumpsys cpuinfo` at ANR time shows high usage by `dex2oat`, `installd`, or OEM processes. Perfetto shows SystemUI runnable but not running (`R` state) |
| H4 | **Storage pressure** | Almost full eMMC → slow writes, fs GC, `fsync` stalls. SharedPreferences/DB writes on the main thread block | `df` shows <10–15 % free on `/data`. Long `fsync` in traces. ANR main thread in `SharedPreferencesImpl`, SQLite, or `fsync` |
| H5 | **Graphics / driver stalls** | RenderThread waits on GPU fences. HWUI or SurfaceFlinger hiccups with the PowerVR driver. Blur/heavy effects | `dumpsys gfxinfo com.android.systemui` jank counts. Perfetto RenderThread blocked in `dequeueBuffer`/fence waits. SF missed frames |
| H6 | **OEM SystemUI customisation** | Transsion additions (themes, overlays, extra panels) do heavy work on the main thread or leak memory | SystemUI PSS growing over hours (`dumpsys meminfo com.android.systemui` over time). Stack frames in non-AOSP packages |
| H8 | **Flash-backed "memory extension"** (+2 GB itelOS virtual RAM) | Swap-in becomes an eMMC read under pressure → long stalls | `/proc/swaps` shows a file/partition swap or zram `backing_dev` is set. ANR main thread in `D` state with swap-in faults. See F-001 |
| H7 | **Broadcast/service timeouts** | SystemUI receivers doing slow work. ANR type is "Broadcast of Intent" or "executing service", not input | ANR subject line in dropbox / `am_anr` event |

**Likely outcome:** a combination. On 2 GB eMMC devices, H1 + H3 together is common. RAM
pressure causes I/O, and I/O plus background CPU work turns into a 5-second main-thread
stall. This is why "add more free RAM by killing apps" often doesn't fix it.

## 5.2 Data collection procedure (works on a locked, unrooted phone)

1. **Bugreport right after an ANR.** This is the most important artefact. It includes ANR
   traces (`/data/anr`), kernel log, logcat buffers, `dumpsys` of everything, procstats
   and memory info. `dumpstate` runs privileged, so it gathers data that `adb shell` cannot.
   ```bat
   adb bugreport C:\zero\anr_%RANDOM%.zip
   ```
   You can also use Developer options → *Take bug report* on the phone right after the
   dialog appears, then share the zip to the PC.
2. **ANR history from dropbox:**
   ```bat
   adb shell dumpsys dropbox --print system_app_anr > dropbox_sysui_anr.txt
   adb shell dumpsys dropbox --print data_app_anr   > dropbox_app_anr.txt
   adb shell dumpsys dropbox --print system_server_watchdog > dropbox_watchdog.txt
   ```
3. **Event log** (kills, ANRs, process starts):
   ```bat
   adb logcat -d -b events > events.txt
   ```
   Search it for `am_anr`, `am_kill`, `am_proc_start`, `am_proc_died`, `killinfo` (lmkd).
4. **Memory and pressure snapshot:**
   ```bat
   adb shell cat /proc/meminfo /proc/pressure/memory /proc/pressure/io /proc/pressure/cpu
   adb shell cat /proc/vmstat
   adb shell dumpsys meminfo com.android.systemui
   ```
5. **Perfetto trace while reproducing.** This gives the definitive answer. The config file
   is in `tools/perfetto/zero_sysui.pbtxt` (included in this repo). Record about 30 s while opening
   the shade, switching apps and returning home:
   ```bat
   adb push zero_sysui.pbtxt /data/local/tmp/
   adb shell perfetto --txt -c /data/local/tmp/zero_sysui.pbtxt -o /data/misc/perfetto-traces/zero.pftrace
   adb pull /data/misc/perfetto-traces/zero.pftrace
   ```
   Open it in ui.perfetto.dev. Look at the SystemUI main thread's state breakdown:
   Running vs Runnable (CPU contention), Uninterruptible sleep (I/O), Sleeping in binder
   (system_server).

## 5.3 Diagnosis decision tree

```
ANR trace: SystemUI "main" thread state?
├─ Blocked in binder → look at system_server traces → lock holder? GC? OEM service?  (H2)
├─ Native / D state, file faults → refaults + PSI io high?                           (H1, H4)
├─ Runnable for long periods (Perfetto) → who owns the CPU?                          (H3)
├─ RenderThread fence/dequeue waits → gfxinfo, SF                                    (H5)
└─ Executing app code (non-AOSP package) → OEM customisation                         (H6)
```

## 5.4 Engineering a lighter, more stable System UI (Stage C)

Ordered by risk, lowest first:

1. **Start from AOSP SystemUI with Go configuration**, not Transsion's. This removes all
   OEM SystemUI code in one step and is the best test of H6.
2. **Trim features** using overlays and build flags: no blur (`supportsBlur` false), no
   unnecessary QS tiles, no media carousel, smart-space/keyguard extras disabled,
   simpler clock, fewer status-bar animations. Each removal is measured.
3. **Strict main-thread hygiene**: enable StrictMode in debug builds of ZeroUI and fix any
   disk/network access on the main thread. Move work to background executors
   (SystemUI already has a `@Background` executor via Dagger).
4. **Protect the working set:**
   - Compile SystemUI and the launcher with `speed` (full AOT) rather than
     `speed-profile`, so fewer pages are touched via the JIT/interpreter. This costs
     storage, and we will measure whether it costs RAM.
   - **Investigate** pinning SystemUI's odex/vdex with `PinnerService` (AOSP feature:
     `config_defaultPinnerServiceFiles` / pin camera & home apps). Pinning keeps code
     pages resident so they cannot be evicted. **Trade-off:** pinned memory is
     permanently unavailable to apps, so we pin only the hot part, sized from
     measurements.
5. **Fork into a "ZeroUI" only if needed.** A full rewrite is a large job and would cut us
   off from AOSP security fixes. We decide after steps 1–4 are measured (D-005).
6. **Launcher:** Launcher3 *Go* variant (AOSP `Launcher3QuickStepGo`), no widgets host
   bloat, no feed, recents kept. It gets `speed` compilation and possible pinning.

---

# PHASE 6 — Performance Engineering (2 GB RAM)

## 6.1 Where memory goes on a 2 GB Android device

We will fill this table from **your** phone (M1). Categories:

| Category | How measured |
|---|---|
| Kernel + reserved (carveouts for modem, GPU, display, TEE) | `MemTotal` vs 2048 MB; `/proc/meminfo`; dmesg reserved-memory lines (in bugreport) |
| Native daemons (surfaceflinger, audioserver, cameraserver, media, etc.) | `dumpsys meminfo` by process |
| system_server | `dumpsys meminfo system` |
| Persistent apps (SystemUI, phone, NFC, OEM persistent apps) | `dumpsys meminfo` |
| Launcher | `dumpsys meminfo <launcher>` |
| OEM background services & preinstalled apps | `dumpsys meminfo`, `dumpsys procstats --hours 24` |
| Page cache (file-backed) | `Cached`, `Active(file)`, `Inactive(file)` |
| zram (compressed anon) | `/sys/block/zram0/mm_stat` |

**Important:** on a 2 GB phone, carveouts can take a few hundred MB before Android
starts, so `MemTotal` will be well under 2048 MB. We measure it rather than guess.

## 6.2 Optimisation strategies — benefits vs disadvantages

### A. Remove resident processes (highest value, lowest risk)

| Action | Benefit | Disadvantage / risk |
|---|---|---|
| Remove OEM duplicate apps (second store, second browser, file manager duplicates, game centres, news feeds, analytics) | Removes persistent services, boot receivers and background jobs. Less RAM and CPU | Removing the wrong package can break boot or features. Every removal is tested and logged |
| Remove OEM "boosters"/background killers | They often fight lmkd and *cause* app reloads | Need to check for dependencies first |
| Fewer boot-completed receivers / sync adapters | Less post-boot thrash | Some app notifications may be delayed (by design, user-controllable) |

### B. LMKD (process kill policy)

AOSP lmkd (Android 11+) uses **PSI** to decide *when* to kill and `oom_score_adj`
(process importance) to decide *what* to kill. Key properties for our device
[VERIFIED from AOSP docs, defaults differ by `ro.config.low_ram`]:

| Property | Role | Direction for ZERO OS |
|---|---|---|
| `ro.config.low_ram` | Enables Go/low-RAM behaviour across the framework and lmkd | **Keep `true`.** Disabling it raises memory use across the framework |
| `ro.lmk.use_psi` | PSI-based detection (default true) | Keep. Needs kernel `CONFIG_PSI=y` (verify) |
| `ro.lmk.psi_partial_stall_ms` | Partial-stall threshold that counts as "medium" pressure (low-RAM default ~200 ms) | Tune: higher = fewer kills, more stall risk. Test 150–300 |
| `ro.lmk.psi_complete_stall_ms` | Full-stall threshold for "critical" pressure | Tune carefully. Critical kills can hit perceptible apps |
| `ro.lmk.thrashing_limit` / `thrashing_limit_decay` | Kills when file-cache refault ("thrashing") passes a % | **Key for H1.** Too high and the device thrashes forever (SystemUI ANRs). Too low and apps get killed too much |
| `ro.lmk.swap_free_low_percentage` | Swap-exhaustion threshold (low-RAM default 10 %) | Tune with zram size |
| `ro.lmk.swap_util_max` | Caps how much anon memory is swapped before kills are allowed | Prevents "zram full of dead apps" |
| `ro.lmk.kill_heaviest_task` | Kill the largest process within the chosen oom level | Usually true for low-RAM. Frees memory in one kill instead of several |
| `ro.lmk.filecache_min_kb`, `ro.lmk.stall_limit_critical`, `ro.lmk.direct_reclaim_threshold_ms` (newer releases) | Finer control | Check which ones the Android 14 lmkd in this build supports |

**Benefits:** more correct kills = fewer *thrash* stalls *and* fewer pointless reloads.
**Disadvantage:** these are `ro.*` properties, so they can **only be changed with a
modified system/vendor image (Stage C)**. On stock we can only observe lmkd (`killinfo`
events).

### C. ActivityManager cached-process policy

| Knob | Tool | Benefit | Risk |
|---|---|---|---|
| `max_cached_processes` (`device_config activity_manager`) | **Changeable now via ADB** (`device_config put`) on most Android 14 builds [ASSUMPTION — verify that the shell is allowed] | Limits how many cached apps AM keeps. A *lower* value reduces memory but causes more reloads. A *higher* value relies more on zram | Too low → constant cold starts (exactly what you do not want) |
| Cached-app freezer (`use_freezer`) | Default on in 14 if the kernel has the cgroup v2 freezer | Frozen apps use **no CPU**, which reduces contention (H3) | Rare app bugs with frozen state. Verify the kernel supports it |
| App compaction (`use_compaction`) | AM moves cached apps' anon pages into zram | Keeps more apps alive in less RAM | CPU cost for compression on weak cores |

**ZERO approach:** do not lower the cached limit aggressively. Instead **freeze + compact
cached apps and let zram hold them**. Background apps then cost little CPU and less real RAM.
This directly targets the brief's "switch without reloading" goal.

### D. ZRAM

| Parameter | Options | Trade-off |
|---|---|---|
| Size | AOSP low-RAM devices commonly use a large zram (e.g. 50–75 % of RAM). Actual stock value: [UNKNOWN] | Bigger = more apps kept alive. But zram pages still use real RAM (compressed), and compression costs CPU |
| Algorithm | `lz4` (fast, lower ratio), `lzo-rle`, `zstd` (better ratio, more CPU) | On A55-class cores, `lz4` usually gives the best latency. `zstd` keeps more apps. **We measure both** (launch latency vs apps kept alive) |
| `vm.swappiness` | Android typically 100 (kernels ≥5.8 allow up to 200) | Higher → reclaim anon (to zram) before file cache. **Good for H1**, because it keeps code pages resident. Costs more compression CPU |
| zram writeback to eMMC | Off / on | **Recommend off.** eMMC write latency and wear make it a likely ANR *source* on this hardware |
| MGLRU (`/sys/kernel/mm/lru_gen`) | If the kernel has it | Usually better reclaim decisions under pressure. Can only enable it if present (kernel feature) |

### E. ART / Dalvik

| Knob | Note |
|---|---|
| `dalvik.vm.heapgrowthlimit`, `heapsize`, `heapstartsize`, `heaptargetutilization`, `heapminfree/maxfree` | Go devices already use small values. We **verify stock values first**. Shrinking further causes OOM crashes in normal apps. Small gains only |
| dex2oat scheduling | **Background dexopt is a strong ANR suspect (H3).** Restrict it to charging + idle, limit dex2oat threads/cpuset (`dalvik.vm.background-dex2oat-threads`, `-cpu-set`), lower priority |
| Compiler filters | `speed` for SystemUI/launcher (responsiveness), `speed-profile` for apps, `verify` for rarely used system apps (less storage/RAM) |

### F. Scheduling & I/O

- **cpusets / uclamp / task_profiles:** make sure `top-app` and SystemUI have access to the
  fast cores and that background work is confined to the slow cores (`background`
  cpuset). OEM configs are sometimes wrong. We read `/dev/cpuset/*/cpus` to check.
- **I/O scheduler / read-ahead** for eMMC: check the stock values
  (`/sys/block/mmcblk0/queue/scheduler`, `read_ahead_kb`). Large read-ahead wastes RAM
  on a small device. Small read-ahead increases I/O operations. We measure both.
- **Storage hygiene:** keep `/data` free space comfortable. Trim on idle (`sm idle-maint run`).

### G. Graphics & animations

| Action | Benefit | Disadvantage |
|---|---|---|
| Animation scale 0.5× (not 0 — 0 breaks some app transitions) | Less GPU/CPU work per transition; feels faster | Slightly less visual polish |
| No blur/translucency in shade, recents, lock screen | Large GPU saving on GE8322 | Visual style is flatter (fits ZERO OS minimalism) |
| Static wallpaper, no live wallpapers | Avoids a persistent wallpaper process using RAM and GPU | Less customisation (user can opt in) |
| Simpler boot animation | Faster boot, less I/O | — |
| HWUI tuning (`debug.hwui.*` render-ahead, cache sizes) | Possibly fewer stalls | Must be measured. Easy to make things worse |

### H. Battery & thermal

- Keep Doze/App Standby (AOSP) fully enabled. Do not replace them with OEM killers.
- Remove OEM wakelock sources (analytics, ad SDK services, push services from preinstalled apps).
- **Never** change thermal HAL or thermal-engine limits. Thermal protection stays stock.
- Measure: overnight idle drain, `dumpsys batterystats` wakelocks, `dumpsys deviceidle`.

### I. Memory leaks & excessive allocation

- Track PSS of SystemUI, launcher and system_server over a **24 h soak**. Steady growth = leak.
- In our builds: LeakCanary in debug builds of ZeroUI/ZeroLauncher. `dumpsys meminfo --unreachable`
  for native leaks. Heap dumps with `am dumpheap`.

## 6.3 Measurement methodology

All tests: same phone, same apps installed, same data, airplane mode off, same Wi-Fi,
battery 50–90 %, screen brightness fixed, **3 min settle after boot**. Each test is repeated
**≥5 times** and we report the median and spread.

| Metric | Method | Tool / command |
|---|---|---|
| Idle memory | `MemAvailable`, used zram, process count, top-20 PSS after settle | `/proc/meminfo`, `dumpsys meminfo`, `ps -A` |
| Background process count | Count by importance | `dumpsys activity lru` |
| Cold launch time | Force-stop, drop to home, launch | `am start -W -S <pkg>/<activity>` → `TotalTime` |
| Warm/hot launch | Launch when cached | `am start -W` without `-S` |
| App-switch survival | Open fixed set of N apps (e.g. browser, WhatsApp, YouTube, Camera, Files, Settings). Cycle twice. Count *reloads* | `am_proc_start` events for already-opened apps in `logcat -b events` |
| UI jank | Pull shade 10×, open recents 10×, scroll launcher | `dumpsys gfxinfo <pkg> reset` before, then `dumpsys gfxinfo <pkg>` (janky frames %, p90/p99) |
| ANR rate | Normal-use soak for 72 h | dropbox `system_app_anr` count |
| Boot time | Power-on → `sys.boot_completed` | `logcat -b events` `boot_progress_*`, or a stopwatch from the boot logo |
| Memory pressure | PSI averages during the switch test | `/proc/pressure/memory` |
| Battery | 8 h overnight idle drain, screen off | `dumpsys batterystats`, battery % |

## 6.4 Targets

**Baseline first, targets second.** After M1 we fill in:

| Metric | Stock baseline | ZERO Lite target | ZERO OS target |
|---|---|---|---|
| Idle MemAvailable | _to measure_ | set after baseline | set after baseline |
| Running processes at idle | _to measure_ | | |
| Cold launch (median) per app | _to measure_ | | |
| Apps surviving switch test (out of N) | _to measure_ | | |
| SystemUI janky frames % | _to measure_ | | |
| SystemUI ANRs per 72 h soak | _to measure_ | | **0** (qualitative goal from your brief) |
| Overnight idle drain | _to measure_ | | |
| Boot time | _to measure_ | | |

---

# PHASE 7 — Implementation Roadmap

Each milestone has deliverables, tests and an exit criterion. **G = decision gate:** we stop
and review together.

| ID | Milestone | Deliverables | Testing / exit criteria |
|---|---|---|---|
| **M0** | Project setup | This repo, docs, decision log, task tracker, collection script, Perfetto config | ✅ Done (docs and scripts only; scripts not yet run on the device) |
| **M1** | Device identification & baseline (read-only) | Filled-in hardware table (chipset, board, kernel, partitions, variant). Baseline dataset (§6.3). First ANR bugreports | All `[UNKNOWN]` items in §1.1 resolved. Baseline repeated ≥5× |
| **M2** | System UI root-cause analysis | Perfetto config. Analysis report mapping evidence to H1–H7 | A root cause backed by trace evidence. Not a guess |
| **M3** | **ZERO OS Lite** (no unlock) | Documented, reversible ADB debloat list. `device_config`/settings profile. Lightweight launcher choice. Restore script | Re-run the baseline suite. No broken calls/SMS/notifications. Every change reversible with `cmd package install-existing` |
| **M4 — G1** | Safety net & unlock feasibility | Variant confirmed. Matching PAC found and its contents checked. SPD tool connects in download mode (read only). **Device-unique partitions backed up** (if the tool can read them). Read-only unlock investigation (`fastboot` state, `get_identifier_token` behaviour, BROM exploit chip support) | **GO/NO-GO.** NO-GO → ZERO OS Lite is the product, and we keep watching for unlock methods. GO → M5. *Any write action needs your explicit approval* |
| **M5** | Unlock + first boot of a GSI | Unlocked bootloader (with your approval). Try a prebuilt AOSP 14 GSI via **DSU** first (no permanent flash), then flash if stable. Hardware validation matrix v1 | Matrix: touch, display/brightness, Wi-Fi, cellular voice/data/SMS, SIM, BT, audio/mic, camera, GPS, USB/MTP, sensors, charging, suspend/resume |
| **M6** | Build infrastructure | Cloud build VM recipe, repo manifest, first self-built system image (unmodified base) | Reproducible build from a clean VM. Boots and passes matrix v1 |
| **M7** | ZERO OS base | Removal of all non-essential packages. `vendor/zero` product config. 2 GB profile. AOSP Go SystemUI + Launcher3Go | Baseline suite vs stock. Matrix passes. 24 h soak without crash |
| **M8** | Memory policy | lmkd/zram/swappiness/freezer/compaction/dexopt settings, each A/B tested and recorded | Each change shows a measured improvement or is reverted. Switch-test and ANR soak results |
| **M9 — G2** | System UI engineering | Overlay-trimmed SystemUI, main-thread fixes, pinning experiment. Decision on full ZeroUI fork | 72 h soak: target 0 SystemUI ANRs. Jank metrics vs baseline |
| **M10** | Kernel (optional) | If GKI KMI matches: rebuilt kernel with tuned config (MGLRU, zram algos, schedutil settings) | Stock vendor modules load. Matrix passes. No regressions |
| **M11** | Release engineering | Signed builds (our own keys), OTA or flashable package, update/security-patch process, user install & restore guide | Clean-install and restore-to-stock tested end-to-end |
| **M12** | Portability | RAM-tier profiles, device-onboarding checklist from what we learned | Second device feasibility study uses the checklist |

**Rule for every milestone:** no write to the device (flash, unlock, erase, partition write)
without (1) a written plan explaining what changes, (2) a verified way back, and (3) your
explicit approval.

---

# PHASE 8 — First Practical Tasks

Everything in this phase is **read-only**. Nothing here changes the phone, except that
enabling USB debugging is a setting you can turn off again.

## Task 1 — Prepare (Windows)

1. Install Platform-Tools (§4.2) and enable USB debugging.
2. Connect the phone, accept the "Allow USB debugging" prompt, then run:
   ```bat
   adb devices
   ```
   **Expected:** one line ending in `device`. `unauthorized` = accept the prompt on the phone.

## Task 2 — Run the automated collection script

From this repo: `tools/windows/zero_collect_baseline.bat`. It runs **only read commands**
(getprop, dumpsys, /proc reads, logcat dump, bugreport) and saves everything to a
timestamped folder. Run it:
- **Run A:** 3 minutes after a fresh reboot, phone untouched (idle baseline).
- **Run B:** right after a "System UI isn't responding" dialog appears (ANR capture).

```bat
cd path\to\ItelOS\tools\windows
zero_collect_baseline.bat idle_after_boot
zero_collect_baseline.bat after_sysui_anr
```

## Task 3 — Key identification commands (also inside the script; listed here so you can see what they do)

| Command | What it tells us |
|---|---|
| `adb shell getprop ro.product.model` / `ro.product.device` / `ro.build.fingerprint` | Exact variant (A667L vs A667LP) and build, needed to pick matching firmware |
| `adb shell getprop ro.board.platform` and `ro.hardware` | Unisoc platform codename, which tells us what the T603 really is internally |
| `adb shell uname -r` and `cat /proc/version` | Kernel version, and whether it is GKI (e.g. `5.15.x-android14-...`) |
| `adb shell getprop ro.boot.dynamic_partitions` / `ro.virtual_ab.enabled` / `ro.boot.slot_suffix` | Partition model (super, A/B, Virtual A/B) |
| `adb shell getprop ro.treble.enabled` | Treble/GSI support |
| `adb shell getprop ro.boot.verifiedbootstate` / `ro.boot.flash.locked` / `ro.oem_unlock_supported` | Bootloader/AVB state, and whether OEM unlock is supported at all |
| `adb shell getprop sys.oem_unlock_allowed` | Whether the *OEM unlocking* toggle is currently on (we only read it) |
| `adb shell cat /proc/cpuinfo` and `ls /sys/devices/system/cpu/cpufreq/` | Real CPU layout (resolves the source conflict) |
| `adb shell cat /proc/meminfo` | `MemTotal` (how much of 2 GB Android actually gets) |
| `adb shell cat /proc/swaps` and `/sys/block/zram0/*` | Current zram size and algorithm |
| `adb shell getprop | findstr lmk` | Current lmkd tuning |
| `adb shell getprop | findstr dalvik` | Current ART heap configuration |
| `adb shell ls /sys/kernel/mm/lru_gen` | Whether MGLRU exists |
| `adb shell cat /proc/pressure/memory` | Whether PSI is enabled (needed by lmkd) |
| `adb shell ls -l /dev/block/by-name` | Partition names (may be permission-denied on a locked phone; then we read them from the PAC) |
| `adb shell pm list packages -f -s` | All system packages and their partition, the starting point for the debloat list |

## Task 4 — Look but don't touch: bootloader state

1. Open Developer options and **look** at whether an *OEM unlocking* toggle exists and
   whether it is greyed out. **Do not change it.** Take a screenshot.
2. **Do not run `fastboot flashing unlock` or any `oem` command yet.** Fastboot probing
   is part of M4, once the safety net exists. Some Unisoc bootloaders wipe data on unlock
   attempts, and entering fastboot mode on some itel units needs specific key
   combinations that we will confirm first.

## Task 5 — Firmware research (no download yet)

1. Note your exact `ro.build.display.id` (e.g. `A667L-...-V1xxx`), Settings → About →
   *Build number* and the sticker under the battery/box (model, variant).
2. We will then search for a PAC matching **that exact build**. Do not download firmware
   from random sites yet. We'll choose the source together and check its contents in WSL.

## Task 6 — GPL request (free; can run in parallel)

Ask Transsion/itel for the kernel source of the A667L for your exact build number. Under the
GPL v2 they are required to provide it. Use their official support channel (itel/Carlcare
support or Transsion's open-source contact). Ask for: "Linux kernel source code (GPL) for
itel A50 A667L, build <your build number>".

## Task 7 — Send me back

1. The output folder from **Run A** (or at minimum: `getprop.txt`, `meminfo.txt`,
   `kernel.txt`, `zram.txt`, `packages_system.txt`, `dumpsys_meminfo.txt`).
2. The **Run B** bugreport, or the ANR-related files from it
   (`FS/data/anr/*`, and the "VM TRACES AT LAST ANR" section).
3. Screenshot of Developer options (OEM unlocking row).
4. Answers: How often does the System UI ANR happen? What were you doing (opening the
   shade, switching apps, after boot, while charging, after an app update)? How full is
   storage (Settings → Storage)?

**Privacy:** bugreports contain personal data (accounts, Wi-Fi names, phone numbers,
IMEI). Before uploading anywhere public, remove them or share only the specific files
listed above. **Do not commit them to the GitHub repo.** `.gitignore` already excludes the
output folder.

---

## Sources

- GSMArena — itel A50 specifications: https://m.gsmarena.com/itel_a50-13183.php
- Beebom — itel A50 specs: https://gadgets.beebom.com/mobile/itel-a50?view=specs
- Kimovil — itel A50 technical sheet: https://www.kimovil.com/en/where-to-buy-itel-a50
- 91mobiles — itel A50 specs: https://www.91mobiles.com/itel-a50-price-in-india?ty=specs
- Wikipedia — itel A50: https://en.wikipedia.org/wiki/Itel_A50
- iFixit — itel A50 (model numbers A667L/A667LP): https://www.ifixit.com/Device/Itel_A50
- unite4buy — Unisoc T603: https://unite4buy.com/cpu/UNISOC-T603/
- postmarketOS — Unisoc T606/T616 (UMS9230): https://wiki.postmarketos.org/wiki/Unisoc_Tiger_T606
- firmwarefile.com — A667L stock ROM listings (unofficial): https://firmwarefile.com/itel-a50-a667l
- Hovatek forum — Unisoc identifier-token unlock reports: https://www.hovatek.com/forum/post-197192.html , https://www.hovatek.com/forum/post-239983.html
- Hovatek forum — Research vs Upgrade Download tool guidance: https://www.hovatek.com/forum/thread-49795.html
- TomKing062 — CVE-2022-38694 unlock tooling: https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader
- NCC Group — Unisoc ROM vulnerabilities: https://nccgroup.com/research-blog/there-s-another-hole-in-your-soc-unisoc-rom-vulnerabilities
- NVD — CVE-2022-38691: https://nvd.nist.gov/vuln/detail/CVE-2022-38691
- Evolution-X — itel S666LN device tree: https://git.evolution-x.org/Evolution-X-Devices/device_itel_S666LN
- AOSP — Low memory killer daemon (lmkd): https://source.android.com/docs/core/perf/lmkd
- UNISOC/itel Android 14 Go reference phone (T606) press release: https://prnewswire.com/apac/news-releases/unisoc-and-itel-partner-to-create-the-benchmark-reference-smartphone-for-android-14-go-edition-301941406.html
