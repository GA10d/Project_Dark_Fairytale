"""Place themes (doc 33): one adaptive score per place, same stem contract as the nursery score.

Every theme is 16 bars of 4/4 at its own BPM, every stem the exact same length, played in sync and
mixed only by volume. Battle themes have the six intensity roles (lead, pad, pulse, bass, high,
drums) plus the four hero layers (h_fire, h_poison, h_water, h_elec), re-rendered on the theme's own
chords. Calm themes (title, safe house, corridor) have lead / pad / color only.

How it works: `apply_grid(T)` rewrites the module globals of music.py (BPM, PROG, CH, L, ...) so the
nursery stem functions (strings, drums, bass, pad, heroes) render on any theme's grid; the recipes
below add the per-house instruments and textures. Each stem renders in its own worker process
(make_themes.py), which calls apply_grid first, so the patching never leaks between themes.

Nursery is the original score (music.py, D minor, 90 BPM, WAV files) and is not re-rendered here.
"""
import zlib

import numpy as np

import dsp
import music
from dsp import (SR, adsr, add, bitcrush, bp, chorus, delay_echo, exp_env, fm_bell, formant_bank, hp, ks, lp, membrane,
                 metal, midi_hz, noise, pan, partials, peak, pulse, reson, reverb, saw, sat, secs, sine, to_stereo,
                 tri, tvec, vibrato_curve, drift)

PROG_NURSERY = list(music.PROG)   # captured before any apply_grid

