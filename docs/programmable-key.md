# HP programmable key

On the OmniBook 5 16-ba1xxx with action keys enabled, pressing F12 sends
an HP firmware event. The patched `acpi_hp` driver turns it into
`KEY_PROG2`, which XKB maps to `XF86Launch2`. Fn + F12 still sends F12.
You can assign any desktop action to the new key.

## Choose one driver patch

Run the commands from this repository with `src` set to your FreeBSD
source tree. Use a kernel configuration with `options EVDEV_SUPPORT`.

* **15.2-STABLE** — The [README build sequence](../README.md#building-and-testing)
  applies [omnibook-prog2.patch](../patches/omnibook-prog2.patch) after
  the HP brightness patch. Skip this step if you followed that sequence.
  The module compiled with and without evdev against source revision
  `86582534da3e`. Physical testing on STABLE is pending.
* **16-CURRENT** — Apply only the [CURRENT patch](../patches/omnibook-prog2-current.patch)
  for this key. It builds against FreeBSD `b3ed7dd8e27e` and the HPBSD
  tree with panel hotkeys. On HPBSD `0afbf2c4a1c8`, a physical press
  produced one press and release and opened one GNOME Console window.

```sh
# 16-CURRENT
git -C "$src" apply --check "$PWD/patches/omnibook-prog2-current.patch" &&
    git -C "$src" apply "$PWD/patches/omnibook-prog2-current.patch"
```

Build and install the kernel and matching modules. Set
`acpi_hp_load="YES"` in `/boot/loader.conf.local` and reboot.
Carry the patch forward when updating the kernel.

## Assign a GNOME action

To open GNOME Console, run the helper as your desktop user. It requires
Python with PyGObject and GNOME Console at `/usr/local/bin/kgx`.

```sh
python3.12 gnome/omnibook-console-key.py
```

The helper preserves other custom shortcuts. Running it again does not
add a duplicate. To remove its binding, run the same command with
`--remove`. To choose a different action, create a custom shortcut in
GNOME Settings and press the programmable key when prompted.

Two other optional shortcuts on this model work independently of the
driver patch. Shift + F12 can run `gnome-system-monitor`. The F1 smiley
sends Ctrl + Alt + Shift + Super + Space and can run `gnome-characters`.
These shortcuts also match the same combinations on other keyboards.

## Verify the event

Find **HP WMI hotkeys** in `sudo libinput list-devices`. Replace
`eventN` below with the node listed for that device.

```sh
sudo libinput debug-events --show-keycodes --device /dev/input/eventN
```

A single tap should report `KEY_PROG2` pressed and released. Fn + F12
uses the AT keyboard device. If the new device is missing, check
`kldstat -n acpi_hp.ko` and look for the HP event handler in `dmesg`.

On board 8E0A, the firmware method `_Q2C` notifies WMID with 0x80.
The eight-byte `_WED` buffer contains event 0x1d and key 0x21a8 in the
low word of the data field. The upper word carries flags. CURRENT checks
the WMI parent first because it can still be attaching when the HP
driver looks for the event GUID.
