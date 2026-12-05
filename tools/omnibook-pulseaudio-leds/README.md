# OmniBook mute LEDs for PulseAudio

This module replaces the OmniBook GNOME session listener. It sets the microphone
LED from the built-in `oss_input.dsp0` source and the F5 LED from PulseAudio's
current default sink. It initializes both indicators at load and follows mute
changes and output switches. The OmniBook `snd_hda` patches provide the two
`/dev/led/omnibook-*` devices. The PulseAudio user needs permission to write to
both.

## Build and install

Run on FreeBSD with `pulseaudio-17.0_7`, Meson, Ninja, pkgconf, and the libraries
used by that package installed. The script verifies the PulseAudio release
tarball and writes the package to the current directory. It accepts an optional
path to an existing `pulseaudio-17.0.tar.xz`. The module uses PulseAudio's private
server API. Rebuild it against the matching sources when updating PulseAudio.

```sh
./build-package.sh
sudo pkg add ./pulseaudio-omnibook-leds-1.0.pkg
```

## Enable and verify

Pause the existing listener during a live test. Load the module from the
desktop session with `pactl load-module module-omnibook-mute-leds`. Toggle each
mute independently and switch between outputs with different mute settings.
Check that the indicators follow GNOME Settings and the hardware keys.

For startup, use the packaged example
`/usr/local/share/examples/pulseaudio-omnibook-leds/default.pa` as
`~/.config/pulse/default.pa`. If there is already a user startup script, add
only the module load lines to it. PulseAudio 17 uses this path even when GNOME
sets a separate `XDG_CONFIG_HOME`, unless PulseAudio's configuration path is
explicitly overridden. Restart the user's PulseAudio server and confirm
`pactl list short modules` lists `module-omnibook-mute-leds`.

After verification, stop the old listener and disable it by placing an
`omnibook-micmute.desktop` file in the GNOME profile's
`${XDG_CONFIG_HOME:-$HOME/.config}/autostart` directory.

```ini
[Desktop Entry]
Type=Application
Name=OmniBook Audio Mute LEDs
Hidden=true
```

To restore the previous setup, remove the PulseAudio startup entry and the XDG
autostart override, then restart PulseAudio and log back into GNOME.
