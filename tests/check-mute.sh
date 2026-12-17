#!/bin/sh
# Exercise the actual patch series against an unpatched FreeBSD source tree.
set -eu
src=$(realpath "${1:?usage: check-mute.sh /path/to/freebsd-src}")
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
for f in sys/dev/atkbdc/atkbd.c sys/dev/sound/pci/hda/hdaa.c \
    sys/dev/sound/pci/hda/hdaa.h; do
    mkdir -p "$(dirname "$f")"
    cp "$src/$f" "$f"
done
for p in omnibook-micmute-key omnibook-micmute-led omnibook-speaker-led; do
    git apply --whitespace=error "$repo/patches/$p.patch"
done

# Compile the driver predicates and scan-code branch with hardware stubs.
cat > check.c <<'C'
#include <assert.h>
#include <stdint.h>
#include <string.h>
#include <sys/types.h>
#include <dev/evdev/input-event-codes.h>

typedef struct { unsigned vendor, codec, subsystem; } *device_t;
struct hdaa_devinfo { device_t dev; unsigned gpio_cap; };
static int opt_in;
#define hda_get_vendor_id(d) ((d)->vendor)
#define hda_get_device_id(d) ((d)->codec)
#define hda_get_subsystem_id(d) ((d)->subsystem)
#define HDA_PARAM_GPIO_COUNT_NUM_GPIO(cap) (cap)
#define nitems(a) (sizeof(a) / sizeof((a)[0]))
#define TUNABLE_INT_FETCH(name, p) do { \
    assert(strcmp(name, "hw.hdaa.hp_8efd_leds") == 0); \
    *(p) = opt_in; \
} while (0)
C
sed -n '/^struct hdaa_hp_leds {/,/^\/\* The LED callback/{ /^\/\*/!p; }' \
    sys/dev/sound/pci/hda/hdaa.c >> check.c
cat >> check.c <<'C'
struct keyboard { int ks_hp_micmute, ks_evdev_state; };
static int match(const char *maker, const char *board) {
    struct keyboard k = {0}, *state = &k;
C
sed -n '/state->ks_hp_micmute = board/,/;/p' sys/dev/atkbdc/atkbd.c >> check.c
cat >> check.c <<'C'
    return state->ks_hp_micmute;
}
static int evdev_scancode2key(int *prefix, int code) {
    *prefix = 0;
    return -code; /* distinguish the fallback path */
}
static int scan(struct keyboard *state, int scancode) {
    int keycode;
C
sed -n '/if (state->ks_hp_micmute &&/,/scancode);/p' sys/dev/atkbdc/atkbd.c >> check.c
cat >> check.c <<'C'
    return keycode;
}
int main(void) {
    assert(match("HP", "8EFD") && match("HP", "8E0A"));
    assert(!match("HP", "other") && !match("other", "8EFD"));
    assert(!match(NULL, "8E0A") && !match("HP", NULL));
    for (int code = 0; code < 256; code++) {
        for (int hp = 0; hp <= 1; hp++) {
            struct keyboard k = {hp, 0xe0};
            int mapped = hp && (code == 2 || code == 0x82);
            assert(scan(&k, code) == (mapped ? KEY_MICMUTE : -code));
            assert(k.ks_evdev_state == 0);
            assert(scan(&k, code) == -code);
        }
    }
    struct hdaa_devinfo di = { &(typeof(*di.dev)){0x10ec, 0x245, 0x103c8e0a}, 3 };
    const struct hdaa_hp_leds *p = hdaa_hp_led_match(&di);
    assert(p && p->mic_gpio == 2 && p->coef == 11 && p->mask == 12);
    assert(p->muted == 8 && p->unmuted == 4);
    di.gpio_cap = 2;
    assert(!hdaa_hp_led_match(&di));
    di.gpio_cap = 3;
    di.dev->subsystem = 0x103c8efd;
    assert(!hdaa_hp_led_match(&di));
    di.dev->codec = 0x236;
    assert(!hdaa_hp_led_match(&di));
    opt_in = 1;
    p = hdaa_hp_led_match(&di);
    assert(p && p->mic_gpio == 0 && p->coef == 7 && p->mask == 1);
    assert(p->muted == 1 && p->unmuted == 0);
    di.dev->vendor = 0;
    assert(!hdaa_hp_led_match(&di));
    return 0;
}
C
cc -std=gnu17 -Wall -Wextra -Werror -I"$src/sys" check.c -o check
./check
echo "Mute patch checks passed"
