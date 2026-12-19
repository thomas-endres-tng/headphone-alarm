---
theme: default
title: Headphone Alarm – User Manual
info: |
  User manual for Headphone Alarm, the iOS alarm clock that rings only through your headphones.
colorSchema: dark
class: text-center
transition: slide-left
---

<img src="/icon.png" class="mx-auto w-36 rounded-3xl shadow-xl" />

# Headphone Alarm

The iPhone Clock you know — Alarms, Stopwatch, Timers — but only **you** hear it.

<div class="opacity-60 mt-8">User Manual · Version 1.0 · iOS 26</div>

---
layout: two-cols
layoutClass: gap-12
---

# What is it?

Headphone Alarm works **exactly like Apple's Clock app** — Alarms, Stopwatch and Timers:

- same tabs, lists, toggles, editors and round buttons
- alarms and timers ring on the Lock Screen, breaking through Silent mode and Focus
- Stop / Snooze / Repeat from the Lock Screen and Dynamic Island

**One difference:** alarm and timer sounds play **only on the devices you tick** —
by default any headphones, so your partner keeps sleeping.
Want a backup? Also tick a Bluetooth speaker or the **iPhone Speaker** in Settings.

::right::

<img src="/screens/list.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---

# Before your first night

1. **Allow alarms and notifications** — iOS asks once for each → tap **Allow** both times.
   The notification gives you Stop/Snooze on the Lock Screen while the alarm plays in your headphones.
2. **Connect your devices once** while the app is open, so it learns them
   (AirPods, Bluetooth headphones or speakers, wired, USB-C, AirPlay).
3. **Tick your alarm devices** in ⚙︎ Settings — as many as you like (default: *Any Headphones*).
4. **Choose what happens if none of them is active**: *Vibrate Only* or *Do Nothing*.
5. **Don't swipe the app away** in the App Switcher (see "Good to know").

<div class="mt-8 p-4 rounded-xl bg-orange-500/15">
💡 Tap <b>Play Test Sound</b> in Settings to check everything before going to bed.
</div>

---
layout: two-cols
layoutClass: gap-12
---

# The start screen

Just like the Clock app, the bottom tab bar switches between:

| Tab | |
|---|---|
| ⏰ **Alarms** | your alarms |
| ⏱ **Stopwatch** | stopwatch with laps |
| ⏲ **Timers** | one or more countdown timers |

- The app **reopens on the tab you used last** (the very first time: *Alarms*).
- Switching tabs never stops anything — a running stopwatch or timer keeps going.
- When an alarm or timer rings, its screen appears **on top of every tab**.

::right::

<img src="/screens/list.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---
layout: two-cols
layoutClass: gap-12
---

# The alarm list

- **+** (top right) adds an alarm
- **Toggle** switches an alarm on or off
- **Tap a row** to edit it
- **Swipe left** → *Delete*
- **Edit** (top left) shows delete buttons for all rows
- **⚙︎** opens the headphone settings

Rows are sorted by time. The line below the time shows the label and how
it repeats, e.g. *Wake Up, weekdays*. Switched-off alarms are dimmed.

::right::

<img src="/screens/list.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---
layout: two-cols
layoutClass: gap-12
---

# Adding & editing an alarm

| Field | What it does |
|---|---|
| **Time wheel** | Hour and minute (12/24 h follows your iPhone) |
| **Repeat** | Pick days: *Never*, *Weekdays*, *Weekends*, *Every day*, or any mix |
| **Label** | Name shown when it rings (empty = "Alarm") |
| **Sound** | One of six tones, or *None* (vibrate only) |
| **Snooze** | On/off; **Snooze Duration** 1–15 min (default 9) |

Tap **Save** — the alarm is switched on.
In *Edit Alarm* you'll also find **Delete Alarm**.

::right::

<img src="/screens/editor.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---

# Sounds

Six original tones are included: **Beacon** (default), **Chimes**, **Classic**,
**Harp**, **Pulse**, **Sunrise** — plus **None**.

- Tapping a tone **previews it on the active device — if you ticked it**.
- Otherwise the preview stays **silent**.
- *None* = the phone vibrates instead of playing a tone.

<div class="mt-6 opacity-70">
Apple's built-in ringtones (Radar, Opening …) can't be used by third-party apps,
which is why Headphone Alarm brings its own.
</div>

