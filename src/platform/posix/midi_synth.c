#include "midi_synth.h"

#ifdef RR95_FLUIDSYNTH

#include <SDL3/SDL.h>
#include <dirent.h>
#include <fluidsynth.h>
#include <limits.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>

#define RATE 44100
#define GAIN 0.5
#define CHUNK 256

extern void shim_log(const char *format, ...) __attribute__((weak));

static pthread_once_t loaded = PTHREAD_ONCE_INIT;
static _Atomic(fluid_synth_t *) ready;

static void note(const char *format, ...)
{
    char text[PATH_MAX + 160];
    va_list args;
    va_start(args, format);
    vsnprintf(text, sizeof text, format, args);
    va_end(args);
    if (shim_log) shim_log("%s", text);
    else fprintf(stderr, "rr95: %s\n", text);
}

static void fluid_note(int level, const char *message, void *data)
{
    (void)data;
    note("FluidSynth %s: %s", level <= FLUID_ERR ? "error" : "warning", message);
}

static bool readable(const char *path)
{
    return path && *path && !access(path, R_OK);
}

static bool first_bank_in(const char *folder, char *out, size_t size)
{
    DIR *dir = opendir(folder);
    if (!dir) return false;
    char best[256] = "";
    for (struct dirent *entry; (entry = readdir(dir));) {
        const char *dot = strrchr(entry->d_name, '.');
        if (!dot || (strcasecmp(dot, ".sf2") && strcasecmp(dot, ".sf3"))) continue;
        if (strlen(entry->d_name) < sizeof best && (!*best || strcmp(entry->d_name, best) < 0))
            snprintf(best, sizeof best, "%s", entry->d_name);
    }
    closedir(dir);
    int length = *best ? snprintf(out, size, "%s/%s", folder, best) : -1;
    return length > 0 && (size_t)length < size && readable(out);
}

static bool copy_if_readable(const char *path, char *out, size_t size)
{
    if (!readable(path) || strlen(path) >= size) return false;
    memcpy(out, path, strlen(path) + 1);
    return true;
}

static bool find_bank(fluid_settings_t *settings, char *out, size_t size)
{
    const char *chosen = getenv("RR95_SOUNDFONT");
    if (chosen && *chosen) return copy_if_readable(chosen, out, size);
    char folder[PATH_MAX];
    const char *base = SDL_GetBasePath();
    int length = base ? snprintf(folder, sizeof folder, "%srr95data/SOUNDFONTS", base) : -1;
    if (length > 0 && (size_t)length < sizeof folder && first_bank_in(folder, out, size)) return true;
    length = base ? snprintf(out, size, "%srr95data/SOUNDFONTS/default/GM.sf2", base) : -1;
    if (length > 0 && (size_t)length < size && readable(out)) return true;
    const char *data = getenv("XDG_DATA_HOME"), *home = getenv("HOME");
    length = data && *data == '/' ? snprintf(folder, sizeof folder, "%s/soundfonts", data)
           : home && *home ? snprintf(folder, sizeof folder, "%s/.local/share/soundfonts", home) : -1;
    if (length > 0 && (size_t)length < sizeof folder && first_bank_in(folder, out, size)) return true;
    char *standard = NULL;
    if (fluid_settings_getstr_default(settings, "synth.default-soundfont", &standard) == FLUID_OK &&
        copy_if_readable(standard, out, size))
        return true;
    static const char *const shared[] = {
        "/usr/share/soundfonts/default.sf2", "/usr/share/soundfonts/FluidR3_GM.sf2",
        "/usr/share/sounds/sf2/default-GM.sf2", "/usr/share/sounds/sf2/FluidR3_GM.sf2",
        "/usr/share/sounds/sf3/default-GM.sf3", "/usr/share/soundfonts/FluidR3_GM.sf3",
    };
    for (size_t i = 0; i < sizeof shared / sizeof shared[0]; ++i)
        if (copy_if_readable(shared[i], out, size)) return true;
    return false;
}