# ------------------------------------------------------------------------------------------- chords
PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUAL = {"": [0, 4, 7], "m": [0, 3, 7], "dim": [0, 3, 6], "sus4": [0, 5, 7], "7": [0, 4, 7, 10],
        "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11]}
MINOR = [0, 2, 3, 5, 7, 8, 10]
MAJOR = [0, 2, 4, 5, 7, 9, 11]
DORIAN = [0, 2, 3, 5, 7, 9, 10]


def root_pc(name):
    r = PC[name[0]]
    k = 1
    while k < len(name) and name[k] in "#b":
        r += 1 if name[k] == "#" else -1
        k += 1
    return r % 12, name[k:]


def chord_pcs(name):
    r, q = root_pc(name)
    return [(r + i) % 12 for i in QUAL[q]]


def chord_scale(T, name):
    """Theme scale with the chord's own tones swapped in (V major in minor -> harmonic minor)."""
    sc = [(T["tonic"] + i) % 12 for i in T["scale"]]
    for c in chord_pcs(name):
        if c in sc:
            continue
        # swap out a scale tone one semitone away; never the tonic, the one below first (raised leading tone)
        near = [s for s in sc if min((s - c) % 12, (c - s) % 12) == 1 and s not in chord_pcs(name) and s != T["tonic"] % 12]
        near.sort(key=lambda s: (c - s) % 12 != 1)
        if near:
            sc[sc.index(near[0])] = c
    return sorted(set(sc))


def in_range(pc, lo):
    """Lowest midi note >= lo with pitch class pc."""
    return lo + (pc - lo) % 12


# ------------------------------------------------------------------------------------------- grid
def apply_grid(T):
    bpm = T["bpm"]
    assert (SR * 60) % bpm == 0, ("bpm must divide 2,646,000 for an exact beat", bpm)
    m = music
    m.BPM = bpm
    m.BEAT_N = SR * 60 // bpm
    m.BAR_N = m.BEAT_N * 4
    m.BARS = 16
    m.L = m.BAR_N * 16
    m.BEAT = 60.0 / bpm
    m.BAR = m.BEAT * 4
    m.PROG = list(T["prog"])
    assert len(m.PROG) == 16
    m.CH = {c: chord_pcs(c) for c in set(m.PROG)}
    m.scale_of = lambda ch: chord_scale(T, ch)
    m.BASS_ROOT = {c: in_range(root_pc(c)[0], 33) for c in m.CH}
    m.ELEC_ROOT = {c: in_range(root_pc(c)[0], 46) for c in m.CH}
    m.PAD_VOICING = voicings(m.PROG)


def voicings(prog):
    """Cello root + 4 upper voices per bar, moved to the nearest chord tone (smooth voice leading)."""
    out = {}
    prev = None
    for bar, ch in enumerate(prog):
        pcs = chord_pcs(ch)
        root = in_range(pcs[0], 36)
        cand = [m for m in range(55, 75) if m % 12 in pcs]
        if prev is None:
            up = cand[:4]
        else:
            up = [min(cand, key=lambda c: (abs(c - p), c)) for p in prev]
            for need in pcs[:3]:
                if need in [u % 12 for u in up]:
                    continue
                cnt = {}
                for u in up:
                    cnt[u % 12] = cnt.get(u % 12, 0) + 1
                dup = [i for i, u in enumerate(up) if cnt[u % 12] > 1]
                if not dup:
                    break
                i = dup[-1]
                up[i] = min([c for c in cand if c % 12 == need], key=lambda c: abs(c - up[i]))
            up = sorted(up)
        out[bar] = [root] + up
        prev = up
    return out


def bt(bar, beat=0.0):
    return bar * music.BAR + beat * music.BEAT


def new_buf():
    return np.zeros((music.L + music.TAIL, 2))


def place(buf, sig, t):
    add(buf, to_stereo(sig) if sig.ndim == 1 else sig, secs(t), wrap_len=music.L)


def hum_t(sd=0.006):
    return music.hum_t(sd)


def hum_v(v, sd=0.08):
    return music.hum_v(v, sd)


def seed_of(T, role):
    return zlib.crc32((T["id"] + "/" + role).encode()) % 100000


def finish(buf, rt=2.4, mix=0.3, hicut=7000, seed=11, target=-20.0, lowcut=150):
    wet = reverb(buf, mix=mix, rt60=rt, predelay=0.025, hicut=hicut, lowcut=lowcut, seed=seed)
    return music.master_loop(wet, target)


def ct(ch, i, lo):
    return music.ct(ch, i, lo)


def resolve(ch, spec, lo):
    return music.resolve(ch, spec, lo)


# ------------------------------------------------------------------------------------------- melody
def lift(spec, k):
    if k == 0:
        return spec
    if isinstance(spec, int):
        return spec + k
    if spec[0] == "c":
        return ("c", spec[1] + k, spec[2])
    return (spec[0] + k, spec[1])


def melody_notes(T, vel=0.9):
    """Lead melody from the theme's 4 bar shapes: a b c d per 4-bar phrase, 'end' closes bar 16,
    phrase 3 (bars 9-12) sits one chord tone higher when the theme says so."""
    P = T["melody"]
    lo = T["lead_lo"]
    notes = []
    for bar in range(16):
        ch = music.PROG[bar]
        pb, phr = bar % 4, bar // 4
        key = "abcd"[pb]
        if bar == 15 and "end" in P:
            key = "end"
        if phr == 1 and pb == 1 and "b2" in P:
            key = "b2"
        k = T.get("lift", 1) if phr == 2 and pb < 2 else 0
        for item in P[key]:
            beat, spec, dur = item[:3]
            orn = item[3] if len(item) > 3 else ()
            v = item[4] if len(item) > 4 else 1.0
            m = resolve(ch, lift(spec, k), lo)
            up = music.sstep(ch, m, 1) - m
            # never before 0: render_wind joins legato notes into one phrase and would wrap the whole
            # phrase to the loop end (and lose it) if it started a hair before 0
            notes.append(dict(t=max(0.02, bt(bar, beat) + hum_t(0.007)), d=dur * music.BEAT, m=m,
                              v=hum_v(vel * v, 0.06), orn=orn, up=up, bar=bar))
    return notes


# ------------------------------------------------------------------------------------------- struck instruments
def inst_musicbox(m, v, d):
    return music.music_box_st(m, v)


def inst_celesta(m, v, d):
    return pan(music.celesta(m, v, dur=3.0), 0.1 * np.sign(m - 78))


def inst_glass(m, v, d):
    f = float(midi_hz(m))
    y = partials(f, 4.0, [1, 2.0, 3.0, 4.16], [1, .22, .08, .04], [2.6, 1.3, .6, .3], attack=0.02)
    y += 0.18 * fm_bell(f, 4.0, ratio=2.0, index=1.2, tau=1.8, itau=0.5)
    t = tvec(len(y))
    y *= 1 + 0.12 * np.sin(2 * np.pi * 4.2 * t)
    return pan(y * v, 0.15)


def inst_toy(m, v, d):
    f = float(midi_hz(m))
    y = partials(f, 1.6, [1, 2.76, 5.4, 8.93], [1, .5, .22, .1], [.55, .2, .1, .05], attack=0.0008)
    k = secs(0.004)
    y[:k] += hp(noise(k), 2500) * np.linspace(1, 0, k) * 0.3
    return pan(y * v, -0.1)


def inst_vibes(m, v, d):
    f = float(midi_hz(m))
    y = partials(f, 3.2, [1, 4.0, 10.0], [1, .25, .06], [2.2, .5, .15], attack=0.002)
    t = tvec(len(y))
    y *= 1 + 0.35 * np.sin(2 * np.pi * 5.2 * t)
    return pan(y * v, 0.2)


def inst_harpsi(m, v, d):
    f = float(midi_hz(m))
    y = ks(f, 1.6, t60=1.1, bright=0.95, pick=0.08)
    y = hp(y, 180)
    y[:secs(1.2)] += 0.3 * ks(f * 2, 1.2, t60=0.8, bright=0.9, pick=0.1)
    return pan(y * v * 0.8, 0.25)


def inst_marimba(m, v, d):
    f = float(midi_hz(m))
    y = partials(f, 1.0, [1, 3.93, 9.2], [1, .3, .08], [.42, .09, .03], attack=0.0015)
    k = secs(0.003)
    y[:k] += lp(noise(k), 2500) * 0.2
    return pan(y * v, 0.3 * np.sin(m))


def inst_pizz(m, v, d):
    f = float(midi_hz(m))
    y = ks(f, 0.9, t60=0.55, bright=0.3, pick=0.22) + 0.4 * sine(f, secs(0.9)) * exp_env(secs(0.9), 0.12)
    return pan(lp(y, 3500) * v, -0.15)


def inst_harp(m, v, d):
    return pan(music.harp_note(m, v), float(np.clip((m - 66) / 18, -0.7, 0.7)))


def inst_chip(m, v, d):
    n = secs(d + 0.05)
    f = float(midi_hz(m))
    y = pulse(f, n, duty=0.25) * adsr(n, 0.002, 0.08, 0.6, 0.03, note_len=d)
    y = bitcrush(y * 0.6, bits=5, hold=4)
    return pan(y * v, 0.1)


def inst_ep(m, v, d):
    f = float(midi_hz(m))
    dur = max(d + 0.6, 1.2)
    y = fm_bell(f, dur, ratio=1.0, index=1.6, tau=1.3, itau=0.25) + 0.3 * fm_bell(f, dur, ratio=14.0, index=0.6, tau=0.2, itau=0.05)
    n = len(y)
    y *= adsr(n, 0.002, 0.3, 0.8, 0.15, note_len=d)
    return pan(y * v, 0.1)


STRUCK = {"musicbox": inst_musicbox, "celesta": inst_celesta, "glass": inst_glass, "toy": inst_toy, "vibes": inst_vibes,
          "harpsi": inst_harpsi, "marimba": inst_marimba, "pizz": inst_pizz, "harp": inst_harp, "chip": inst_chip,
          "ep": inst_ep}


# ------------------------------------------------------------------------------------------- wind / voice synths
def flute_synth(f, amp):
    n = len(f)
    ph = np.cumsum(f) / SR
    s = np.sin(2 * np.pi * ph) + 0.16 * np.sin(4 * np.pi * ph) + 0.05 * np.sin(6 * np.pi * ph)
    br = bp(noise(n), 1500, 6000) * 0.07
    return (s * amp + br * amp ** 1.5) * 0.45


def ocarina_synth(f, amp):
    n = len(f)
    ph = np.cumsum(f) / SR
    s = np.sin(2 * np.pi * ph) + 0.06 * np.sin(6 * np.pi * ph)
    br = bp(noise(n), 800, 3000) * 0.04
    return (s * amp + br * amp) * 0.45


def theremin_synth(f, amp):
    ph = np.cumsum(f) / SR
    s = np.sin(2 * np.pi * ph) + 0.12 * np.sin(4 * np.pi * ph + 0.4) + 0.05 * np.sin(6 * np.pi * ph)
    return sat(s * amp * 0.8, 1.2) * 0.5


def chip_synth(f, amp):
    s = pulse(f, duty=0.25) * 0.6 + 0.25 * pulse(f * 0.5, duty=0.5)
    return bitcrush(s * amp * 0.7, bits=5, hold=4) * 0.6


def synthlead_synth(f, amp):
    s = 0.6 * saw(f) + 0.5 * pulse(f * 1.003, duty=0.4)
    s = lp(s, 3200, 2)
    s = peak(s, 1400, 1.5, 4)
    return sat(s * amp, 1.6) * 0.45


def voice_synth(f, amp, vowel=music.AH):
    n = len(f)
    s = saw(f) + 0.4 * saw(f * 1.004)
    v = formant_bank(s, vowel) + formant_bank(noise(n) * 0.15, vowel)
    v /= np.sqrt(np.mean(v ** 2)) + 1e-9
    return v * amp * 0.35


def brass_synth(f, amp):
    n = len(f)
    s = saw(f) + 0.7 * saw(f * 1.005)
    dark = lp(s, 500, 2)
    bright = lp(s, 2200, 2)
    y = dark + bright * np.clip(amp, 0, 1) ** 2
    y = sat(y * amp * 1.2, 1.8)
    return hp(y, 60) * 0.4 + bp(noise(n), 800, 3000) * 0.02 * amp


WIND = {"flute": (flute_synth, dict(glide=0.04, vib_rate=5.2, vib_cents=18, vib_delay=0.3, scoop=0.3, rel=0.12)),
        "ocarina": (ocarina_synth, dict(glide=0.035, vib_rate=5.0, vib_cents=10, vib_delay=0.35, scoop=0.2, rel=0.15)),
        "theremin": (theremin_synth, dict(glide=0.07, vib_rate=6.2, vib_cents=45, vib_delay=0.1, scoop=1.5, rel=0.25)),
        "chiplead": (chip_synth, dict(glide=0.008, vib_rate=7.0, vib_cents=25, vib_delay=0.25, scoop=0.0, rel=0.04)),
        "synthlead": (synthlead_synth, dict(glide=0.03, vib_rate=5.5, vib_cents=15, vib_delay=0.3, scoop=0.6, rel=0.08)),
        "voice": (voice_synth, dict(glide=0.06, vib_rate=5.0, vib_cents=22, vib_delay=0.25, scoop=0.8, rel=0.3)),
        "brass": (brass_synth, dict(glide=0.04, vib_rate=4.8, vib_cents=10, vib_delay=0.4, scoop=0.9, rel=0.12))}


# ------------------------------------------------------------------------------------------- roles: lead
def stem_lead(T):
    dsp.reseed(seed_of(T, "lead"))
    buf = new_buf()
    inst = T["lead"]
    notes = melody_notes(T, T.get("lead_vel", 0.9))
    if inst in WIND:
        synth, kw = WIND[inst]
        music.render_wind(notes, synth, buf, pan_pos=0.05, **kw)
        if T.get("lead_double"):    # a quiet bell doubling one octave up on the struck onsets
            for nt in notes:
                place(buf, STRUCK[T["lead_double"]](nt["m"] + 12, nt["v"] * 0.22, nt["d"]), nt["t"])
    else:
        fn = STRUCK[inst]
        for nt in notes:
            place(buf, fn(nt["m"], nt["v"], nt["d"]), nt["t"])
        if T.get("lead_echo"):       # soft lower third/sixth on long notes (two-voice music box)
            for nt in notes:
                if nt["d"] >= 1.5 * music.BEAT:
                    m2 = music.sstep(music.PROG[nt["bar"]], nt["m"], -2)
                    place(buf, fn(m2, nt["v"] * 0.3, nt["d"]), nt["t"] + 0.012)
    if T.get("lead_fx") == "gramophone":
        buf = bp(buf, 350, 3800)
        n = len(buf)
        crackle = np.zeros(n)
        idx = dsp.RNG.integers(0, music.L, size=int(music.L / SR * 18))
        crackle[idx] = dsp.RNG.uniform(-0.6, 0.6, size=len(idx))
        crackle = hp(crackle, 1500) + lp(noise(n), 2500) * 0.004
        crackle[music.L:] = 0
        buf = buf + to_stereo(crackle) * 0.5
    if T.get("lead_fx") == "crush":
        buf = bitcrush(buf, bits=6, hold=3)
    return finish(buf, rt=T.get("lead_rt", 2.8), mix=T.get("lead_wet", 0.4), seed=seed_of(T, "lead_rv") % 50,
                  target=-21.0)


# ------------------------------------------------------------------------------------------- roles: pad
def sustained_segments(voice):
    segs = []
    for bar in range(16):
        m = music.PAD_VOICING[bar][voice]
        if segs and segs[-1][0] == m:
            segs[-1][2] += 1
        else:
            segs.append([m, bar, 1])
    return segs


def organ_tone(f, n):
    ph = np.cumsum(f) / SR
    y = sum(a * np.sin(2 * np.pi * ph * r) for r, a in ((0.5, .5), (1, 1), (2, .55), (3, .25), (4, .2), (6, .07)))
    return y * 0.3


def accordion_tone(f, n):
    y = pulse(f * 2 ** (-9 / 1200), n, duty=0.45) + pulse(f * 2 ** (11 / 1200), n, duty=0.45) + 0.5 * saw(f * 0.5, n)
    y = lp(y, 2400, 2)
    y = y + 0.8 * reson(y, 700, 2)
    return y * 0.22


def synth_tone(f, n):
    y = sum(saw(f * 2 ** (d / 1200), n) for d in (-14, -6, 0, 7, 15))
    return lp(y, 1500, 2) * 0.12


def glass_tone(f, n):
    ph = np.cumsum(f) / SR
    y = np.sin(2 * np.pi * ph) + 0.3 * np.sin(4 * np.pi * ph) + 0.1 * np.sin(8 * np.pi * ph)
    t = tvec(n)
    return y * (1 + 0.25 * np.sin(2 * np.pi * 0.7 * t + f[0] % 6)) * 0.25


TONES = {"organ": organ_tone, "accordion": accordion_tone, "synth": synth_tone, "glass": glass_tone}


def stem_pad(T):
    kind = T.get("pad", "orch")
    if kind == "orch":
        return music.stem_pad()
    dsp.reseed(seed_of(T, "pad"))
    buf = new_buf()
    tone = TONES.get(kind)
    for v in range(5):
        for m, bar0, nb in sustained_segments(v):
            gate = nb * music.BAR
            rel = 1.4
            n = secs(gate + rel + 0.2)
            f = np.full(n, float(midi_hz(m))) * drift(n, 3, 0.5)
            if kind == "choir":
                if v == 0:
                    sig = music.string_ens(f, n, detunes=(-5, 5), lp_fc=700) * 0.6
                else:
                    sig = music.choir(f, n, music.OO if v % 2 else music.AH) * 0.7
                env = adsr(n, 1.2, 1.0, 1.0, rel, note_len=gate)
            else:
                sig = tone(f, n)
                if v == 0:
                    sig = sig * 0.9
                env = adsr(n, 0.35 if kind != "glass" else 0.8, 0.6, 0.9, rel, note_len=gate)
                if kind == "accordion":   # bellows: a small swell on every beat
                    t = tvec(n)
                    env = env * (0.8 + 0.2 * np.sin(np.pi * ((t / music.BEAT) % 1.0)))
                sig = pan(sig, (-0.5, -0.25, 0.0, 0.25, 0.5)[v])
            sig = to_stereo(sig) * env[:, None]
            place(buf, sig, bt(bar0) - 0.15)
    if kind in ("organ", "synth"):
        buf = chorus(buf, depth_ms=4 if kind == "organ" else 7, rate=5.5 if kind == "organ" else 0.25, mix=0.4)
    if kind == "synth":
        t = tvec(len(buf))
        buf = buf * (0.85 + 0.15 * np.sin(2 * np.pi * t / (music.BAR * 2)))[:, None]
    if T.get("pad_crush"):
        buf = bitcrush(buf, bits=7, hold=2)
    return finish(buf, rt=3.6, mix=0.5, hicut=5000, seed=12)


def stem_pad_ep(T):
    """Electric-piano comping (living room): chord stabs on 1 and the 'and' of 2."""
    dsp.reseed(seed_of(T, "pad"))
    buf = new_buf()
    for bar in range(16):
        vo = music.PAD_VOICING[bar]
        hits = [(0, 1.5, .8), (1.5, 0.5, .55), (2.5, 1.5, .65)] if bar % 2 == 0 else [(0, 2, .8), (3, 1, .5)]
        for beat, d, v in hits:
            for m in vo[1:]:
                place(buf, inst_ep(m, hum_v(v * 0.45, 0.05), d * music.BEAT), bt(bar, beat) + hum_t(0.006))
            place(buf, inst_ep(vo[0] + 12, v * 0.35, d * music.BEAT), bt(bar, beat))
    return finish(buf, rt=2.2, mix=0.35, seed=12)


# ------------------------------------------------------------------------------------------- roles: pulse / color
def drop_blip(f0=900, vel=1.0):
    n = secs(0.18)
    t = tvec(n)
    f = f0 * (1 + 0.9 * (1 - np.exp(-t / 0.02)))
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_env(n, 0.035, 0.0005)
    return y * vel


def chop(vel=1.0):
    n = secs(0.12)
    y = bp(noise(n), 900, 5000) * exp_env(n, 0.012, 0.0003) + membrane(240, 0.12, drop=1.3, tau=0.03, noise_amt=0.2)
    return y * vel * 0.7


def knock(f0=160, vel=1.0):
    y = metal(f0, 0.5, tau=0.35, bright=0.5) * 0.5 + membrane(f0 * 0.6, 0.5, drop=1.3, tau=0.08, noise_amt=0.4)
    return lp(y, 3500) * vel


def creak(vel=1.0, dur=0.9):
    n = secs(dur)
    t = tvec(n)
    pulses = np.zeros(n)
    rate = 38 + 30 * np.sin(np.pi * t / dur)
    ph = np.cumsum(rate) / SR
    pulses[np.nonzero(np.diff(np.floor(ph)) > 0)[0]] = 1.0
    y = reson(pulses, 620, 9) + 0.5 * reson(pulses, 1450, 12)
    return y * np.sin(np.pi * t / dur) ** 0.7 * vel * 0.6


def cricket(vel=1.0):
    n = secs(0.16)
    t = tvec(n)
    am = (np.sin(2 * np.pi * 55 * t) > 0.2).astype(float)
    y = np.sin(2 * np.pi * 4600 * t) * am * np.sin(np.pi * t / 0.16)
    return y * vel


def frog(vel=1.0, f=180):
    n = secs(0.26)
    t = tvec(n)
    src = pulse(f * (1 - 0.15 * t / 0.26), n, duty=0.15)
    y = reson(src, 420, 4) + 0.5 * reson(src, 1100, 6)
    return y * np.sin(np.pi * t / 0.26) ** 2 * vel * 0.3


def static_burst(dur=0.5, vel=1.0):
    n = secs(dur)
    y = hp(noise(n), 1500) * (0.6 + 0.4 * (dsp.RNG.random(n) > 0.6))
    return y * np.sin(np.pi * tvec(n) / dur) ** 0.5 * vel * 0.25


def click_digital(vel=1.0):
    n = secs(0.03)
    y = bitcrush(pulse(dsp.RNG.uniform(800, 3000), n, duty=0.5) * exp_env(n, 0.006), bits=3, hold=6)
    return y * vel * 0.5


def drone_noise(lo, hi, gain, breath=2.0):
    n = music.L
    y = music.circ_filter(noise(n), lambda z: bp(z, lo, hi) if lo > 0 else lp(z, hi, 2)) * gain
    t = tvec(n)
    return y * (0.6 + 0.4 * np.sin(2 * np.pi * t / (breath * music.BAR)) ** 2)


def hum_tone(m, gain=0.08):
    n = music.L
    f = float(midi_hz(m))
    t = tvec(n)
    y = np.sin(2 * np.pi * f * t) + 0.5 * np.sin(4 * np.pi * f * t) + 0.2 * np.sin(6 * np.pi * f * t)
    return y * gain * (0.8 + 0.2 * np.sin(2 * np.pi * t / music.BAR))


def heart(buf, beats=(0, 2), vel=0.8):
    for bar in range(16):
        for b in beats:
            place(buf, music.heartbeat_sound(vel), bt(bar, b))
            place(buf, music.heartbeat_sound(vel * 0.6, dub=True), bt(bar, b) + 0.24)


def ticks(buf, per_beat=1, vel=0.9, tock_every=1, pan_w=0.25):
    for bar in range(16):
        for k in range(4 * per_beat):
            t = bt(bar, k / per_beat) + hum_t(0.002)
            tock = (k // tock_every) % 2 == 1
            place(buf, pan(music.tick_sound(vel * hum_v(1, 0.1) * (1.2 if k % per_beat == 0 else 0.6), tock=tock),
                           pan_w if tock else -pan_w), t)


def stem_pulse(T):
    kind = T.get("pulse", "heart_clock")
    if kind == "heart_clock":
        return music.stem_pulse()
    dsp.reseed(seed_of(T, "pulse"))
    buf = new_buf()
    tonic = T["tonic"]
    if kind == "drips":
        heart(buf, (0,), 0.7)
        cells = [0, 0.75, 1.5, 2.5, 3.0, 3.25]
        for bar in range(16):
            for i, b in enumerate(cells):
                f = 700 + 500 * ((bar * 7 + i * 3) % 5) / 4
                place(buf, pan(drop_blip(f, hum_v(0.5 if i % 2 else 0.8, 0.1)), 0.6 * np.sin(bar + i)), bt(bar, b) + hum_t(0.004))
        add(buf, to_stereo(drone_noise(0, 90, 0.2)), 0)
    elif kind == "kitchen":
        for bar in range(16):
            for e in range(8):
                v = 1.0 if e % 2 == 0 else 0.55
                if bar % 4 == 3 and e >= 4:
                    for s in (0, 0.25):
                        place(buf, pan(chop(0.8), 0.2), bt(bar, e * 0.5 + s))
                    continue
                place(buf, pan(chop(hum_v(v, 0.1)), 0.2), bt(bar, e * 0.5) + hum_t(0.003))
        n = music.L
        sim = music.circ_filter(noise(n), lambda z: bp(z, 300, 1800)) * 0.05
        sim *= 0.5 + 0.5 * (dsp.RNG.random(n // 2000 + 1).repeat(2000)[:n] > 0.7)
        add(buf, to_stereo(lp(sim, 2000)), 0)
        heart(buf, (0,), 0.5)
    elif kind == "basement":
        cells = [0, 0.75, 1.5, 2.0, 3.0]
        for bar in range(16):
            for i, b in enumerate(cells):
                place(buf, pan(knock(140 + 20 * (i % 3), hum_v(0.9 if i == 0 else 0.55, 0.1)), -0.3 + 0.15 * i), bt(bar, b) + hum_t(0.004))
            if bar % 2 == 1:
                place(buf, pan(drop_blip(600, 0.35), 0.5), bt(bar, 2.5))
        add(buf, to_stereo(hum_tone(in_range(tonic, 36) - 12, 0.06)), 0)
        add(buf, to_stereo(drone_noise(0, 80, 0.2, 4)), 0)
    elif kind == "attic":
        ticks(buf, 1, 1.0)
        for bar in range(0, 16, 2):
            place(buf, pan(creak(0.8, 1.1), 0.5 if bar % 4 else -0.5), bt(bar, 2.5))
        add(buf, to_stereo(drone_noise(200, 900, 0.03, 4)), 0)
        heart(buf, (0,), 0.5)
    elif kind == "master":
        for bar in range(16):
            for b in (0, 2):
                place(buf, pan(music.tick_sound(1.3, tock=b == 2) * 0.6 + 0.0, -0.2 if b else 0.2), bt(bar, b))
                place(buf, lp(membrane(90, 0.4, drop=1.1, tau=0.1, noise_amt=0.2), 400) * 0.6, bt(bar, b))
        n = music.L
        t = tvec(n)
        br = music.circ_filter(noise(n), lambda z: bp(z, 300, 1400)) * 0.06
        br *= np.sin(np.pi * ((t / (2 * music.BAR)) % 1.0)) ** 3
        add(buf, to_stereo(br), 0)
        heart(buf, (0, 2), 0.7)
    elif kind == "living":
        ticks(buf, 2, 0.8)
        for bar in range(16):
            if bar % 2 == 1:
                place(buf, pan(static_burst(0.6, 1.0), 0.3), bt(bar, 3))
        add(buf, to_stereo(hum_tone(in_range(tonic, 24), 0.03)), 0)
        add(buf, to_stereo(drone_noise(2500, 7000, 0.012, 1)), 0)
        heart(buf, (0,), 0.6)
    elif kind == "backyard":
        for bar in range(16):
            for k in range(12):
                if k % 3 == 2:
                    continue
                place(buf, pan(cricket(hum_v(0.12 if k % 3 == 0 else 0.07)), 0.6 if bar % 2 else -0.5), bt(bar, k / 3) + hum_t(0.003))
            for b in (1.5, 3.5):
                place(buf, pan(frog(hum_v(0.8), 160 + 25 * (bar % 3)), -0.3), bt(bar, b))
        add(buf, to_stereo(drone_noise(150, 700, 0.03, 2)), 0)
        heart(buf, (0,), 0.55)
    elif kind == "roof":
        n = music.L
        t = tvec(n)
        w = music.circ_filter(noise(n), lambda z: bp(z, 250, 1600)) * 0.08
        w *= 0.4 + 0.6 * np.sin(np.pi * ((t / (2 * music.BAR)) % 1.0)) ** 2
        add(buf, np.stack([w, np.roll(w, secs(0.3))], axis=1), 0)
        for bar in range(16):
            place(buf, pan(creak(0.7, 0.6), 0.4), bt(bar, 2) + hum_t(0.01))
        heart(buf, (0, 2), 0.75)
    elif kind == "street":
        for bar in range(16):
            for b in range(4):
                place(buf, pan(music.tick_sound(1.1, tock=b % 2 == 1), 0.35 if b % 2 else -0.35), bt(bar, b))
        n = music.L
        t = tvec(n)
        eng = lp(saw(np.full(n, 41.0)) + saw(np.full(n, 41.3)), 160, 2) * 0.08
        eng *= 0.7 + 0.3 * np.sin(2 * np.pi * t / (4 * music.BAR)) ** 2
        add(buf, to_stereo(eng), 0)
        heart(buf, (0, 2), 0.7)
    elif kind == "glitch":
        pat = [0, 3, 5, 6, 8, 11, 13, 14]
        for bar in range(16):
            for k in pat if bar % 4 != 3 else range(16):
                place(buf, pan(click_digital(hum_v(0.9 if k % 4 == 0 else 0.5)), 0.7 * np.sin(k + bar)), bt(bar, k * 0.25))
            if bar % 2 == 0:
                f = float(midi_hz(ct(music.PROG[bar], bar % 3, 84)))
                n = secs(0.12)
                place(buf, pan(pulse(f, n, duty=0.5) * exp_env(n, 0.05) * 0.15, 0.4), bt(bar, 1.5))
        add(buf, to_stereo(hum_tone(in_range(tonic, 24), 0.04)), 0)
        heart(buf, (0, 2), 0.6)
    return finish(buf, rt=1.4, mix=0.2, seed=13, target=-22.0)


# ------------------------------------------------------------------------------------------- roles: bass
def pluck_bass(m, d, v):
    f = float(midi_hz(m))
    n = secs(max(d, 0.25) + 0.3)
    y = ks(f, n / SR, t60=1.2, bright=0.25, pick=0.3)[:n] + 0.6 * sine(f, n) * exp_env(n, 0.35)
    y *= adsr(n, 0.003, 0.2, 0.7, 0.12, note_len=d)
    return lp(y, 1800) * v


def tuba(m, d, v):
    n = secs(d + 0.1)
    f = float(midi_hz(m))
    y = brass_synth(np.full(n, f), adsr(n, 0.025, 0.1, 0.8, 0.06, note_len=d))
    return lp(y, 1400) * v * 2.0


def synth_bass(m, d, v):
    n = secs(d + 0.05)
    f = float(midi_hz(m))
    raw = saw(f, n) + saw(f * 1.006, n)
    y = dsp.sweep(raw, 250 + 1800 * exp_env(n, 0.05), "low", q=0.9) + 1.2 * sine(f, n)
    return sat(y * adsr(n, 0.002, 0.1, 0.6, 0.03, note_len=d) * 1.1, 1.3) * v * 0.6


def chip_bass(m, d, v):
    n = secs(d + 0.02)
    f = float(midi_hz(m))
    y = tri(f, n) * 0.8 + 0.3 * pulse(f, n, duty=0.5)
    return bitcrush(y * adsr(n, 0.001, 0.05, 0.8, 0.02, note_len=d), bits=4, hold=6) * v * 0.7


def stem_bass(T):
    kind = T.get("bass", "eighths")
    if kind == "eighths":
        return music.stem_bass()
    dsp.reseed(seed_of(T, "bass"))
    buf = new_buf()
    B = music.BEAT
    for bar in range(16):
        ch = music.PROG[bar]
        nxt = music.PROG[(bar + 1) % 16]
        r = music.BASS_ROOT[ch]
        r2 = music.BASS_ROOT[nxt]
        if kind == "walk":            # quarter-note walking pizzicato
            line = [r, ct(ch, 1, r), ct(ch, 2, r), r2 - 1 if (r2 - 1) % 12 not in music.CH[ch] else r2 + 1]
            for k, m in enumerate(line):
                place(buf, pan(pluck_bass(m, B * 0.9, hum_v(1.0 if k == 0 else 0.75)), -0.05), bt(bar, k) + hum_t(0.005))
        elif kind == "pump":          # oompah: root / fifth on 1 and 3, short
            for k, m in enumerate([r, r + 7, r, r + 7 if bar % 4 != 3 else ct(ch, 1, r)]):
                place(buf, pan(tuba(m, B * 0.55, hum_v(1.0 if k % 2 == 0 else 0.8)), 0), bt(bar, k) + hum_t(0.004))
        elif kind == "drone":         # long root + octave throbs in eighths
            n = secs(music.BAR + 0.6)
            f = np.full(n, float(midi_hz(r - 12 if r >= 36 else r)))
            sig = music.string_ens(f, n, detunes=(-6, 6), lp_fc=400) * adsr(n, 0.4, 0.5, 0.9, 0.5, note_len=music.BAR)[:, None] * 1.2
            place(buf, sig, bt(bar))
            for e in range(8):
                if e % 2 == 1:
                    place(buf, pan(music.bass_note(r, 0.5 * B * 0.6, 0.45, accent=0.2), 0), bt(bar, e * 0.5))
        elif kind == "synth16":       # driving 16ths with octave pops
            for st in range(16):
                m = r + (12 if st in (3, 7, 11, 14) else 0)
                if bar % 4 == 3 and st >= 12:
                    m = ct(ch, st - 12, r)
                place(buf, pan(synth_bass(m, 0.25 * B * 0.7, hum_v(1.0 if st % 4 == 0 else 0.65)), 0), bt(bar, st * 0.25) + hum_t(0.002))
        elif kind == "chip":
            for e in range(8):
                m = r + (12 if e % 2 else 0)
                place(buf, chip_bass(m, 0.5 * B * 0.8, 1.0 if e % 2 == 0 else 0.7), bt(bar, e * 0.5))
        elif kind == "halves":        # cello half notes with a pickup
            for k, (b, m, d) in enumerate([(0, r, 2), (2, ct(ch, 2, r - 12) if ct(ch, 2, r - 12) >= 31 else r, 1.5), (3.5, r2 + (1 if r2 < r else -1), 0.5)]):
                n = secs(d * B + 0.5)
                f = np.full(n, float(midi_hz(m)))
                sig = music.string_ens(f, n, detunes=(-5, 5), lp_fc=900, vib=vibrato_curve(n, 5, 8, 0.3, 0.5))
                sig *= adsr(n, 0.08, 0.3, 0.85, 0.3, note_len=d * B)[:, None] * 0.9
                place(buf, sig, bt(bar, b) + hum_t(0.004))
    return finish(buf, rt=1.2, mix=0.12, seed=14, lowcut=300)


# ------------------------------------------------------------------------------------------- roles: high
ARP = [[0, 1, 2, 1, 0, 1, 2, 3, 2, 1, 2, 3, 4, 3, 2, 1],
       [0, 2, 1, 3, 2, 4, 3, 5, 4, 3, 2, 3, 1, 2, 0, 1],
       [2, 1, 0, 1, 2, 3, 2, 1, 2, 3, 4, 3, 2, 3, 4, 5],
       [4, 3, 2, 1, 3, 2, 1, 0, 2, 1, 0, 1, 2, 3, 4, 5]]


def stem_high(T):
    kind = T.get("high", "trem")
    if kind == "trem":
        return music.stem_strings()
    dsp.reseed(seed_of(T, "high"))
    buf = new_buf()
    lo = T.get("high_lo", 62)
    for bar in range(16):
        ch = music.PROG[bar]
        pb, phr = bar % 4, bar // 4
        inten = 0.65 + 0.1 * phr
        pat = ARP[pb]
        if kind in ("marimba", "chiparp", "arp"):
            step = 0.25 if kind != "chiparp" else 0.125
            seq = pat if kind != "chiparp" else pat + pat
            for k, idx in enumerate(seq):
                m = ct(ch, idx, lo)
                v = hum_v((1.0 if k % 4 == 0 else 0.6) * inten, 0.06)
                t = bt(bar, k * step) + hum_t(0.003)
                if kind == "marimba":
                    place(buf, inst_marimba(m, v * 0.8, step * music.BEAT), t)
                elif kind == "chiparp":
                    place(buf, inst_chip(m, v * 0.5, step * music.BEAT * 0.8), t)
                else:
                    n = secs(step * music.BEAT * 0.9 + 0.05)
                    f = float(midi_hz(m))
                    s = lp(saw(f, n) + saw(f * 1.005, n), 2600) * adsr(n, 0.002, 0.06, 0.4, 0.03, note_len=step * music.BEAT * 0.7)
                    place(buf, pan(s * v * 0.35, 0.3 * (1 if k % 2 else -1)), t)
        elif kind == "harpsi":
            seq = [0, 2, 1, 2, 0, 2, 1, 2] if pb < 3 else [0, 1, 2, 3, 4, 3, 2, 1]
            step = 0.5
            if pb == 3:
                seq = seq + [2, 3, 4, 5, 4, 3, 2, 1]
                step = 0.25
            for k, idx in enumerate(seq):
                place(buf, inst_harpsi(ct(ch, idx, lo), hum_v(0.75 * inten, 0.06), step * music.BEAT), bt(bar, k * step) + hum_t(0.004))
        elif kind == "pizz":
            fig = [(0.5, 1), (1.5, 2), (2.5, 1), (3.0, 2), (3.5, 3)] if pb < 3 else [(k * 0.5, k % 4) for k in range(8)]
            for b, idx in fig:
                place(buf, inst_pizz(ct(ch, idx, lo), hum_v(0.8 * inten, 0.08), 0.4), bt(bar, b) + hum_t(0.004))
        elif kind == "harmonics":
            for i, idx in enumerate((1, 2)):
                m = ct(ch, idx, lo + 12)
                n = secs(music.BAR + 0.8)
                t = tvec(n)
                f = float(midi_hz(m))
                s = (np.sin(2 * np.pi * f * t) + 0.15 * np.sin(4 * np.pi * f * t)) * (0.7 + 0.3 * np.sin(2 * np.pi * 7 * t))
                s *= adsr(n, 0.3, 0.2, 0.9, 0.6, note_len=music.BAR) * 0.25 * inten
                place(buf, pan(s, -0.4 if i == 0 else 0.4), bt(bar))
            if pb == 3:
                for k in range(8):
                    place(buf, inst_harp(ct(ch, k, lo - 12), 0.45, 0.2), bt(bar, 2 + k * 0.25))
        elif kind == "fiddle":
            for k, idx in enumerate([0, 1, 2, 1, 3, 2, 1, 0] if pb % 2 == 0 else [2, 3, 4, 3, 2, 1, 2, 3]):
                n = secs(0.5 * music.BEAT + 0.1)
                f = np.full(n, float(midi_hz(ct(ch, idx, lo))))
                s = music.string_ens(f, n, detunes=(-4, 4), lp_fc=4500) * adsr(n, 0.01, 0.1, 0.6, 0.06, note_len=0.5 * music.BEAT * 0.8)[:, None]
                place(buf, s * hum_v(0.6 * inten * (1.2 if k % 2 == 0 else 0.85), 0.06), bt(bar, k * 0.5) + hum_t(0.004))
    buf = hp(buf, 150)
    return finish(buf, rt=2.2, mix=0.3, seed=15)


# ------------------------------------------------------------------------------------------- roles: drums
def kick(vel=1.0):
    y = membrane(52, 0.5, drop=2.6, drop_tau=0.03, tau=0.18, modes=((1, 1),), noise_amt=0.2, noise_lp=1200)
    return sat(y * 1.3, 1.5) * vel


def snare(vel=1.0, tone=190):
    n = secs(0.35)
    y = bp(noise(n), 1200, 9000) * exp_env(n, 0.07, 0.0005) + 0.6 * membrane(tone, 0.35, drop=1.3, tau=0.06, noise_amt=0.1)
    return y * vel * 0.8


def hat(vel=1.0, open_=False):
    n = secs(0.5 if open_ else 0.08)
    y = hp(noise(n), 7000) * exp_env(n, 0.18 if open_ else 0.02, 0.0003)
    return y * vel * 0.5


def brush(vel=1.0):
    n = secs(0.3)
    t = tvec(n)
    y = bp(noise(n), 2000, 8000) * np.sin(np.pi * t / 0.3) ** 0.8
    return y * vel * 0.4


def ride(vel=1.0):
    return hp(metal(420, 1.2, tau=0.9, bright=1.2), 2500) * vel * 0.25


def pot(f0=520, vel=1.0):
    return hp(metal(f0, 0.6, ratios=(1, 2.32, 2.71, 4.1, 5.3), tau=0.35, bright=1.0), 300) * vel * 0.5


def woodblock(f0=900, vel=1.0):
    n = secs(0.12)
    ex = noise(n) * exp_env(n, 0.002, 0.0001)
    return (reson(ex, f0, 30) + 0.4 * reson(ex, f0 * 2.6, 25)) * vel * 0.5


def timp(m, vel=1.0):
    return membrane(float(midi_hz(m)), 2.0, drop=1.05, drop_tau=0.03, tau=0.9, noise_amt=0.15, noise_lp=600) * vel


def shaker(vel=1.0):
    n = secs(0.07)
    return bp(noise(n), 3000, 11000) * np.sin(np.pi * tvec(n) / 0.07) * vel * 0.3


def clank(f0=110, vel=1.0):
    y = metal(f0, 0.9, ratios=(1, 1.83, 2.47, 3.9, 5.2, 7.1), tau=0.5, bright=0.8) + 0.4 * lp(noise(secs(0.9)), 900) * exp_env(secs(0.9), 0.04)
    return sat(y * 0.8, 1.5) * vel


def stem_drums(T):
    kind = T.get("drums", "taiko")
    if kind == "taiko":
        return music.stem_drums()
    dsp.reseed(seed_of(T, "drums"))
    buf = new_buf()
    S = 0.25
    for bar in range(16):
        pb = bar % 4
        fill = pb == 3
        ch = music.PROG[bar]
        if kind == "kit":
            for st in range(16):
                t = bt(bar, st * S) + hum_t(0.002)
                if st in (0, 6, 8, 10) or (fill and st in (14, 15)):
                    place(buf, kick(hum_v(1.0 if st in (0, 8) else 0.75, 0.05)), t)
                if st in (4, 12) or (fill and st in (13, 14, 15)):
                    place(buf, pan(snare(hum_v(0.9, 0.06)), 0.1), t)
                place(buf, pan(hat(hum_v(0.7 if st % 2 == 0 else 0.35, 0.1), open_=st == 14 and not fill), 0.35), t)
        elif kind == "brush":
            for b in (0, 2.5):
                place(buf, kick(0.6), bt(bar, b))
            for b in (1, 3):
                place(buf, pan(brush(0.9), -0.2), bt(bar, b) + hum_t(0.004))
            for k, b in enumerate((0, 1, 1.67, 2, 3, 3.67)):
                place(buf, pan(ride(hum_v(0.8 if k % 3 == 0 else 0.5)), 0.4), bt(bar, b) + hum_t(0.004))
            if fill:
                for b in (3.0, 3.33, 3.67):
                    place(buf, pan(snare(0.4, 220), 0.1), bt(bar, b))
        elif kind == "pots":
            for b in (0, 2):
                place(buf, music.taiko(0.7, f0=70), bt(bar, b))
            for b in (1, 3):
                place(buf, pan(pot(480 + 60 * (bar % 3), 0.9), -0.3), bt(bar, b) + hum_t(0.003))
            for st in range(16):
                place(buf, pan(shaker(hum_v(0.8 if st % 2 == 0 else 0.45)), 0.3), bt(bar, st * S) + hum_t(0.003))
                if st in (3, 7, 10, 15):
                    place(buf, pan(pot(1300 + 200 * (st % 3), 0.35), 0.5), bt(bar, st * S))
            if fill:
                for k, st in enumerate(range(8, 16, 2)):
                    place(buf, pan(pot(380 + 90 * k, 0.8), -0.4 + 0.25 * k), bt(bar, st * S))
        elif kind == "industrial":
            place(buf, music.boom(2.0, 60, 30, 0.6) * 0.9, bt(bar))
            for st in (6, 10) if not fill else (6, 10, 12, 13, 14, 15):
                place(buf, pan(clank(100 + 15 * (st % 4), hum_v(0.8, 0.08)), 0.3 * np.sin(st)), bt(bar, st * S) + hum_t(0.003))
            for b in (1, 3):
                n = secs(0.25)
                place(buf, pan(bp(noise(n), 500, 4000) * exp_env(n, 0.05) * 0.6, -0.2), bt(bar, b))
            place(buf, music.taiko(0.8, f0=55), bt(bar, 2))
        elif kind == "wood":
            for b in (0, 2):
                place(buf, pan(music.tom(110, 0.9), -0.2), bt(bar, b))
            for st, f0 in ((2, 1100), (4, 800), (7, 1100), (10, 800), (12, 950), (14, 1100)):
                place(buf, pan(woodblock(f0, hum_v(0.8, 0.08)), 0.4 if f0 > 900 else -0.4), bt(bar, st * S) + hum_t(0.002))
            if fill:
                for k, st in enumerate(range(8, 16)):
                    place(buf, pan(music.tom(170 - 9 * k, 0.6), 0.5 - 0.12 * k), bt(bar, st * S))
        elif kind == "timpani":
            r = in_range(root_pc(ch)[0], 41)
            place(buf, timp(r, 1.0), bt(bar))
            place(buf, timp(r + 7 if r + 7 < 55 else r - 5, 0.6), bt(bar, 2))
            if fill:
                for k in range(12):
                    place(buf, timp(r, 0.25 + 0.05 * k), bt(bar, 1 + k * 0.25))
            if bar in (0, 8):
                place(buf, to_stereo(music.gong(70, 5.0) * 0.3), bt(bar))
        elif kind == "chipkit":
            for st in range(16):
                t = bt(bar, st * S)
                if st in (0, 8, 11) or (fill and st in (14, 15)):
                    n = secs(0.15)
                    f = 160 * np.exp(-tvec(n) / 0.02) + 45
                    place(buf, bitcrush(sine(f, n) * exp_env(n, 0.07), 4, 4) * 0.8, t)
                if st in (4, 12) or (fill and st in (6, 10, 13)):
                    n = secs(0.12)
                    place(buf, bitcrush(noise(n) * exp_env(n, 0.04), 3, 8) * 0.4, t)
                if st % 2 == 0:
                    n = secs(0.03)
                    place(buf, pan(bitcrush(hp(noise(n), 6000) * exp_env(n, 0.01), 4, 2) * 0.3, 0.3), t)
        elif kind == "frame":
            place(buf, music.taiko(0.9, f0=60), bt(bar))
            for st in (0, 3, 6, 8, 11, 14):
                place(buf, pan(music.frame_drum(hum_v(0.6 if st in (0, 8) else 0.4, 0.1)), -0.25), bt(bar, st * S) + hum_t(0.004))
            for st in range(16):
                place(buf, pan(shaker(hum_v(0.7 if st % 4 == 2 else 0.4)), 0.35), bt(bar, st * S) + hum_t(0.003))
            if fill:
                for k, st in enumerate(range(12, 16)):
                    place(buf, pan(music.tom(150 - 12 * k, 0.7), 0.3 - 0.2 * k), bt(bar, st * S))
        elif kind == "water":
            for b in (0, 1.5, 2.5):
                place(buf, pan(music.tom(95, 0.9 if b == 0 else 0.6), -0.2), bt(bar, b))
            for b in (1, 3):
                n = secs(0.3)
                splash = lp(noise(n), 3000) * exp_env(n, 0.05) * 0.5
                place(buf, pan(splash, 0.2), bt(bar, b))
                place(buf, pan(drop_blip(500, 0.3), -0.2), bt(bar, b) + 0.02)
            for st in range(16):
                if st % 2 == 1:
                    place(buf, pan(drop_blip(1200 + 150 * (st % 5), 0.25), 0.5 * np.sin(st)), bt(bar, st * S))
            if fill:
                for k, st in enumerate(range(8, 16, 2)):
                    place(buf, pan(music.tom(160 - 15 * k, 0.6), 0.4 - 0.2 * k), bt(bar, st * S))
        if kind not in ("brush",) and bar in (7, 15):
            sw = music.cym_swell(music.BAR * 0.9)
            place(buf, np.stack([sw, lp(sw, 9000)], axis=1) * 0.25, bt(bar + 1) - len(sw) / SR)
    return finish(buf, rt=1.6, mix=0.18, seed=16, target=-19.5)


# ------------------------------------------------------------------------------------------- roles: color (calm themes)
def stem_color(T):
    dsp.reseed(seed_of(T, "color"))
    buf = new_buf()
    kind = T.get("color", "harp")
    for bar in range(16):
        ch = music.PROG[bar]
        if kind == "harp":         # slow quarter-note harp arpeggio + soft low root
            seq = [0, 1, 2, 3] if bar % 2 == 0 else [3, 2, 1, 2]
            for k, idx in enumerate(seq):
                place(buf, inst_harp(ct(ch, idx, 55), hum_v(0.55 if k else 0.7, 0.08), 0.5), bt(bar, k) + hum_t(0.006))
            place(buf, inst_harp(ct(ch, 0, 38), 0.6, 1.0), bt(bar))
        elif kind == "home":       # harp eighths + a far-away clock
            for k, idx in enumerate([0, 2, 1, 2, 3, 2, 1, 2]):
                place(buf, inst_harp(ct(ch, idx, 53), hum_v(0.45 if k % 2 else 0.6, 0.08), 0.4), bt(bar, k * 0.5) + hum_t(0.006))
            place(buf, inst_harp(ct(ch, 0, 36), 0.55, 1.0), bt(bar))
            for b in range(4):
                place(buf, pan(music.tick_sound(0.35, tock=b % 2 == 1), 0.6), bt(bar, b))
        elif kind == "tiptoe":     # pizzicato walking bass + clock
            r = music.BASS_ROOT[ch] + 12
            r2 = music.BASS_ROOT[music.PROG[(bar + 1) % 16]] + 12
            line = [r, ct(ch, 2, r - 12), ct(ch, 1, r), r2 + (1 if r2 < r else -1)]
            for k, m in enumerate(line):
                place(buf, inst_pizz(m, hum_v(0.85 if k == 0 else 0.6, 0.08), 0.4), bt(bar, k) + hum_t(0.005))
            for b in range(8):
                place(buf, pan(music.tick_sound(0.8 if b % 2 == 0 else 0.35, tock=(b // 2) % 2 == 1), 0.3 if (b // 2) % 2 else -0.3), bt(bar, b * 0.5))
    return finish(buf, rt=2.6, mix=0.35, seed=17, target=-21.0)


# ------------------------------------------------------------------------------------------- heroes
def stem_hero(T, which):
    return {"h_fire": music.stem_h_fire, "h_poison": music.stem_h_poison,
            "h_water": music.stem_h_water, "h_elec": music.stem_h_elec}[which]()


BATTLE_ROLES = ["lead", "pad", "pulse", "bass", "high", "drums", "h_fire", "h_poison", "h_water", "h_elec"]
CALM_ROLES = ["lead", "pad", "color"]



# ------------------------------------------------------------------------------------------- glitch room: the music itself glitches
# One shared plan of edits, applied identically to every stem of the theme, so the whole mix stutters, drops out,
# reverses and "crashes" together, always on the beat grid. (bar, beat, length in beats, kind[, slice in beats])
# Nothing touches the last 1/8 beat of the loop, so the seam stays the untouched original audio.
GLITCH_PLAN = [
    (1, 3.5, 0.5, "stutter", 1 / 8),
    (2, 2.75, 0.25, "dropout"),
    (3, 3.0, 1.0, "roll"),                 # 1/8 -> 1/16 -> 1/32 slices, a buffer "revving up"
    (5, 1.5, 0.5, "reverse"),
    (6, 1.0, 0.125, "dropout"), (6, 3.25, 0.125, "dropout"),
    (7, 2.0, 2.0, "tapestop"),             # the system "crashes" ... (glitch stem: power-down sweep)
    (8, 0.0, 0.5, "dropout"),              # ... silence, then the glitch stem's reboot chime
    (9, 1.5, 0.5, "stutter", 1 / 4),
    (10, 0.0, 2.0, "crush"),
    (11, 3.0, 1.0, "roll"),
    (12, 2.5, 0.25, "skip"),               # CD skip: jumps back half a beat
    (13, 0.5, 0.25, "dropout"), (13, 2.5, 0.5, "reverse"),
    (14, 2.0, 2.0, "stutter", 1 / 4),
    (15, 3.0, 0.875, "roll"),
]


def glitch_fx(y):
    """Apply GLITCH_PLAN to a finished loop stem (length L, stereo)."""
    y = y.copy()
    src = y.copy()
    B = music.BEAT_N
    xf = secs(0.003)
    for ev in GLITCH_PLAN:
        bar, beat, dur, kind = ev[:4]
        s = int(round((bar * 4 + beat) * B))
        e = min(int(round((bar * 4 + beat + dur) * B)), music.L - B // 8)
        n = e - s
        if n <= 2 * xf:
            continue
        seg = src[s:e]
        if kind == "dropout":
            r = np.zeros_like(seg)
        elif kind == "reverse":
            r = seg[::-1].copy()
        elif kind == "crush":
            r = bitcrush(seg * 1.3, bits=4, hold=10) * 0.75
        elif kind == "skip":
            back = int(B * 0.5)
            r = src[s - back:s - back + n].copy()
        elif kind in ("stutter", "roll"):
            r = np.zeros_like(seg)
            pos = 0
            k = 0
            while pos < n:
                if kind == "stutter":
                    sl = int(B * ev[4])
                else:                           # roll: thirds of the event at 1/8, 1/16, 1/32
                    sl = int(B / 8 / 2 ** min(2, int(3 * pos / n)))
                sl = max(sl, 64)
                piece = src[s:s + sl].copy()
                f = min(secs(0.0015), sl // 4)
                w = np.ones(sl)
                w[:f] = np.linspace(0, 1, f)
                w[-f:] = np.linspace(1, 0, f)
                piece *= (w * (0.92 ** k))[:, None]
                m = min(sl, n - pos)
                r[pos:pos + m] = piece[:m]
                pos += sl
                k += 1
        elif kind == "tapestop":
            t = np.arange(n) / n
            speed = (1 - t) ** 1.6
            idx = np.cumsum(speed)
            idx = np.clip(idx, 0, n - 1)
            i0 = idx.astype(int)
            fr = idx - i0
            i1 = np.minimum(i0 + 1, n - 1)
            r = seg[i0] * (1 - fr)[:, None] + seg[i1] * fr[:, None]
            r = lp(r, 6000) * (1 - t ** 3)[:, None]
        else:
            continue
        w = np.ones(n)
        w[:xf] = np.linspace(0, 1, xf)
        w[-xf:] = np.linspace(1, 0, xf)
        y[s:e] = y[s:e] * (1 - w)[:, None] + r * w[:, None]
    return y


def chip_beep(m, dur, vel=1.0, duty=0.25):
    n = secs(dur)
    f = float(midi_hz(m))
    y = pulse(f, n, duty=duty) * adsr(n, 0.001, 0.03, 0.7, 0.01, note_len=dur * 0.85)
    return bitcrush(y * 0.7, bits=4, hold=5) * vel


def data_chatter(dur, vel=1.0):
    """Sample-and-hold 'data' noise: a new random pitch every 1/32 beat."""
    n = secs(dur)
    step = max(64, music.BEAT_N // 8)
    f = np.repeat(dsp.RNG.uniform(300, 3200, size=n // step + 1), step)[:n]
    y = pulse(f, n, duty=0.5) * 0.5 + bitcrush(noise(n), 2, 12) * 0.25
    return y * np.sin(np.pi * tvec(n) / (n / SR)) ** 0.3 * vel * 0.5


def modem(dur, vel=1.0):
    n = secs(dur)
    t = tvec(n)
    f = 1200 + 900 * np.sin(2 * np.pi * 7 * t) + 600 * (dsp.RNG.random(n // 400 + 1).repeat(400)[:n] > 0.5)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.4 * np.sin(2 * np.pi * 2100 * t) * (t % 0.1 < 0.05)
    return hp(y, 400) * np.minimum(1, (n / SR - t) / 0.05) * vel * 0.35


def power_down(dur, vel=1.0):
    n = secs(dur)
    t = tvec(n) / (n / SR)
    f = 40 + 900 * (1 - t) ** 2.2
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.3 * pulse(f, n, duty=0.5)
    return y * (1 - t) ** 0.5 * vel * 0.5


def stem_glitchfx(T):
    """The glitch room's extra stem: error beeps on the chords, data chatter, modem chirps, CD-skip clicks,
    and a crash (power-down at bar 8) + reboot chime (bar 9) that line up with GLITCH_PLAN."""
    dsp.reseed(seed_of(T, "glitch"))
    buf = new_buf()
    B = music.BEAT
    for bar in range(16):
        ch = music.PROG[bar]
        # error beeps, 3-3-2 on 16ths, every other bar, chord tones high up
        if bar % 2 == 0 and bar not in (8,):
            for k, st in enumerate((0, 3, 6)):
                m = ct(ch, (bar // 2 + k) % 3, 84)
                place(buf, pan(chip_beep(m, 0.2 * B, 0.55 if k else 0.7), 0.5 if k % 2 else -0.5), bt(bar, st * 0.25))
        # CD-skip clicks: a little triplet of ticks before beat 3
        if bar % 4 == 1:
            for k in range(3):
                place(buf, pan(click_digital(0.9), 0.3), bt(bar, 1.75 + k / 12))
        # data chatter on the 'and' of 4 every 4th bar
        if bar % 4 == 2:
            place(buf, pan(data_chatter(0.5 * B, 0.9), -0.4), bt(bar, 3.5))
    place(buf, pan(modem(1.0 * B, 0.9), 0.35), bt(3, 2))
    place(buf, pan(modem(1.0 * B, 0.9), -0.35), bt(11, 2))
    place(buf, pan(data_chatter(1.0 * B, 1.0), 0.0), bt(14, 0.5))
    place(buf, power_down(2.0 * B, 1.0), bt(7, 2))
    for k, idx in enumerate((0, 1, 2, 3, 4)):              # reboot chime after the half-beat of silence
        place(buf, pan(chip_beep(ct(music.PROG[8], idx, 72), 0.3 * B, 0.6, duty=0.5), -0.4 + 0.2 * k), bt(8, 0.5 + k * 0.25))
    for bar in range(16):
        if bar % 4 == 3:                                    # buzz under the 'roll' fills
            n = secs(0.9 * B)
            place(buf, pan(bitcrush(saw(np.full(n, 55.0 * (1 + bar / 16)), n) * 0.4, 3, 16) * exp_env(n, 0.3), 0), bt(bar, 3.0))
    return finish(buf, rt=1.2, mix=0.15, seed=21, target=-21.0)


def render(T, role):
    apply_grid(T)
    y = _render(T, role)
    if T.get("glitch_fx") and role != "glitch":
        y = glitch_fx(y)
    return y


def _render(T, role):
    if role == "glitch":
        return stem_glitchfx(T)
    if role == "lead":
        if T.get("lead") == "lullaby":
            return music.stem_lullaby()
        return stem_lead(T)
    if role == "pad":
        return stem_pad_ep(T) if T.get("pad") == "ep" else stem_pad(T)
    if role.startswith("h_"):
        return stem_hero(T, role)
    return {"pulse": stem_pulse, "bass": stem_bass, "high": stem_high, "drums": stem_drums, "color": stem_color}[role](T)


# ------------------------------------------------------------------------------------------- the themes
# shift = semitones from D (the one-shot stingers are written in D minor; the game pitch-shifts them
# to the theme's key, so every key stays within 3 semitones of D).
def M(**kw):
    return kw


THEMES = [
    # --- calm -------------------------------------------------------------------------------------
    M(id="title", name="摇篮曲（标题）", kind="calm", bpm=72, tonic=2, scale=MINOR, shift=0,
      prog=PROG_NURSERY, lead="lullaby", pad="orch", color="harp"),
    M(id="safehouse", name="安全屋：夜灯下", kind="calm", bpm=80, tonic=5, scale=MAJOR, shift=0,
      prog=["F", "C", "Dm", "Bb", "F", "C", "Bb", "C", "Dm", "Am", "Bb", "F", "Gm", "C", "Fsus4", "F"],
      lead="celesta", lead_lo=72, lead_echo=True, pad="glass", color="home", lift=0,
      melody=dict(a=[(0, 2, 1.5), (1.5, 1, .5), (2, 0, 1), (3, 1, 1)], b=[(0, 2, 1), (1, 3, 1), (2, 2, 2)],
                  c=[(0, 1, .5), (.5, 2, .5), (1, 3, 1), (2, 4, 1.5), (3.5, 3, .5)], d=[(0, 2, 3)], end=[(0, 0, 4)])),
    M(id="corridor", name="走廊：踮脚", kind="calm", bpm=100, tonic=2, scale=MINOR, shift=0,
      prog=["Dm", "C", "Bb", "A", "Dm", "C", "Bb", "A", "Gm", "Dm", "Eb", "A", "Dm", "Bb", "Asus4", "A"],
      lead="toy", lead_lo=74, pad="choir", color="tiptoe",
      melody=dict(a=[(0, 0, .5), (1, 1, .5), (1.5, 2, .5), (3, 1, .5)], b=[(.5, 2, .5), (1, (2, -1), .5), (2, 0, 1)],
                  c=[(0, 2, .5), (.5, 3, .5), (1, 2, .5), (2, 1, 1.5)], d=[(0, 0, 2)],
                  end=[(0, 0, 1), (2, (0, -1), .5), (2.5, 0, 1.5)])),
    # --- battle: one per house --------------------------------------------------------------------
    M(id="bathroom", name="浴室：玻璃水滴", kind="battle", bpm=84, tonic=4, scale=MINOR, shift=2,
      prog=["Em", "C", "Am", "B", "Em", "G", "D", "B", "C", "D", "Em", "Am", "C", "Am", "Bsus4", "B"],
      lead="glass", lead_lo=72, pad="choir", pulse="drips", bass="walk", high="harmonics", high_lo=64, drums="water",
      melody=dict(a=[(0, 2, 1), (1, 1, .5), (1.5, 2, .5), (2, 3, 1.5), (3.5, (3, -1), .5)], b=[(0, 2, 2), (2, 1, 1), (3, 0, 1)],
                  c=[(0, 0, .5), (.5, 1, .5), (1, 2, .5), (1.5, 3, .5), (2, 4, 1.5), (3.5, 3, .5)], d=[(0, 1, 3), (3, (1, 1), 1)],
                  end=[(0, 0, 4)])),
    M(id="kitchen", name="厨房：锅碗瓢盆", kind="battle", bpm=105, tonic=0, scale=MINOR, shift=-2,
      prog=["Cm", "Fm", "G", "Cm", "Ab", "Fm", "G", "G", "Cm", "Bb", "Ab", "G", "Fm", "Ab", "Gsus4", "G"],
      lead="toy", lead_lo=72, pad="accordion", pulse="kitchen", bass="pump", high="marimba", high_lo=67, drums="pots",
      melody=dict(a=[(0, 0, .5), (.5, 1, .25), (.75, 2, .25), (1, 3, .5), (1.5, 2, .5), (2, 1, .5), (2.5, 2, .5), (3, 0, 1)],
                  b=[(0, (2, 1), .5), (.5, 2, .5), (1, 1, .5), (1.5, 0, .5), (2, 1, 1), (3, ("c", 0, -1), .5), (3.5, 0, .5)],
                  c=[(0, 3, .25), (.25, 2, .25), (.5, 1, .25), (.75, 2, .25), (1, 3, .5), (1.5, 4, .5), (2, 3, 1), (3, 2, 1)],
                  d=[(0, 1, .5), (.5, 0, .5), (1, 1, 1), (2, 2, 2)], end=[(0, 0, .5), (.5, 1, .5), (1, 0, 3)])),
    M(id="basement", name="地下室：锅炉与水管", kind="battle", bpm=75, tonic=1, scale=MINOR, shift=-1,
      prog=["C#m", "D", "C#m", "G#", "C#m", "A", "D", "G#", "F#m", "A", "G#m", "D", "C#m", "D", "G#sus4", "G#"],
      lead="musicbox", lead_lo=61, lead_echo=True, pad="choir", pulse="basement", bass="drone", high="harmonics", high_lo=61,
      drums="industrial", lift=0,
      melody=dict(a=[(0, 2, 2), (2, 1, 1), (3, ("c", 1, 1), 1)], b=[(0, 0, 3), (3.5, 1, .5)],
                  c=[(0, 3, 1.5), (1.5, 2, .5), (2, 1, 2)], d=[(0, 0, 4)], end=[(0, 1, 2), (2, 0, 2)])),
    M(id="attic", name="阁楼：旧唱片", kind="battle", bpm=90, tonic=3, scale=MINOR, shift=1,
      prog=["Ebm", "Bb", "Ebm", "Db", "Gb", "Db", "Cb", "Bb", "Abm", "Ebm", "Cb", "Bb", "Ebm", "Abm", "Bbsus4", "Bb"],
      lead="musicbox", lead_lo=72, lead_fx="gramophone", pad="organ", pulse="attic", bass="walk", high="harpsi", high_lo=63,
      drums="wood",
      melody=dict(a=[(0, 2, 1.33), (1.33, 1, .67), (2, 0, 1), (3, 1, 1)], b=[(0, 2, 1), (1, 3, 1), (2, 2, 1.33), (3.33, 1, .67)],
                  c=[(0, 4, 2), (2, 3, .67), (2.67, 2, .67), (3.33, 1, .67)], d=[(0, 1, 3)], end=[(0, 0, 4)])),
    M(id="master", name="主卧：大人的梦", kind="battle", bpm=70, tonic=11, scale=MINOR, shift=-3,
      prog=["Bm", "Em", "F#", "Bm", "G", "D", "Em", "F#", "Bm", "A", "G", "F#", "Em", "G", "F#sus4", "F#"],
      lead="voice", lead_lo=71, lead_double="celesta", pad="orch", pulse="master", bass="halves", high="harmonics", high_lo=66,
      drums="timpani", lift=0,
      melody=dict(a=[(0, 2, 3), (3, 3, 1)], b=[(0, 4, 2), (2, 3, 1), (3, 2, 1)], c=[(0, 1, 1), (1, 2, 1), (2, 3, 2)],
                  d=[(0, 2, 4)], end=[(0, 0, 4)])),
    M(id="living", name="客厅：雪花屏", kind="battle", bpm=98, tonic=5, scale=MINOR, shift=3,
      prog=["Fm7", "Bbm7", "Eb7", "Abmaj7", "Dbmaj7", "Bbm7", "C7", "C7", "Fm7", "Fm7", "Bbm7", "Eb7", "Dbmaj7", "Bbm7", "Csus4", "C7"],
      lead="theremin", lead_lo=67, pad="ep", pulse="living", bass="walk", high="pizz", high_lo=65, drums="brush", lift=0,
      melody=dict(a=[(0, 2, 1.5), (1.5, (2, -1), .5), (2, 1, 2)], b=[(.5, 0, .5), (1, 1, .5), (1.5, 2, .5), (2, 3, 2)],
                  c=[(0, 3, 1), (1, (3, -1), .5), (1.5, 2, 1.5), (3, 1, 1)], d=[(0, 1, 4)], end=[(0, 0, 4)])),
    M(id="backyard", name="后院：萤火与蛙鸣", kind="battle", bpm=100, tonic=4, scale=DORIAN, shift=2,
      prog=["Em", "D", "Em", "C", "G", "D", "Em", "B", "Em", "A", "Em", "D", "C", "D", "Bsus4", "B"],
      lead="flute", lead_lo=76, pad="orch", pulse="backyard", bass="walk", high="fiddle", high_lo=64, drums="frame", lift=0,
      melody=dict(a=[(0, 0, .5), (.5, 1, .5), (1, 2, 1), (2, (2, 1), .5), (2.5, 2, .5), (3, 1, 1)],
                  b=[(0, 2, .5), (.5, (2, -1), .5), (1, 1, .5), (1.5, 0, .5), (2, 1, 1.5), (3.5, 2, .5)],
                  c=[(0, 3, 1), (1, 2, .5), (1.5, 3, .5), (2, 4, 1.5), (3.5, 3, .5)], d=[(0, 2, 1), (1, 1, 1), (2, 0, 2)],
                  end=[(0, 0, 3)])),
    M(id="roof", name="屋顶：风与风向标", kind="battle", bpm=108, tonic=0, scale=MINOR, shift=-2,
      prog=["Cm", "Ab", "Eb", "Bb", "Cm", "Ab", "Fm", "G", "Ab", "Bb", "Cm", "Eb", "Ab", "Fm", "Gsus4", "G"],
      lead="ocarina", lead_lo=74, pad="choir", pulse="roof", bass="eighths", high="trem", drums="taiko", lift=0,
      melody=dict(a=[(0, 0, 1), (1, 1, 1), (2, 3, 2)], b=[(0, (3, -1), 1), (1, 2, 1), (2, 1, 2)],
                  c=[(0, 2, 1.5), (1.5, 3, .5), (2, 4, 2)], d=[(0, 3, 2), (2, 2, 2)], end=[(0, 0, 4)])),
    M(id="street", name="门外的路：车灯", kind="battle", bpm=112, tonic=2, scale=MINOR, shift=0,
      prog=["Dm", "Dm", "Bb", "C", "Dm", "Dm", "Gm", "A", "Bb", "C", "Dm", "F", "Gm", "Bb", "Asus4", "A"],
      lead="synthlead", lead_lo=69, pad="synth", pulse="street", bass="synth16", high="arp", high_lo=62, drums="kit", lift=0,
      melody=dict(a=[(0, 2, .75), (.75, 2, .75), (1.5, 1, .5), (2, 3, 1), (3, 2, .5), (3.5, 1, .5)], b=[(0, 0, 1.5), (1.5, 1, .5), (2, 2, 2)],
                  c=[(0, 3, .5), (.5, 4, .5), (1, 3, .5), (1.5, 2, .5), (2, 3, 1.5), (3.5, 4, .5)], d=[(0, 1, 2), (2, (1, -1), 2)],
                  end=[(0, 0, 4)])),
    M(id="glitch", name="未完成的房间", kind="battle", bpm=120, tonic=1, scale=MINOR, shift=-1,
      prog=["C#m", "C#m", "C", "G#", "C#m", "A", "Bb", "G#", "F#m", "G", "F#m", "C#m", "A", "Bb", "G#sus4", "G#"],
      lead="chiplead", lead_lo=72, pad="synth", pad_crush=True, pulse="glitch", bass="chip", high="chiparp", high_lo=72,
      drums="chipkit", lift=0, glitch_fx=True, extra_roles=["glitch"],
      melody=dict(a=[(0, 0, .25), (.25, 2, .25), (.5, 4, .5), (1, 3, .5), (1.5, 2, .25), (1.75, ("c", 2, -1), .25), (2, 1, 1), (3, 4, .5), (3.5, 0, .5)],
                  b=[(0, 2, .5), (.5, 2, .5), (1, ("c", 2, 1), .5), (1.5, 3, .5), (2, 1, 2)],
                  c=[(0, 4, .25), (.25, 3, .25), (.5, 2, .25), (.75, 1, .25), (1, 0, 1), (2, 4, 1), (3, ("c", 4, -1), 1)],
                  d=[(0, 1, 4)], end=[(0, 0, 2), (2, ("c", 0, 1), .25), (2.25, 0, 1.75)])),
    # --- bosses -----------------------------------------------------------------------------------
    M(id="boss", name="Boss：噩梦本体", kind="battle", bpm=100, tonic=2, scale=MINOR, shift=0,
      prog=["Dm", "Eb", "Dm", "A", "Dm", "Bb", "Gm", "A", "Bb", "Eb", "Dm", "Gm", "Bb", "Gm", "Asus4", "A"],
      lead="brass", lead_lo=57, pad="choir", pulse="heart_clock", bass="eighths", high="trem", drums="taiko", lift=0,
      melody=dict(a=[(0, 0, 2), (2, 1, 1), (3, ("c", 1, 1), 1)], b=[(0, 2, 3), (3, 1, 1)], c=[(0, 0, 1), (1, 1, 1), (2, 2, 1), (3, 3, 1)],
                  d=[(0, (0, -1), 2), (2, 0, 2)], end=[(0, 0, 4)])),
    M(id="final", name="终局：离开家的地方", kind="battle", bpm=108, tonic=2, scale=MINOR, shift=0,
      prog=["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A", "Bb", "C", "Am", "Dm", "Gm", "Bb", "Asus4", "A"],
      lead="voice", lead_lo=69, lead_double="musicbox", pad="orch", pulse="heart_clock", bass="eighths", high="trem",
      drums="taiko", lift=0,
      melody=dict(a=[(0, 0, 1.5), (1.5, 1, .5), (2, 2, 2)], b=[(0, 3, 1.5), (1.5, 2, .5), (2, 1, 1), (3, 2, 1)],
                  c=[(0, 2, 1), (1, 3, 1), (2, 4, 1.5), (3.5, 3, .5)], d=[(0, 1, 4)], end=[(0, 0, 4)])),
]
BY_ID = {t["id"]: t for t in THEMES}


def roles_of(T):
    return (BATTLE_ROLES if T["kind"] == "battle" else CALM_ROLES) + T.get("extra_roles", [])