---
layout: two-cols
layoutClass: gap-12
---

# When the alarm rings

What you see depends on where the sound goes:
- **Sound on a ticked device** (e.g. AirPods): iOS's own alarm screen would force the
  speaker, so the app takes over within a second. You get a **Lock Screen notification**:
  **press and hold** it for **Snooze** / **Stop** (works while locked); a normal tap opens the app.
- **Vibrate Only:** the familiar full-screen iOS alarm with **Stop** and **Snooze**.

| Situation | What happens |
|---|---|
| Active device is ticked (headphones, speaker, …) | Tone plays **on that device** |
| Active device not ticked, *Vibrate Only* | iPhone **vibrates**, no sound |
| Active device not ticked, *Do Nothing* | **Nothing** — alarm is dismissed silently |
| Sound set to *None* | iPhone vibrates |

Other audio (music, podcasts) is lowered while the alarm rings.
It stops automatically after **15 minutes**.

::right::

<img src="/screens/ringing.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---

# Stop, Snooze, and one-time alarms

- **Stop** ends the alarm immediately.
  - A **one-time** alarm switches itself **off** afterwards.
  - A **repeating** alarm stays on and rings on the next selected day.
- **Snooze** pauses it for the snooze duration (default 9 min).
  A countdown shows on the Lock Screen / Dynamic Island.
  When it rings again, the headphone check is done **again**.
- When the app is open you see the same Stop / Snooze screen inside the app.

---
layout: two-cols
layoutClass: gap-12
---

# Devices change while ringing?

Normally iOS moves audio to the speaker when headphones disconnect.
**Headphone Alarm stops the sound instantly instead** and checks the new device:

- ticked (e.g. *iPhone Speaker*) → the tone continues there
- not ticked → your fallback: *Vibrate Only* or *Do Nothing* (Stop/Snooze still available)

Reconnect ticked headphones while it's still ringing → the tone comes back
**in the headphones**.

::right::

<img src="/screens/ringing-vibrate.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---
layout: two-cols
layoutClass: gap-12
---

# Settings: alarm devices

Open with **⚙︎** on the alarm list.

**Alarm Devices** — tick **any number** of devices:
- **Any Headphones** — any wired, Bluetooth or USB headphones.
- **iPhone Speaker** — always listed; tick it as a loud backup.
- **Remembered devices** — headphones, Bluetooth speakers, AirPlay, CarPlay …
- Ticking a specific headphone unticks *Any Headphones*; unticking everything returns to it.
- The alarm plays on the device iOS is **currently** using, if it's ticked.
- Swipe a device → **Forget** removes it.

**Right Now** shows where an alarm would play at this moment and offers **Play Test Sound** (3 s).

::right::

<img src="/screens/settings.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---

# Settings: alarm volume

One **Alarm Volume** slider (5–100 %) for all alarms and timers — like *Ringtone & Alerts* on the iPhone:

- The alarm sounds at this volume **no matter how loud your music was** before.
- Releasing the slider plays a short **preview** on the active (ticked) device.
- Falling asleep with a **low volume** is fine: when the alarm rings, the app raises the volume
  to the alarm volume and **sets it back** after Stop/Snooze.
- Previews never change your volume.

| Alarm volume | Your volume | Alarm plays at | Afterwards |
|---|---|---|---|
| 30 % | 60 % | **30 %** | 60 % |
| 100 % | 15 % | **100 %** | back to 15 % |

<div class="mt-4 opacity-70 text-sm">
iOS has no official way for apps to change the volume; Headphone Alarm uses a workaround. If a
future iOS blocks it, the app amplifies the tone itself instead (up to 4×).
</div>

---
layout: two-cols
layoutClass: gap-12
---

# Settings: no selected device

Choose what should happen when an alarm **or timer** goes off and the active
device is **not** ticked:

- **Vibrate Only** (default) — the iPhone vibrates until you stop, snooze or repeat.
- **Do Nothing** — no sound, no vibration; the alarm / timer is dismissed.

Unticked devices **never** make a sound. To use the speaker as a backup, tick
*iPhone Speaker* in *Alarm Devices* (plays at media volume).

