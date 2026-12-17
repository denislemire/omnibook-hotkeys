# HP microphone key and mute indicators on FreeBSD

| Model | HP board | Realtek codec and subsystem | Mic LED, active low | Speaker LED, vendor node `0x20` |
| --- | --- | --- | --- | --- |
| OmniBook 5 16-ba1xxx | `8E0A` | ALC245, `103c:8e0a` | GPIO 2 | Coefficient `0x0b`, bits 3–2 set to `10` muted and `01` unmuted |
| HP Laptop 15-fd0118ca | `8EFD` | ALC236, `103c:8efd` | GPIO 0, visual check pending | Coefficient `0x07`, bit 0 set when muted and cleared when unmuted |

## Keyboard and codec matching

Both internal keyboards send extended Set 1 codes `E0 02` on press and
`E0 82` on release. The [atkbd patch](../patches/omnibook-micmute-key.patch)
checks the SMBIOS maker and board, consumes the E0 prefix, and reports
`KEY_MICMUTE` (248). The unprefixed number 1 and speaker mute
(`E0 20` and `E0 A0`) follow the usual path. FreeBSD 15.2 already
advertises the mic key through another scan code. Seeing it listed as
a capability alone cannot verify that pressing this key delivers it.

The HDA driver matches the Realtek vendor, codec, subsystem and GPIO
availability independently. The table in `hdaa.c` selects the GPIO
and speaker coefficient. The driver changes only the selected bits
and restores the prior coefficient index. On 8EFD, enable both LEDs
with `hw.hdaa.hp_8efd_leds="1"` in `/boot/loader.conf.local`. Remove
that line and reboot to disable the trial wiring. This setting has
no effect on 8E0A.

## Hardware evidence

On the OmniBook (SKU `B8MX7UA#ABL`), GNOME toggled the microphone and
both indicators were observed working. Driving GPIO 2 low lit the mic LED
and driving it high extinguished it.

On the HP 15 running FreeBSD 15.2-RELEASE, six physical presses confirmed
the scan code. The board-specific kernel booted and the speaker indicator
was confirmed working. The existing [session listener](../tools/omnibook-micmute/)
followed an isolated PulseAudio source through unmuted, muted and unmuted.
GPIO 0 read high, low and high respectively. A physical key and mic LED
test in GNOME is still pending. The consolidated patches were tested
separately from these board-specific boots.

GNOME controls the PulseAudio source `oss_input.dsp0`. While that source reported muted, the FreeBSD mixer still reported `mic.mute=off` and `rec.mute=off`. A desktop indicator should read the built-in source's mute state at startup and on source changes, including changes through GNOME settings. A keypress alone cannot determine the indicator state.

## Installed integration

Follow the [build instructions](../README.md#building-and-testing).
Both boards expose `/dev/led/omnibook-micmute` and
`/dev/led/omnibook-speaker-mute` with the full LED series enabled.
Use one PulseAudio integration at a time.

The [PulseAudio module](../tools/omnibook-pulseaudio-leds/) initializes both
indicators at startup and follows mute and default output changes. Give the
desktop user write access to both LED devices. On the test laptop the user
belongs to `operator`, with these entries in `/etc/devfs.conf`

```
own led/omnibook-micmute root:operator
perm led/omnibook-micmute 0660
own led/omnibook-speaker-mute root:operator
perm led/omnibook-speaker-mute 0660
```

## Verification

After GNOME login, press the microphone key twice. Check the on-screen
mute indication, physical LED and `pactl get-source-mute oss_input.dsp0`
after each press. Compare `sysctl dev.hdaa.0.gpio_state` against the
matching row above. Repeat from GNOME Settings to exercise the indicator
independently of the keyboard driver.

Toggle speaker mute and compare its LED with
`pactl get-sink-mute @DEFAULT_SINK@`. Switch between outputs with
different mute states. Only the speaker LED should follow the default
output. This was verified with the PulseAudio module on the OmniBook.

Run `./tests/check-mute.sh /path/to/freebsd-src` on FreeBSD against
unpatched sources to check patch application, board matching, scan code
routing and LED table values with simulated hardware. The three mute
patches passed against releng/15.2 `188a89823921` and CURRENT
`0c3352bd9b54`. The patched atkbd and hdaa objects also compiled
against the 15.2 kernel build.
