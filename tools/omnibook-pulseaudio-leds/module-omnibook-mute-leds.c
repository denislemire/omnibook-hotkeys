// SPDX-License-Identifier: LGPL-2.1-or-later

#include <config.h>

#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <unistd.h>

#include <pulsecore/core.h>
#include <pulsecore/log.h>
#include <pulsecore/module.h>
#include <pulsecore/namereg.h>
#include <pulsecore/sink.h>
#include <pulsecore/source.h>

PA_MODULE_DESCRIPTION("Synchronize HP OmniBook mute LEDs with PulseAudio");
PA_MODULE_VERSION(PACKAGE_VERSION);
PA_MODULE_LOAD_ONCE(true);

static const char mic_source[] = "oss_input.dsp0";
static const char mic_led[] = "/dev/led/omnibook-micmute";
static const char speaker_led[] = "/dev/led/omnibook-speaker-mute";

static bool write_led(const char *path, bool muted) {
    char value = muted ? '1' : '0';
    ssize_t written;
    int fd, error;

    fd = open(path, O_WRONLY | O_CLOEXEC);
    if (fd < 0) {
        pa_log_warn("Could not open %s: %s", path, strerror(errno));
        return false;
    }

    do {
        written = write(fd, &value, sizeof(value));
    } while (written < 0 && errno == EINTR);
    error = written < 0 ? errno : EIO;
    close(fd);

    if (written != sizeof(value)) {
        pa_log_warn("Could not write to %s: %s", path, strerror(error));
        return false;
    }
    return true;
}

static bool sync_mic(pa_core *core) {
    pa_source *source = pa_namereg_get(core, mic_source, PA_NAMEREG_SOURCE);

    return write_led(mic_led, source && source->muted);
}

static bool sync_speaker(pa_core *core) {
    pa_sink *sink = core->default_sink;

    return write_led(speaker_led, sink && sink->muted);
}

static pa_hook_result_t mic_changed(void *hook_data, void *call_data, void *slot_data) {
    pa_source *source = call_data;

    if (strcmp(source->name, mic_source) == 0)
        sync_mic(hook_data);
    return PA_HOOK_OK;
}

static pa_hook_result_t sink_mute_changed(void *hook_data, void *call_data, void *slot_data) {
    pa_core *core = hook_data;

    if (core->default_sink == call_data)
        sync_speaker(core);
    return PA_HOOK_OK;
}

static pa_hook_result_t default_sink_changed(void *hook_data, void *call_data, void *slot_data) {
    sync_speaker(hook_data);
    return PA_HOOK_OK;
}

int pa__init(pa_module *module) {
    pa_core *core = module->core;

    if (!sync_mic(core) || !sync_speaker(core))
        return -1;

    pa_module_hook_connect(module, &core->hooks[PA_CORE_HOOK_SOURCE_PUT],
                           PA_HOOK_NORMAL, mic_changed, NULL);
    pa_module_hook_connect(module, &core->hooks[PA_CORE_HOOK_SOURCE_UNLINK_POST],
                           PA_HOOK_NORMAL, mic_changed, NULL);
    pa_module_hook_connect(module, &core->hooks[PA_CORE_HOOK_SOURCE_MUTE_CHANGED],
                           PA_HOOK_NORMAL, mic_changed, NULL);
    pa_module_hook_connect(module, &core->hooks[PA_CORE_HOOK_SINK_MUTE_CHANGED],
                           PA_HOOK_NORMAL, sink_mute_changed, NULL);
    pa_module_hook_connect(module, &core->hooks[PA_CORE_HOOK_DEFAULT_SINK_CHANGED],
                           PA_HOOK_NORMAL, default_sink_changed, NULL);
    return 0;
}