<div class="mt-6 p-4 rounded-xl bg-orange-500/15">
🎧 Tip: Bluetooth speakers look like headphones to iOS, so *Any Headphones*
includes them. Own one? Untick *Any Headphones* and tick your exact devices.
</div>

::right::

<img src="/screens/settings-speaker.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---

# Good to know

<div class="grid grid-cols-2 gap-6 mt-4">
<div class="p-4 rounded-xl bg-white/5">

### 📱 Keep the app in the App Switcher
iOS only lets a *running* app play audio. If you swipe Headphone Alarm away,
alarms and timers still appear on the Lock Screen — but **silently**.
Just leave it in the background.

</div>
<div class="p-4 rounded-xl bg-white/5">

### 🎧 iOS chooses the active device
If several devices are connected, iOS uses one of them (usually the last connected).
Only that one is used — switch it in Control Center before going to sleep.

</div>
<div class="p-4 rounded-xl bg-white/5">

### 🔋 Battery
While an alarm is on or a timer is running, a silent audio session keeps the app
alive. Its impact is small; it stops when nothing needs it.

</div>
<div class="p-4 rounded-xl bg-white/5">

### 🔕 Silent mode & Focus
Like the stock alarm, alarms show up even in Silent mode and Focus.

</div>
</div>

---
layout: two-cols
layoutClass: gap-12
---

# Stopwatch

- **Start** (green) / **Stop** (red) on the right.
- **Lap** on the left while running; **Reset** when stopped.
- Laps are listed newest first; the counting lap is on top.
- With two or more finished laps, the **fastest is green** and the **slowest red**.
- **Swipe the time** left to see the analog dial (seconds hand + minutes sub-dial).

The stopwatch keeps running in the background — even if the app is closed
or the iPhone restarts the app.

::right::

<img src="/screens/stopwatch.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---
layout: two-cols
layoutClass: gap-12
---

# Timers

1. Turn the **hours / min / sec** wheels (default 15 min).
2. Optional: **Label** and **When Timer Ends** (sound; previews only in headphones).
3. Tap **Start**. The grey **Cancel** stops the timer you started last.

**Running timers** appear at the top — soonest first:
- orange ⏸ pauses, green ▶ resumes (the ring shows what's left)
- swipe left → **Delete** cancels a timer
- start as many timers as you like

**Recents** lists your last timers — tap ▶ to start one again.

::right::

<img src="/screens/timers.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---
layout: two-cols
layoutClass: gap-12
---

# When a timer ends

Like alarms: a Lock Screen notification with **Repeat** and **Stop** when it plays on a
ticked device, or the iOS timer alert when it only vibrates:

- **Stop** ends it and removes the timer.
- **Repeat** starts the same duration again.

The sound follows **the same headphone rules as alarms**:

| Situation | What happens |
|---|---|
| Active device ticked | sound on that device |
| not ticked, *Vibrate Only* | iPhone vibrates |
| not ticked, *Do Nothing* | silent; timer is removed |

While a timer runs, the countdown is shown on the Lock Screen and in the Dynamic Island.

::right::

<img src="/screens/timer-ringing.png" class="h-110 mx-auto rounded-3xl border border-gray-700" />

---

# Troubleshooting

| Problem | Fix |
|---|---|
| Banner *"Alarms are turned off"* | Tap **Open Settings** → allow Alarms for Headphone Alarm |
| Alarm appeared but no sound | App was swiped away, or the active device isn't ticked — check **Settings › Right Now** |
| My device is not listed | Connect it once while the app is open |
| Ticked speaker connected, but it vibrated | iOS was playing on another (unticked) device — switch in Control Center |
| Warning *"Audio could not be activated"* | Another app is blocking audio; reopen the app |
| Preview is silent | The active device isn't ticked — by design |
| Alarm too quiet | Check *Settings › Alarm Volume*. If the log says "volume workaround unavailable", iOS blocked raising the volume — turn it up before bed |
| No Stop/Snooze on the Lock Screen | **Press and hold** the notification; if there is none, notifications for Headphone Alarm are off — *Settings › Notifications* |
| Timer ended but no sound | Same as alarms: check the ticked devices and that the app wasn't swiped away |

---
layout: center
class: text-center
---

# Sleep well 🎧

Headphone Alarm · only you hear it.
