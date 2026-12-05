#!/bin/sh
# SPDX-License-Identifier: LGPL-2.1-or-later
set -eu

pa_version=17.0
pa_package=17.0_7
dist_sha256=053794d6671a3e397d849e478a80b82a63cb9d8ca296bd35b73317bb5ceb87b5
name=pulseaudio-omnibook-leds
module=module-omnibook-mute-leds
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out_dir=$PWD

if [ "$(pkg query '%v' pulseaudio)" != "$pa_package" ]; then
    echo "This module targets the installed FreeBSD pulseaudio-$pa_package package." >&2
    exit 1
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/omnibook-pulse.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM

distfile=${1:-"$work/pulseaudio-$pa_version.tar.xz"}
if [ "$#" -eq 0 ]; then
    fetch -o "$distfile" \
        "https://freedesktop.org/software/pulseaudio/releases/pulseaudio-$pa_version.tar.xz"
fi
if [ "$(sha256 -q "$distfile")" != "$dist_sha256" ]; then
    echo "Unexpected PulseAudio source checksum." >&2
    exit 1
fi

tar -xf "$distfile" -C "$work"
src="$work/pulseaudio-$pa_version"
build="$work/build"
env CFLAGS=-I/usr/local/include LDFLAGS=-L/usr/local/lib \
    meson setup "$build" "$src" -Dauto_features=disabled \
    -Ddatabase=simple -Ddoxygen=false -Dtests=false -Dman=false \
    -Ddaemon=true -Ddbus=enabled -Dopenssl=enabled -Dx11=enabled \
    -Davahi=enabled -Dorc=enabled -Dsoxr=enabled -Dspeex=enabled \
    -Dwebrtc-aec=enabled -Dconsolekit=enabled

module_path="lib/pulseaudio/modules/$module.so"
example_path="share/examples/$name/default.pa"
stage="$work/stage"
mkdir -p "$stage/usr/local/$(dirname "$module_path")" \
    "$stage/usr/local/$(dirname "$example_path")"

# The PulseAudio server supplies the pulsecore symbols when it loads the module.
${CC:-cc} -O2 -Wall -Wextra -Werror -Wno-unused-parameter \
    -fPIC -shared -DHAVE_CONFIG_H -D_GNU_SOURCE -D__INCLUDED_FROM_PULSE_AUDIO \
    -DPA_MODULE_NAME=module_omnibook_mute_leds \
    -I"$build" -I"$build/src" -I"$src/src" -I/usr/local/include \
    "$script_dir/$module.c" -Wl,-z,nodelete \
    -o "$stage/usr/local/$module_path"
install -m 0644 "$script_dir/default.pa" "$stage/usr/local/$example_path"

cat > "$work/+MANIFEST" <<MANIFEST
name: "$name"
version: "1.0"
origin: "local/$name"
comment: "Synchronize HP OmniBook mute LEDs from PulseAudio"
desc: "PulseAudio module for the HP OmniBook 5 speaker and microphone mute LEDs."
maintainer: "local"
www: "https://github.com/denislemire/omnibook-hotkeys"
prefix: "/usr/local"
abi: "$(pkg config ABI)"
licenses: ["LGPL21+"]
deps: {
    pulseaudio: { origin: "audio/pulseaudio", version: "$pa_package" }
}
MANIFEST

cat > "$work/plist" <<PLIST
@owner root
@group wheel
@mode 0444
$module_path
$example_path
PLIST

pkg create -M "$work/+MANIFEST" -p "$work/plist" -r "$stage" -o "$out_dir"