static void load(void)
{
    const char *no_drivers[] = {NULL};
    fluid_audio_driver_register(no_drivers);
    for (int level = FLUID_PANIC; level < LAST_LOG_LEVEL; ++level)
        fluid_set_log_function(level, level <= FLUID_WARN ? fluid_note : NULL, NULL);
    fluid_settings_t *settings = new_fluid_settings();
    if (!settings) return;
    fluid_settings_setnum(settings, "synth.sample-rate", RATE);
    fluid_settings_setnum(settings, "synth.gain", GAIN);
    fluid_settings_setint(settings, "synth.lock-memory", 0);
    char bank[PATH_MAX];
    if (!find_bank(settings, bank, sizeof bank)) {
        note("MIDI music: silent, no General MIDI soundfont found (put one in rr95data/SOUNDFONTS or set RR95_SOUNDFONT)");
        delete_fluid_settings(settings);
        return;
    }
    uint64_t start = SDL_GetTicksNS();
    fluid_synth_t *synth = new_fluid_synth(settings);
    if (!synth || fluid_synth_sfload(synth, bank, 1) == FLUID_FAILED) {
        note("MIDI music: silent, FluidSynth could not load %s", bank);
        if (synth) delete_fluid_synth(synth);
        delete_fluid_settings(settings);
        return;
    }
    note("MIDI music: FluidSynth %s with %s, loaded in %llu ms", fluid_version_str(), bank,
         (unsigned long long)((SDL_GetTicksNS() - start) / 1000000));
    atomic_store(&ready, synth);
}

bool rr95_midi_synth_open(void)
{
    pthread_once(&loaded, load);
    return atomic_load(&ready) != NULL;
}

void rr95_midi_synth_reset(void)
{
    fluid_synth_t *synth = atomic_load(&ready);
    if (synth) fluid_synth_system_reset(synth);
}

void rr95_midi_synth_short(uint32_t message)
{
    fluid_synth_t *synth = atomic_load(&ready);
    if (!synth) return;
    int channel = message & 15, a = message >> 8 & 127, b = message >> 16 & 127;
    switch (message >> 4 & 15) {
    case 8: fluid_synth_noteoff(synth, channel, a); break;
    case 9: if (b) fluid_synth_noteon(synth, channel, a, b); else fluid_synth_noteoff(synth, channel, a); break;
    case 10: fluid_synth_key_pressure(synth, channel, a, b); break;
    case 11: fluid_synth_cc(synth, channel, a, b); break;
    case 12: fluid_synth_program_change(synth, channel, a); break;
    case 13: fluid_synth_channel_pressure(synth, channel, a); break;
    case 14: fluid_synth_pitch_bend(synth, channel, a | b << 7); break;
    }
}

void rr95_midi_synth_long(const uint8_t *data, uint32_t bytes)
{
    fluid_synth_t *synth = atomic_load(&ready);
    if (synth && data && bytes > 2 && data[0] == 0xf0 && data[bytes - 1] == 0xf7)
        fluid_synth_sysex(synth, (const char *)data + 1, (int)bytes - 2, NULL, NULL, NULL, 0);
}

void rr95_midi_synth_notes_off(void)
{
    fluid_synth_t *synth = atomic_load(&ready);
    if (synth) fluid_synth_all_notes_off(synth, -1);
}

void rr95_midi_synth_mix(float *stereo, uint32_t frames)
{
    fluid_synth_t *synth = atomic_load(&ready);
    float rendered[CHUNK * 2];
    while (synth && frames) {
        uint32_t count = frames < CHUNK ? frames : CHUNK;
        if (fluid_synth_write_float(synth, (int)count, rendered, 0, 2, rendered, 1, 2) != FLUID_OK) return;
        for (uint32_t i = 0; i < count * 2; ++i) stereo[i] += rendered[i];
        stereo += count * 2;
        frames -= count;
    }
}

#elif defined(__APPLE__)

#include <AudioToolbox/AudioToolbox.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>

/* The SDL mixer owns the only output device. Pull Apple's General MIDI
 * instrument into the same 44.1 kHz stereo stream as the game effects. */
#define CHUNK 256
static pthread_once_t loaded = PTHREAD_ONCE_INIT;
static _Atomic(AudioUnit) ready;
static double sample_time; /* advanced only by the SDL render callback */

