# ZERO OS — Technical Decision Log

Format: each decision has an ID, status (Proposed / Accepted / Rejected / Superseded),
context, decision and consequences. Proposed decisions need your review.

---

### D-001 — Primary technical route: AOSP-built system image on stock vendor
- **Status:** Proposed (needs review)
- **Context:** No device tree, kernel source or custom recovery exists for the A667L. The
  device launched on Android 14, so Treble/GSI compatibility is required.
- **Decision:** Build ZERO OS as a `system`/`system_ext`/`product` image from AOSP 14 source,
  running on the stock `vendor`/`odm`/kernel/firmware. Move to a full device tree later
  if kernel source becomes available.
- **Consequences:** Hardware support comes from stock vendor binaries. We control everything
  above the Treble line. **Depends on the bootloader unlocking (D-002).**

### D-002 — Bootloader unlock is a GO/NO-GO gate (G1, milestone M4)
- **Status:** Proposed
- **Context:** Unisoc phones need a vendor-signed unlock token. Public methods are reported to
  fail on several itel models. BootROM-exploit support for the T603 is unconfirmed.
- **Decision:** Investigate read-only first. No unlock attempt until the safety net
  (matching PAC, NV backups, tested download-mode connection) is in place and you approve.
- **Consequences:** If NO-GO, ZERO OS Lite (no-root optimisation) becomes the deliverable for
  this device.

### D-003 — Android version and source base
- **Status:** Partially decided
- **Decision:** Android 14, matching the stock vendor. Base choice between AOSP 14 + TrebleDroid
  patches and LineageOS 21 is **deferred to M5**.

### D-004 — Memory policy philosophy
- **Status:** Proposed
- **Decision:** Use and tune AOSP's mechanisms (lmkd/PSI, cached-app freezer, compaction,
  zram, Go configs). No custom "RAM booster" daemon. Keep `ro.config.low_ram=true`. Prefer
  freezing + compressing cached apps over lowering the cached-process limit.
- **Consequences:** Fewer app reloads and less background CPU use. Every change is A/B measured.

### D-005 — System UI strategy
- **Status:** Proposed
- **Decision:** Start from AOSP SystemUI (Go config) + overlays + main-thread fixes. Decide on
  a full "ZeroUI" fork only after measurements (gate G2, M9).

### D-006 — Never-modify list
- **Status:** Accepted (safety rule)
- **Decision:** Boot chain (`splloader`, `uboot`, `sml`, `trustos`, `teecfg`), modem firmware
  and device-unique NV partitions (`prodnv`, `miscdata`, `l_fixnv*`, `l_runtimenv*`) are never
  written by ZERO OS tooling. Thermal limits stay stock.

### D-007 — Data handling
- **Status:** Accepted
- **Decision:** Bugreports, partition dumps and anything with an IMEI or personal data are never
  committed to the repository.
