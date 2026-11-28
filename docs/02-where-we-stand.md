# ZERO OS — Where We Stand (status briefing, 2026-11-28)

A short summary of the feasibility study (`01-feasibility-study-and-roadmap.md`) plus the first
on-device findings (F-001). Nothing has been built or flashed yet.

## 1. What we know for sure

- Phone: itel A50, **A667L**, Unisoc T603, 2 GB RAM, 64 GB eMMC, 720×1612.
- Software: Android 14 Go, itelOS V14.0.1, build `A667L-SQ373FGIJ-UGo-OP-240829V1477`.
- Storage 32 % used. Running out of storage is **not** the cause of the freezes.
- Memory extension (flash "virtual RAM") is **off**, so it is not the cause either.
- At idle, about 650 MB of RAM was free. The phone is not constantly out of memory.
- WhatsApp and Telegram background processes had been **killed** ("Restarting").
- itel background services run all the time (Phoenix, Battery lab, Uxdetector, and probably more).
- The **OEM unlocking** switch exists and is not greyed out.
- The screen is cracked. Touch still works.

## 2. What we have concluded

1. **One question decides the project: can the bootloader be unlocked?**
   The switch exists, which is a good sign. But Unisoc phones often also need a code signed by the
   manufacturer, and several itel owners report the unlock being refused. We find out on the laptop,
   in a careful order, *after* we have backups.
2. **If it unlocks, a real ZERO OS is achievable.** We build our own Android 14 system from source and
   keep itel's hardware drivers (camera, Wi-Fi, modem, GPU). We don't need to port Android from scratch.
3. **If it doesn't unlock, ZERO OS Lite is what we can achieve.** We clean up and tune itelOS over USB,
   without root. That still helps, but it can't change itelOS's core, its memory killer or System UI.
4. **The freezes are probably not just "not enough RAM".** Storage space and the memory extension
   are ruled out. The remaining suspects are slow storage reads when memory gets tight, CPU being used
   by background jobs (app optimisation, itel services), slow responses from Android's core
   processes, itel's own System UI changes, or the graphics driver. One bug report taken during a
   freeze will narrow this down a lot.

## 3. What each path gives you compared to today

| | Today (stock itelOS) | ZERO OS Lite (no unlock) | ZERO OS (unlocked) |
|---|---|---|---|
| itel apps & services | All running | Most removed for your user (still take storage) | Not in the system at all |
| Ads / tracking (Phoenix etc.) | Present | Mostly removable | Gone |
| Memory killer, swap, ART tuning | itel's settings | **Can't change** | Fully tuned for 2 GB |
| Messengers killed in background | Yes | Partly fixable (battery exemptions, fewer competing services) | Fixable at the policy level |
| System UI | itel's version | **Can't change the code** | Clean, lighter Android System UI |
| Launcher / recents | itel launcher | Can switch to a lighter launcher | Our lightweight launcher |
| Animations | Default | Reduced | Reduced and simplified at the source |
| Updates from itel | Yes | Yes | **No.** We maintain it ourselves |
| Banking / Google Pay | Works | Works | **May stop working** (unlocked bootloader) |
| Google apps | Included | Included | **Not included** (no Google, microG, or you install them) |
| Risk to the phone | — | Very low, fully reversible | Medium, managed with backups |

**About improvements:** I won't promise numbers. Once we have measured your phone we'll set targets.
What I can say: if the freezes are caused by software (itel services, background jobs, System UI
code, memory policy), ZERO OS can fix most of it. If they are caused by the storage chip's speed,
we can make freezes much less frequent but can't remove the hardware limit.

## 4. Limitations

**Hardware (can't be fixed by software):**
- 2 GB RAM. We reduce waste. We can't add memory.
- eMMC storage is much slower than modern UFS. Loading apps and reading back memory is slow.
- The T603 CPU and PowerVR GE8322 GPU are entry-level. Heavy apps and games will always struggle.
- Cracked screen. If touch starts failing, it can look like a software problem and confuse testing,
  and a dead touchscreen in the middle of a setup step makes recovery harder. Worth knowing before we flash.
- Only one phone, which is also your daily phone. Any risky step puts your main phone at risk.
  **Recommendation:** if affordable, get a second (even used/cracked) A667L for development.

**Vendor/software (can be worked around, not removed):**
- Bootloader may refuse to unlock. That is the biggest single limit.
- No kernel source published yet. We use itel's kernel as-is until we get the source or a matching
  open kernel. The GPL request helps.
- Hardware drivers are closed source. If a driver has a bug, we work around it; we can't fix it inside.
- We stay on Android 14 to match the drivers. A newer Android may be possible later, but it is not guaranteed.
- Security patches: we can update the Android system part, but itel's drivers/kernel only get fixes
  when itel provides them.
- Only unofficial firmware copies exist online, and so far only an older build (V1390, not your V1477).
  We need a trusted, matching copy before any risky step.

## 5. Problems we expect, and how we handle each

| Problem | How we'd know | What we do |
|---|---|---|
| Bootloader refuses to unlock | fastboot error | Stop. Deliver ZERO OS Lite. Keep watching for a safe unlock method |
| Phone stuck at the logo after a flash | Doesn't boot | Restore stock images via fastboot, or full stock firmware via the Unisoc download tool (needs the matching firmware, checked beforehand) |
| Lost IMEI / no mobile signal | No network, IMEI blank | Restore the backups of the phone's calibration partitions, taken *before* anything is changed. That is why those backups are mandatory |
| Camera not working on our build | Camera app crashes | Use itel's camera libraries with the right settings. Fall back to a basic camera app. Usually the hardest part on these ports |
| 4G calling (VoLTE) not working | Calls drop to 2G/3G or fail | Known IMS fixes from the Treble community. If it can't be fixed, it's a documented limitation |
| Brightness, vibration, sensors behave oddly | Testing checklist | Configuration overlays. These are normally easy |
| Battery drain | Overnight test | Find the cause in battery stats. Remove the service or fix its wakelock |
| Freezes continue on clean ZERO OS | Freeze diary + traces | Points to driver/kernel/storage. Then tune memory/I/O, keep System UI code in RAM, cut background jobs |
| Apps still reload too often | App-switch test | Tune the memory killer and compression. Freeze background apps instead of killing them |
| Build fails / laptop too weak | Build errors, out of memory | Use a rented cloud Linux machine only while building |

## 6. The plan, in order

1. **Laptop, read-only (about 1 hour of your time).** Run the collection script once at idle and once
   right after a freeze. Nothing on the phone changes. → I fill in the real hardware facts and the baseline.
2. **Root cause of the freezes.** I analyse the bug report and traces and tell you what's actually happening.
3. **ZERO OS Lite.** Reversible cleanup and tuning on itelOS. Immediate relief, and it shows what helps.
4. **Safety net.** Find a matching firmware copy, confirm the download tool can talk to the phone,
   and back up the calibration partitions.
5. **Decision point: unlock or not.** Only with your explicit approval.
6. **If unlocked:** test a ready-made Android 14 system first, then build ZERO OS from source, check every
   hardware function, then tune memory and System UI and measure everything against today's baseline.

## 7. What you can do while away from the laptop

- Keep the freeze diary (time, what you were doing).
- Take a bug report right after the next freeze (Developer options → Take bug report).
- Send Transsion the kernel source (GPL) request.
- Decide whether a second development phone is an option.
