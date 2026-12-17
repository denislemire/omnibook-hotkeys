# HP OmniBook hotkeys for FreeBSD

The HP OmniBook 5 16-ba1xxx and HP Laptop 15-fd0118ca share a microphone
key scan code. Their Realtek codecs drive the mute indicators differently.
See the [board table and test results](docs/omnibook-microphone-mute.md)
before enabling the HP 15 LEDs. Display and keyboard illumination features
below describe the OmniBook.

| Control | What it does | Implementation |
| --- | --- | --- |
| Display brightness | Raises or lowers the internal Intel panel by five percentage points per press, including outside GNOME. | [HP ACPI and backlight patch](patches/omnibook-acpi-hp.patch) |
| GNOME display brightness | Quick Settings controls the panel and follows hardware-key changes. | [Mutter and Shell patches and build instructions](docs/gnome-brightness.md) |
| Microphone mute | Sends `KEY_MICMUTE` so GNOME can toggle capture. | [AT keyboard patch](patches/omnibook-micmute-key.patch) |
| Microphone-key LED | Lights when PulseAudio mutes the built-in microphone, including through GNOME Settings. | [HDA LED patch](patches/omnibook-micmute-led.patch) and [PulseAudio module](tools/omnibook-pulseaudio-leds/) |
| F5 speaker-mute LED | Lights when the default PulseAudio output is muted. The same PulseAudio module drives both indicators. | [Speaker LED patch](patches/omnibook-speaker-led.patch) |
| Keyboard illumination | Shows the firmware-selected level (0%, 50%, or 100%) in the GNOME top bar. | [Kernel module](tools/omnibook_kbdlight/) and [GNOME indicator](gnome/keyboard-indicator/) |

## Building and testing

Check `kenv smbios.system.maker` and `kenv smbios.planar.product`.
The mute key mapping requires HP board `8E0A` or `8EFD`. The LED patches
also check the codec and audio subsystem. On **8EFD only**, add
`hw.hdaa.hp_8efd_leds="1"` to `/boot/loader.conf.local` to opt in to
both indicators. The key works independently of that setting.

From this repository, use a clean FreeBSD source tree. The test runs on
temporary copies. The following commands then apply the three mute
patches in order. Rebuild the kernel and matching modules including
`snd_hda`, retain a bootable fallback and reboot.

```sh
(
    set -eu
    src=/path/to/freebsd-src
    ./tests/check-mute.sh "$src"
    for patch in omnibook-micmute-key omnibook-micmute-led omnibook-speaker-led; do
        git -C "$src" apply "$PWD/patches/$patch.patch"
    done
)
```

Build and install the [PulseAudio LED module](tools/omnibook-pulseaudio-leds/)
to synchronize both audio indicators. The [audio setup guide](docs/omnibook-microphone-mute.md)
covers device permissions and verification.

## Display brightness

For the separate brightness feature, apply
`git -C "$src" apply "$PWD/patches/omnibook-acpi-hp.patch"` before
building, with `src` set to the kernel source path. This patch applies
to releng/15.2 at `188a89823921`. It needs a separate port to CURRENT
at `0c3352bd9b54`. Build matching `acpi_hp` and `acpi_video` modules.
Set `acpi_hp_load="YES"` in `/boot/loader.conf.local` and disable the
old brightness service before testing the native handler.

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
