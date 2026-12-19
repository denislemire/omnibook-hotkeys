# HP OmniBook hotkeys for FreeBSD

FreeBSD hotkey support for the HP OmniBook 5 16-ba1xxx (SKU `B8MX7UA#ABL`).
The build sequence below targets 15.2-STABLE. The [programmable key guide](docs/programmable-key.md) also covers 16-CURRENT.

| Control | What it does | Implementation |
| --- | --- | --- |
| Programmable F12 | Sends `KEY_PROG2` for a configurable shortcut. The optional GNOME binding opens Console. Fn + F12 keeps ordinary F12. | [Driver patches and GNOME setup](docs/programmable-key.md) |
| Display brightness | Raises or lowers the internal Intel panel by five percentage points per press, including outside GNOME. | [HP ACPI and backlight patch](patches/omnibook-acpi-hp.patch) |
| GNOME display brightness | Quick Settings controls the panel and follows hardware-key changes. | [Mutter and Shell patches and build instructions](docs/gnome-brightness.md) |
| Microphone mute | Sends `KEY_MICMUTE` so GNOME can toggle capture. | [AT keyboard patch](patches/omnibook-micmute-key.patch) |
| Microphone-key LED | Lights when PulseAudio mutes the built-in microphone, including through GNOME Settings. | [HDA LED patch](patches/omnibook-micmute-led.patch) and [PulseAudio module](tools/omnibook-pulseaudio-leds/) |
| F5 speaker-mute LED | Lights when the default PulseAudio output is muted. The same PulseAudio module drives both indicators. | [Speaker LED patch](patches/omnibook-speaker-led.patch) |
| Keyboard illumination | Shows the firmware-selected level (0%, 50%, or 100%) in the GNOME top bar. | [Kernel module](tools/omnibook_kbdlight/) and [GNOME indicator](gnome/keyboard-indicator/) |

## Building and testing

Check the model with `kenv smbios.system.sku`. From the root of this repository, apply the patches in order to a clean kernel source worktree. The speaker LED patch extends the microphone LED driver.

```sh
src=/path/to/freebsd-src
for patch in omnibook-acpi-hp omnibook-prog2 omnibook-micmute-key omnibook-micmute-led omnibook-speaker-led; do
    git -C "$src" apply "$PWD/patches/$patch.patch" || break
done
```

Build the kernel and its matching modules, including `acpi_hp`, `acpi_video`,
and `snd_hda`. Load `acpi_hp` on boot with `acpi_hp_load="YES"` in
`/boot/loader.conf.local`. If the original brightness service is enabled, stop
and disable it before testing the native handler.

Build and install the [PulseAudio LED module](tools/omnibook-pulseaudio-leds/)
to synchronize both audio indicators. The [audio setup guide](docs/omnibook-microphone-mute.md)
covers device permissions and verification.

## Display brightness

The firmware sends ACPI notifications `0x86` (brighter) and `0x87` (dimmer)
to the Intel panel object `\_SB.PC00.GFX0.DD1F`. The `acpi_hp` driver handles
these on a matching HP WMI system when the firmware omits the panel from its
`_DOD` list. The backlight framework applies each five-point step through
`/dev/backlight/intel_backlight0`, subject to the 0–100% range.

The boot test sent both ACPI notifications and measured the panel at
100%, 95%, and 100%. Use `backlight -q -f /dev/backlight/intel_backlight0`
to verify the physical keys on another installation.

## Unpatched kernels

The original Python and DTrace service remains available for display brightness. [Installation and removal](docs/python-brightness-service.md)