static void load(void)
{
    const AudioComponentDescription desc = {
        .componentType = kAudioUnitType_MusicDevice,
        .componentSubType = kAudioUnitSubType_DLSSynth,
        .componentManufacturer = kAudioUnitManufacturer_Apple,
    };
    AudioComponent component = AudioComponentFindNext(NULL, &desc);
    if (!component) {
        fprintf(stderr, "rr95: Apple DLS synth was not found\n");
        return;
    }
    AudioUnit unit = NULL;
    OSStatus status = AudioComponentInstanceNew(component, &unit);
    const AudioStreamBasicDescription format = {
        .mSampleRate = 44100,
        .mFormatID = kAudioFormatLinearPCM,
        .mFormatFlags = kAudioFormatFlagsNativeFloatPacked | kAudioFormatFlagIsNonInterleaved,
        .mBytesPerPacket = sizeof(float),
        .mFramesPerPacket = 1,
        .mBytesPerFrame = sizeof(float),
        .mChannelsPerFrame = 2,
        .mBitsPerChannel = 32,
    };
    if (!status)
        status = AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output,
                                      0, &format, sizeof format);
    if (!status) status = AudioUnitInitialize(unit);
    if (status) {
        if (unit) AudioComponentInstanceDispose(unit);
        fprintf(stderr, "rr95: Apple DLS synth unavailable (OSStatus %d)\n", (int)status);
        return;
    }
    atomic_store(&ready, unit);
}

bool rr95_midi_synth_open(void)
{
    pthread_once(&loaded, load);
    return atomic_load(&ready) != NULL;
}

void rr95_midi_synth_short(uint32_t message)
{
    AudioUnit unit = atomic_load(&ready);
    uint32_t status = message & 255;
    if (unit && status >= 0x80 && status < 0xf0)
        MusicDeviceMIDIEvent(unit, status, (message >> 8) & 127, (message >> 16) & 127, 0);
}

void rr95_midi_synth_long(const uint8_t *data, uint32_t bytes)
{
    AudioUnit unit = atomic_load(&ready);
    if (unit && data && bytes > 2 && data[0] == 0xf0 && data[bytes - 1] == 0xf7)
        MusicDeviceSysEx(unit, data, bytes);
}

void rr95_midi_synth_notes_off(void)
{
    AudioUnit unit = atomic_load(&ready);
    if (!unit) return;
    for (unsigned channel = 0; channel < 16; ++channel) {
        MusicDeviceMIDIEvent(unit, 0xb0 | channel, 64, 0, 0);  /* sustain off */
        MusicDeviceMIDIEvent(unit, 0xb0 | channel, 123, 0, 0); /* all notes off */
    }
}

void rr95_midi_synth_reset(void)
{
    static const uint8_t gm_reset[] = {0xf0, 0x7e, 0x7f, 0x09, 0x01, 0xf7};
    rr95_midi_synth_notes_off();
    rr95_midi_synth_long(gm_reset, sizeof gm_reset);
}

void rr95_midi_synth_mix(float *stereo, uint32_t frames)
{
    AudioUnit unit = atomic_load(&ready);
    float left[CHUNK], right[CHUNK];
    while (unit && frames) {
        uint32_t count = frames < CHUNK ? frames : CHUNK;
        UInt32 bytes = count * sizeof(float);
        struct {
            UInt32 count;
            AudioBuffer channels[2];
        } buffers = {2, {{1, bytes, left}, {1, bytes, right}}};
        AudioUnitRenderActionFlags flags = 0;
        AudioTimeStamp stamp = {.mSampleTime = sample_time, .mFlags = kAudioTimeStampSampleTimeValid};
        if (AudioUnitRender(unit, &flags, &stamp, 0, count, (AudioBufferList *)&buffers)) return;
        sample_time += count;
        if (!(flags & kAudioUnitRenderAction_OutputIsSilence)) {
            for (uint32_t i = 0; i < count; ++i) {
                stereo[2 * i] += left[i];
                stereo[2 * i + 1] += right[i];
            }
        }
        stereo += count * 2;
        frames -= count;
    }
}

#else

bool rr95_midi_synth_open(void)
{
    return false;
}

void rr95_midi_synth_short(uint32_t message)
{
    (void)message;
}

void rr95_midi_synth_long(const uint8_t *data, uint32_t bytes)
{
    (void)data, (void)bytes;
}

void rr95_midi_synth_reset(void)
{
}

void rr95_midi_synth_notes_off(void)
{
}

void rr95_midi_synth_mix(float *stereo, uint32_t frames)
{
    (void)stereo, (void)frames;
}

#endif
