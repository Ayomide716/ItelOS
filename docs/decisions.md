# ZERO OS — Technical Decision Log

Format: each decision has an ID, status (Proposed / Accepted / Rejected / Superseded),
context, decision and consequences. Proposed decisions need your review.

---

### D-001 — Primary technical route: AOSP-built system image on stock vendor
- **Status:** Accepted as the long-term direction (2026-11-28), subject to gate G1 (D-002)
- **Context:** No device tree, kernel source or custom recovery exists for the A667L. The
  device launched on Android 14, so Treble/GSI compatibility is required.
- **Decision:** Build ZERO OS as a `system`/`system_ext`/`product` image from AOSP 14 source,
  running on the stock `vendor`/`odm`/kernel/firmware. Move to a full device tree later
  if kernel source becomes available.
- **Consequences:** Hardware support comes from stock vendor binaries. We control everything
  above the Treble line. **Depends on the bootloader unlocking (D-002).**

### D-002 — Bootloader unlock is a GO/NO-GO gate (G1, milestone M4)
- **Status:** Accepted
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

### D-008 — Phase 1 is strictly read-only; approval protocol
- **Status:** Accepted (project owner, 2026-11-28)
- **Decision:** Until the Phase 1 investigation is complete, nothing on the phone is modified. Any step
  that reboots the phone or enters fastboot/download mode is explained (what, why, risk, way back)
  and needs explicit approval. Every later modification is proposed in writing with purpose, risk
  and undo before approval is requested.

### D-009 — Notification-safe, non-aggressive memory policy
- **Status:** Accepted (project owner, 2026-11-28)
- **Decision:** No aggressive process killing, no lowering of cached-app limits to "free RAM", no task
  killers. Messaging/notifications, calls, SMS, data and multitasking stability take priority over
  free-RAM numbers. Applies to ZERO OS Lite and the full ZERO OS.

### D-010 — Sequence: ZERO OS Lite + safety net first, full ZERO OS remains the goal
- **Status:** Accepted (project owner, 2026-11-28)
- **Decision:** Phase 1 (read-only investigation) → Phase 2 (ZERO OS Lite, reversible) and the safety net →
  unlock gate (G1) → full custom ZERO OS (D-001). The long-term goal is unchanged.

### D-011 — No firmware restoration or calibration-partition operation before verification
- **Status:** Accepted (project owner, 2026-11-28)
- **Decision:** No download-mode connection, partition read/backup, firmware flash or restoration
  until (1) the exact V1477 firmware is verified against the phone's build and (2) the written recovery
  procedure is reviewed and approved.

### D-012 — Diagnostic tool safety standard
- **Status:** Accepted (project owner, 2026-11-28)
- **Decision:** Diagnostic tools may only use the commands in `docs/04-command-safety-register.md`.
  The benchmark uses system apps only (deny list for personal/communication apps), `am kill` instead of
  force-stop, and aborts on active calls or a locked screen. Messenger behaviour is measured passively
  from process-exit evidence (ApplicationExitInfo, am_kill/killinfo events, force-stop caller lines).
  An app being absent from memory is not treated as proof that itel killed it.
- **Output:** organised as `zero_output/YYYY-MM-DD/HHMMSS_<type>_<label>/` with `manifest.txt`, plus `zero_output/index.csv`.

### D-013 — Benchmark fails closed; honest launch labelling; protected exports
- **Status:** Accepted (project owner, 2026-11-28)
- **Decision:** The benchmark runs only if screen-awake, unlocked and no-SIM-call are each *positively*
  confirmed before every launch. Unknown = abort. A check-only mode verifies detection on itelOS first.
  Test apps must be verified system packages (`pm list packages -s`), not merely off the deny list; the
  launcher, System UI and phone are protected. `am kill` launches are labelled RESTART (not true cold
  starts). Exports go to a folder restricted to the owner's Windows account; only a redacted `share\`
  subset is sent for analysis; missing interfaces are labelled, never shown as zero.
