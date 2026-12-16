"""Adaptive score: 16-bar D-minor loop stems, hero layers and stingers."""
import numpy as np
from dsp import *  # noqa
import dsp

BPM = 90
BEAT_N = SR * 60 // BPM          # 29400 samples
BAR_N = BEAT_N * 4               # 117600
BARS = 16
L = BAR_N * BARS                 # 1,881,600
BEAT = 60.0 / BPM
BAR = BEAT * 4
TAIL = secs(9.0)

PROG = ["Dm", "Bb", "Gm", "A", "Dm", "F", "C", "A",
        "Bb", "C", "Dm", "Gm", "Bb", "Gm", "Asus4", "A"]
CH = {"Dm": [2, 5, 9], "Bb": [10, 2, 5], "Gm": [7, 10, 2], "A": [9, 1, 4],
      "F": [5, 9, 0], "C": [0, 4, 7], "Asus4": [9, 2, 4]}
NAT = [2, 4, 5, 7, 9, 10, 0]


def scale_of(ch):
    return [2, 4, 5, 7, 9, 10, 1] if ch in ("A", "Asus4") else NAT


def tones(ch, lo, hi):
    return [m for m in range(lo, hi + 1) if m % 12 in CH[ch]]


def ct(ch, i, lo):
    return tones(ch, lo, lo + 60)[i]


def sstep(ch, m, k):
    sc = scale_of(ch)
    deg = [x for x in range(m - 14, m + 15) if x % 12 in sc]
    # nearest scale tone index
    j = min(range(len(deg)), key=lambda q: abs(deg[q] - m))
    return deg[j + k]


def resolve(ch, spec, lo):
    if isinstance(spec, int):
        return ct(ch, spec, lo)
    if spec[0] == "c":                 # chromatic offset from chord tone
        return ct(ch, spec[1], lo) + spec[2]
    return sstep(ch, ct(ch, spec[0], lo), spec[1])


def bt(bar, beat=0.0):
    return bar * BAR + beat * BEAT


def new_buf(stereo=True):
    return np.zeros((L + TAIL, 2)) if stereo else np.zeros(L + TAIL)


def hum_t(sd=0.006):
    return float(np.clip(dsp.RNG.normal(0, sd), -2.5 * sd, 2.5 * sd))


def hum_v(v, sd=0.08):
    return v * float(np.clip(1 + dsp.RNG.normal(0, sd), 0.75, 1.2))


def place(buf, sig, t):
    add(buf, sig, secs(t), wrap_len=L)


def circ_filter(y, fn):
    """Apply an LTI/memoryless op circularly (pad with the loop end, filter, crop)."""
    pad = secs(2.0)
    z = np.concatenate([y[-pad:], y, y[:pad]], axis=0)
    z = fn(z)
    return z[pad:pad + len(y)]


def master_loop(buf, target=-20.0):
    y = loopify(buf, L)
    y = circ_filter(y, lambda z: hp(z, 28))
    return level_stem(y, target, -1.0, circular=True)


# =====================================================================================
#  Instruments
# =====================================================================================
def music_box_note(m, vel=1.0, dur=3.2, det=0.0):
    f = float(midi_hz(m))
    sc = (700.0 / f) ** 0.35
    y = partials(f, dur, [1, 2.0, 3.01, 4.18, 5.97, 8.13],
                 [1, .38, .09, .17, .06, .03],
                 [1.6 * sc, .8 * sc, .45 * sc, .25 * sc, .13 * sc, .06 * sc],
                 attack=0.0012, detune_cents=det)
    k = secs(0.006)
    y[:k] += hp(noise(k), 3000) * np.linspace(1, 0, k) * 0.12
    return y * vel


def music_box_st(m, vel=1.0, dur=3.2, spread=0.35):
    a = music_box_note(m, vel, dur, det=-4)
    b = music_box_note(m, vel, dur, det=+5)
    d = secs(0.004)
    b = np.concatenate([np.zeros(d), b[:-d]])
    return pan(a, -spread) + pan(b, spread)


def celesta(m, vel=1.0, dur=3.0):
    f = float(midi_hz(m))
    y = partials(f, dur, [1, 2, 3, 4.02, 6.5], [1, .25, .08, .06, .03], [1.3, .5, .3, .2, .08], attack=0.002)
    y += 0.25 * fm_bell(f, dur, ratio=3.5, index=2.0, tau=0.9, itau=0.08)
    return y * vel


def string_ens(freq, n, detunes=(-9, -3, 4, 10), lp_fc=2200, vib=None):
    Lc = np.zeros(n)
    Rc = np.zeros(n)
    for i, dc in enumerate(detunes):
        f = freq * 2 ** (dc / 1200) * drift(n, 3, 0.5)
        if vib is not None:
            f = f * vib
        s = saw(f)
        if i % 2 == 0:
            Lc += s
        else:
            Rc += s
    st = np.stack([Lc, Rc], axis=1)
    st = lp(lp(st, lp_fc), lp_fc * 1.8)
    st = hp(st, 70)
    return st / len(detunes) * 1.4


OO = [(320, 70, 1.0), (800, 90, 0.45), (2500, 160, 0.10), (3300, 200, 0.05)]
AH = [(700, 90, 1.0), (1150, 100, 0.6), (2600, 160, 0.15), (3400, 200, 0.06)]


def choir(freq, n, vowel=OO):
    out = []
    for dc in (-7, 6):
        vib = vibrato_curve(n, 4.8 + dsp.RNG.random() * 0.6, 14, 0.5, 1.0)
        s = saw(freq * vib * 2 ** (dc / 1200) * drift(n, 4, 0.6))
        v = formant_bank(s, vowel) + formant_bank(noise(n) * 0.25, vowel)
        out.append(v)
    st = np.stack(out, axis=1)
    return st / (np.sqrt(np.mean(st ** 2)) + 1e-9) * 0.3


def bass_note(m, dur, vel=1.0, accent=0.5):
    n = secs(dur + 0.12)
    f = float(midi_hz(m))
    raw = 0.5 * (saw(f, n) + saw(f * 1.004, n))
    dark = lp(raw, 230, 2)
    bright = lp(raw, 900 + 1800 * accent, 2)
    fenv = exp_env(n, 0.06 + 0.05 * accent)
    y = dark * 1.1 + bright * fenv * 0.9 + 0.7 * sine(f, n)
    y = sat(y * 1.3, 1.6)
    amp = adsr(n, 0.004, 0.18, 0.7, 0.05, note_len=dur)
    return y * amp * vel


def taiko(vel=1.0, f0=62, big=1.0, dur=1.6):
    y = membrane(f0, dur, drop=1.7, drop_tau=0.035, tau=0.45 * big,
                 modes=((1, 1), (1.52, .35), (2.03, .2), (2.71, .1)), noise_amt=0.4, noise_lp=900)
    n = len(y)
    slap = bp(noise(n), 250, 2200) * exp_env(n, 0.012, 0.0005) * 0.5
    y = sat((y + slap) * 1.2, 1.3)
    return y * vel


def tom(f0=120, vel=1.0, dur=0.9):
    y = membrane(f0, dur, drop=1.45, drop_tau=0.03, tau=0.22, noise_amt=0.35, noise_lp=2500)
    return y * vel


def frame_drum(vel=1.0, dur=0.5):
    y = membrane(190 * (1 + 0.03 * dsp.RNG.standard_normal()), dur, drop=1.25, drop_tau=0.015, tau=0.09,
                 modes=((1, 1), (1.6, .5), (2.3, .3)), noise_amt=0.8, noise_lp=3500)
    return y * vel


def crash(dur=3.5, tau=1.3, f0=330):
    n = secs(dur)
    nz = noise(n)
    y = (hp(nz, 3500) * 0.6 + bp(nz, 6000, 13000) * 0.5) * exp_env(n, tau, 0.0008)
    y += 0.35 * metal(f0, dur, ratios=(1, 1.32, 1.73, 2.11, 2.53, 2.97, 3.44, 4.1, 4.9, 5.7, 6.6, 7.9),
                      tau=tau * 1.1)
    return hp(y, 400)


def gong(f0=72, dur=6.0):
    n = secs(dur)
    t = tvec(n)
    y = metal(f0, dur, ratios=(1, 1.48, 2.0, 2.42, 2.8, 3.47, 4.2, 5.33, 6.1), tau=3.5, bright=0.7)
    swell = 1 - 0.6 * np.exp(-t / 0.35)
    y = y * swell
    y += 0.4 * membrane(f0 * 0.9, dur, drop=1.1, drop_tau=0.05, tau=1.5, noise_amt=0.2, noise_lp=400)
    return y


def boom(dur=3.0, f_hi=70, f_lo=30, tau=0.9):
    n = secs(dur)
    t = tvec(n)
    f = f_lo + (f_hi - f_lo) * np.exp(-t / 0.25)
    y = sine(f, n) * exp_env(n, tau, 0.002)
    y += lp(noise(n), 180, 2) * exp_env(n, tau * 0.4, 0.001) * 0.6
    return sat(y * 1.4, 1.2)


def cym_swell(dur):
    c = crash(dur + 0.2, tau=1.6)
    c = c[::-1][-secs(dur):]
    t = np.linspace(0, 1, len(c))
    return c * t ** 1.5


# =====================================================================================
#  Wind-instrument phrase renderer (continuous pitch + amp curves)
# =====================================================================================
def render_wind(notes, synth, buf, glide=0.03, vib_rate=5.5, vib_cents=30, vib_delay=0.22,
                scoop=1.2, rel=0.09, pan_pos=0.0, mono_out=None, wrap=True):
    notes = sorted(notes, key=lambda d: d["t"])
    phrases, cur = [], []
    for nt in notes:
        if cur and nt["t"] - (cur[-1]["t"] + cur[-1]["d"]) > 0.045:
            phrases.append(cur)
            cur = []
        cur.append(nt)
    if cur:
        phrases.append(cur)
    for ph in phrases:
        t0 = ph[0]["t"] - 0.01
        t1 = ph[-1]["t"] + ph[-1]["d"] + rel + 0.3
        n = secs(t1 - t0)
        pitch = np.zeros(n)
        amp = np.zeros(n)
        orn_pitch = np.zeros(n)
        for k, nt in enumerate(ph):
            s = secs(nt["t"] - t0)
            e = secs(nt["t"] + nt["d"] - t0)
            nxt = secs(ph[k + 1]["t"] - t0) if k + 1 < len(ph) else n
            pitch[s:nxt] = nt["m"]
            if k == 0:
                pitch[:s] = nt["m"]
            orn = nt.get("orn", ())
            nl = max(e - s, 1)
            tt = np.arange(nl) / SR
            if "scoop" in orn or (k == 0 and scoop > 0 and "noscoop" not in orn):
                depth = scoop * (1.6 if "scoop" in orn else 0.6)
                orn_pitch[s:e] += -depth * np.exp(-tt / 0.05)
            if "trill" in orn:
                up = nt.get("up", 2)
                tr = 0.5 + 0.5 * np.tanh(5 * np.sin(2 * np.pi * 12.5 * tt - np.pi / 2))
                tr[tt < 0.09] = 0
                tr[tt > nt["d"] - 0.12] = 0
                orn_pitch[s:e] += up * lp(tr, 60)
            if "fall" in orn:
                fl = 0.22
                m = tt > nt["d"] - fl
                orn_pitch[s:e][m] += -3.5 * ((tt[m] - (nt["d"] - fl)) / fl) ** 2
            # vibrato (delayed onset), only on notes long enough
            if nt["d"] > 0.3:
                dep = vib_cents * nt.get("vib", 1.0)
                ramp = np.clip((tt - vib_delay) / 0.35, 0, 1)
                rate = vib_rate * (1 + 0.05 * dsp.RNG.standard_normal())
                orn_pitch[s:e] += ramp * dep / 100 * np.sin(2 * np.pi * rate * tt)
            # amplitude
            att = 0.012 if "stacc" in orn else 0.03
            r = 0.05 if "stacc" in orn else rel
            gate = nt["d"] * (0.6 if "stacc" in orn else 1.0)
            env_n = min(n - s, secs(gate + r * 3))
            te = np.arange(env_n) / SR
            env = np.clip(te / att, 0, 1)
            if nt["d"] > 0.6:
                env *= 0.85 + 0.25 * np.clip(te / nt["d"], 0, 1)
            relm = te > gate
            env[relm] *= np.exp(-(te[relm] - gate) / r * 2.5)
            if "fall" in orn:
                env *= np.clip(1 - np.clip((te - (gate - 0.2)) / 0.25, 0, 1) ** 2, 0, 1)
            env *= nt["v"]
            amp[s:s + env_n] = np.maximum(amp[s:s + env_n], env)
        a = np.exp(-1 / (glide * SR))
        b_, a_ = [1 - a], [1, -a]
        from scipy.signal import lfilter
        pitch_s = lfilter(b_, a_, pitch, zi=[pitch[0] * a])[0]
        f = midi_hz(pitch_s + orn_pitch) * drift(n, 3, 1.5)
        amp = lp(amp, 120)
        sig = synth(f, np.maximum(amp, 0))
        wl = L if wrap else None
        if mono_out is not None:
            add(mono_out, sig, secs(t0), wrap_len=wl)
        else:
            add(buf, pan(sig, pan_pos), secs(t0), wrap_len=wl)


def suona_synth(f, amp):
    n = len(f)
    s = 0.8 * saw(f) + 0.5 * pulse(f, duty=0.3)
    s = hp(s, 420, 2)
    s = s + 2.2 * reson(s, 1250, 2.5) + 1.6 * reson(s, 2650, 3.5) + 0.6 * reson(s, 4300, 4)
    s /= np.sqrt(np.mean(s ** 2)) + 1e-9
    y = sat(s * amp * 0.9, 2.2)
    y += bp(noise(n), 1800, 7000) * 0.06 * amp
    y = lp(y, 9000)
    return y * 0.5


def reed_synth(f, amp):
    """low clarinet / bassoon blend, breathy."""
    n = len(f)
    s = 0.85 * pulse(f, duty=0.5) + 0.3 * saw(f)
    s = lp(s, 1700, 2)
    s = s + 1.3 * reson(s, 480, 3) + 0.6 * reson(s, 1150, 4)
    s /= np.sqrt(np.mean(s ** 2)) + 1e-9
    y = sat(s * amp * 0.8, 1.3)
    br = bp(noise(n), 900, 4500) * 0.10 + bp(noise(n), 250, 900) * 0.05
    y += br * amp ** 1.3
    return y * 0.5


def harp_note(m, vel=1.0):
    f = float(midi_hz(m))
    t60 = float(np.interp(m, [36, 60, 84], [4.0, 2.6, 1.2]))
    dur = t60 * 0.9
    y = ks(f, dur, t60=t60, bright=0.35 + 0.2 * vel, pick=0.18)
    n = len(y)
    y += 0.5 * sine(f, n, 0) * exp_env(n, t60 / 5, 0.002)
    y = lp(y, 6500)
    return y * vel


def elec_note(m, dur, vel=1.0, accent=False):
    n = secs(dur + 0.08)
    f = float(midi_hz(m))
    raw = saw(f * 1.006, n) + saw(f / 1.006, n) + 0.6 * pulse(f * 0.5, n, duty=0.25)
    if accent:
        raw += 0.8 * saw(f * 1.4983, n)       # power-chord fifth
    fc = 2600 if accent else 950
    y = lp(raw, fc, 2)
    y = peak(y, fc * 0.9, 3, 6)
    amp = adsr(n, 0.002, 0.08, 0.55 if accent else 0.25, 0.04, note_len=dur)
    return y * amp * vel


# =====================================================================================
#  Loop stems
# =====================================================================================
LULLABY = [  # (bar, beat, midi, dur_beats, vel)
    (0, 0, 81, 1.5, .9), (0, 1.5, 82, .5, .6), (0, 2, 81, 1, .75), (0, 3, 77, 1, .7),
    (1, 0, 86, 1.5, .9), (1, 1.5, 84, .5, .6), (1, 2, 82, 2, .75),
    (2, 0, 79, 1, .8), (2, 1, 82, 1, .7), (2, 2, 86, 1.5, .85), (2, 3.5, 84, .5, .55),
    (3, 0, 85, 2, .9), (3, 2, 81, 1, .7), (3, 3, 76, 1, .6),
    (4, 0, 77, 1.5, .85), (4, 1.5, 76, .5, .6), (4, 2, 74, 1, .7), (4, 3, 81, 1, .75),
    (5, 0, 84, 1.5, .85), (5, 1.5, 81, .5, .6), (5, 2, 77, 2, .7),
    (6, 0, 79, 1, .8), (6, 1, 76, 1, .65), (6, 2, 79, 1, .7), (6, 3, 84, 1, .75),
    (7, 0, 81, 3, .85),
    (8, 0, 86, 1, .85), (8, 1, 89, 1, .75), (8, 2, 86, 1, .7), (8, 3, 82, 1, .65),
    (9, 0, 84, 1.5, .85), (9, 1.5, 82, .5, .6), (9, 2, 79, 2, .7),
    (10, 0, 81, 1.5, .85), (10, 1.5, 77, .5, .6), (10, 2, 86, 2, .8),
    (11, 0, 82, 1, .8), (11, 1, 81, 1, .7), (11, 2, 79, 1.5, .7), (11, 3.5, 74, .5, .5),
    (12, 0, 77, 1, .75), (12, 1, 82, 1, .75), (12, 2, 86, 1, .8), (12, 3, 89, 1, .85),
    (13, 0, 88, 1.5, .85), (13, 1.5, 86, .5, .6), (13, 2, 82, 2, .7),
    (14, 0, 81, 1, .75), (14, 1, 86, 1, .75), (14, 2, 88, 2, .8),
    (15, 0, 85, 1, .8), (15, 1, 81, 1, .7), (15, 2, 76, 2, .65),
]
# soft harmony echoes (a sixth/third below) on some long notes -> eerie two-voice box
LULLABY_HARM = [(1, 2, 77), (3, 0, 76), (5, 2, 72), (7, 0, 76), (9, 2, 76), (10, 2, 81), (13, 2, 77), (14, 2, 81)]


def stem_lullaby():
    dsp.reseed(101)
    buf = new_buf()
    for bar, beat, m, d, v in LULLABY:
        t = bt(bar, beat) + hum_t(0.007)
        place(buf, music_box_st(m, hum_v(v, 0.06)), t)
    for bar, beat, m in LULLABY_HARM:
        t = bt(bar, beat) + 0.012 + hum_t(0.004)
        place(buf, music_box_st(m, 0.32, spread=0.6), t)
    buf = lp(buf, 9000)
    wet = reverb(buf, mix=0.45, rt60=3.2, predelay=0.03, hicut=6500, seed=11)
    return master_loop(wet, -21.0)


PAD_VOICING = {  # bar -> 5 voices (cello root + 4)
    0: [38, 50, 57, 62, 65], 1: [46, 53, 58, 62, 65], 2: [43, 55, 58, 62, 67], 3: [45, 52, 57, 61, 64],
    4: [38, 50, 57, 62, 65], 5: [41, 53, 57, 60, 65], 6: [48, 52, 55, 60, 64], 7: [45, 52, 57, 61, 64],
    8: [46, 53, 58, 62, 65], 9: [48, 55, 60, 64, 67], 10: [38, 57, 62, 65, 69], 11: [43, 55, 58, 62, 67],
    12: [46, 53, 58, 62, 65], 13: [43, 55, 58, 62, 67], 14: [45, 52, 57, 62, 64], 15: [45, 52, 57, 61, 64],
}


def stem_pad():
    dsp.reseed(202)
    buf = new_buf()
    for v in range(5):
        # merge repeated pitches into sustained notes
        segs = []
        for bar in range(16):
            m = PAD_VOICING[bar][v]
            if segs and segs[-1][0] == m:
                segs[-1][2] += 1
            else:
                segs.append([m, bar, 1])
        for m, bar0, nb in segs:
            gate = nb * BAR
            rel = 1.8
            n = secs(gate + rel + 0.2)
            f = np.full(n, float(midi_hz(m)))
            env = adsr(n, 0.9, 1.0, 1.0, rel, note_len=gate)
            vib = vibrato_curve(n, 5.0, 6, 0.6, 1.0)
            if v == 0:   # cello-like root, darker
                sig = string_ens(f, n, detunes=(-5, 5), lp_fc=900, vib=vib) * 0.8
            else:
                sig = string_ens(f, n, lp_fc=1900, vib=vib) * 0.55
                sig += choir(f, n, OO if v % 2 else AH) * (0.9 if v >= 3 else 0.6)
            sig *= env[:, None]
            place(buf, sig, bt(bar0) - 0.25)
    buf = chorus(buf, depth_ms=5, rate=0.23, mix=0.35)
    wet = reverb(buf, mix=0.55, rt60=4.0, predelay=0.04, hicut=5000, seed=12)
    return master_loop(wet, -20.0)


def heartbeat_sound(vel=1.0, dub=False):
    f0 = 52 if not dub else 60
    y = membrane(f0, 0.6, drop=1.5, drop_tau=0.025, tau=0.13 if not dub else 0.1,
                 modes=((1, 1), (1.7, .2)), noise_amt=0.25, noise_lp=260)
    y = lp(y, 220)
    return sat(y * 1.5, 1.3) * vel


def tick_sound(vel=1.0, tock=False):
    n = secs(0.09)
    ex = noise(n) * exp_env(n, 0.0015, 0.0002)
    fr = [2300, 3700, 5400] if not tock else [1700, 2900, 4600]
    y = sum(reson(ex, f, 25) * g for f, g in zip(fr, (1, .6, .35)))
    y += reson(ex, 900 if not tock else 700, 6) * 0.6
    return y * exp_env(n, 0.02, 0.0002) * vel


def stem_pulse():
    dsp.reseed(303)
    buf = new_buf()
    for bar in range(16):
        for beat in (0, 2):
            t = bt(bar, beat)
            v = 1.0 if beat == 0 else 0.85
            place(buf, to_stereo(heartbeat_sound(v)), t)
            place(buf, to_stereo(heartbeat_sound(v * 0.6, dub=True)), t + 0.24)
        for e in range(8):
            t = bt(bar, e * 0.5) + hum_t(0.002)
            on = e % 2 == 0
            v = (1.4 if on else 0.6) * hum_v(1, 0.1)
            place(buf, pan(tick_sound(v, tock=(e // 2) % 2 == 1), 0.25 if (e // 2) % 2 == 0 else -0.25), t)
    # faint low tension drone (D1 + A1 filtered noise) breathing with the bar
    n = L
    drone = circ_filter(noise(n), lambda z: lp(z, 70, 2)) * 0.25
    t = tvec(n)
    drone *= 0.6 + 0.4 * np.sin(2 * np.pi * t / (2 * BAR)) ** 2
    add(buf, to_stereo(drone), 0)
    wet = reverb(buf, mix=0.18, rt60=1.3, predelay=0.01, hicut=6000, seed=13)
    return master_loop(wet, -22.0)


BASS_ROOT = {"Dm": 38, "Bb": 34, "Gm": 43, "A": 33, "F": 41, "C": 36, "Asus4": 33}


def stem_bass():
    dsp.reseed(404)
    buf = new_buf()
    pat = [0, 0, 12, 0, 0, 7, 12, 0]
    vel = [1.0, .6, .8, .62, .9, .6, .8, .68]
    for bar in range(16):
        ch = PROG[bar]
        r = BASS_ROOT[ch]
        nxt = BASS_ROOT[PROG[(bar + 1) % 16]]
        p = list(pat)
        if ch == "Asus4":
            p[5] = 7
        if bar % 4 == 3:   # walk-up into next phrase
            p[6] = 7
            p[7] = (nxt - r) - 1 if nxt - r - 1 > -12 else 0
            p[7] = p[7] if abs(p[7]) <= 12 else 0
        for e in range(8):
            m = r + p[e]
            t = bt(bar, e * 0.5) + hum_t(0.004)
            dur = 0.5 * BEAT * (0.92 if e % 2 == 0 else 0.7)
            place(buf, pan(bass_note(m, dur, hum_v(vel[e], 0.05), accent=vel[e]), 0), t)
    buf = lp(buf, 4000)
    wet = reverb(buf, mix=0.10, rt60=1.2, predelay=0.01, lowcut=300, seed=14)
    return master_loop(wet, -20.0)


def stem_strings():
    dsp.reseed(505)
    buf = new_buf()
    for bar in range(16):
        ch = PROG[bar]
        pb, phr = bar % 4, bar // 4
        inten = 0.6 + 0.13 * phr
        # tremolo dyad
        for i, idx in enumerate((1, 2)):
            m = ct(ch, idx, 62)
            gate = BAR
            n = secs(gate + 0.5)
            t = tvec(n)
            f = np.full(n, float(midi_hz(m)))
            sig = string_ens(f, n, detunes=(-6, 7), lp_fc=4200, vib=vibrato_curve(n, 6, 8, 0.1, 0.3))
            strokes = (t * 8 / BEAT) % 1.0
            am = 0.45 + 0.55 * np.exp(-strokes * 3.5)
            sw = 0.45 + 0.55 * np.clip(t / gate, 0, 1) ** 1.5
            env = adsr(n, 0.05, 0.1, 1.0, 0.25, note_len=gate)
            sig *= (am * sw * env * inten * 0.55)[:, None]
            place(buf, sig * np.array([1.2, 0.8]) if i == 0 else sig * np.array([0.8, 1.2]), bt(bar))
        # high sustained line in last phrase (rising)
        if phr == 3:
            m = ct(ch, 0, 74 + pb)
            n = secs(BAR + 0.6)
            f = np.full(n, float(midi_hz(m)))
            sig = string_ens(f, n, detunes=(-5, 5), lp_fc=6000, vib=vibrato_curve(n, 6.2, 18, 0.2, 0.4))
            t = tvec(n)
            am = 0.5 + 0.5 * np.exp(-((t * 8 / BEAT) % 1.0) * 3)
            sig *= (am * adsr(n, 0.3, 0.1, 1.0, 0.3, note_len=BAR) * 0.35)[:, None]
            place(buf, sig, bt(bar))
        # staccato figures
        if pb < 3:
            fig = [(2.5, 3), (3.0, 4), (3.5, 5)] if pb != 1 else [(2.0, 2), (2.5, 3), (3.0, 4), (3.5, 6)]
            dur = 0.5
        else:
            fig = [(2.0 + 0.25 * k, 2 + k) for k in range(8)]
            dur = 0.25
        for beat, idx in fig:
            m = ct(ch, idx, 62)
            n = secs(0.35)
            f = np.full(n, float(midi_hz(m)))
            s = string_ens(f, n, detunes=(-4, 5), lp_fc=5000)
            env = adsr(n, 0.006, 0.07, 0.3, 0.06, note_len=dur * BEAT * 0.45)
            bow = bp(noise(n), 2000, 8000) * exp_env(n, 0.02) * 0.15
            s = (s + bow[:, None]) * env[:, None] * hum_v(0.75 * inten, 0.07)
            place(buf, s, bt(bar, beat) + hum_t(0.004))
    buf = hp(buf, 180)
    wet = reverb(buf, mix=0.35, rt60=2.4, predelay=0.02, hicut=7000, seed=15)
    return master_loop(wet, -20.0)


def stem_drums():
    dsp.reseed(606)
    buf = new_buf()
    S = 0.25  # sixteenth in beats
    for bar in range(16):
        pb = bar % 4
        fill = pb == 3
        tk = {0: 1.0, 6: .7, 8: .9, 11: .45} if bar % 2 == 0 else {0: 1.0, 3: .55, 8: .9, 10: .7}
        toms = {4: (100, .8, -.35), 12: (140, .9, .35), 14: (140, .45, .35)}
        if fill:
            tk = {0: 1.0, 6: .7, 8: .95, 12: .9, 14: 1.0, 15: .9}
            toms = {4: (100, .8, -.35)}
            for k, st in enumerate(range(8, 16)):
                fr = 180 - 12 * k
                toms[st] = (fr, 0.55 + 0.05 * k, 0.5 - 0.13 * k)
        for st, v in tk.items():
            t = bt(bar, st * S) + hum_t(0.004)
            place(buf, to_stereo(taiko(hum_v(v, .06), f0=60 + 3 * dsp.RNG.standard_normal())), t)
        for st, (fr, v, p) in toms.items():
            t = bt(bar, st * S) + hum_t(0.004)
            place(buf, pan(tom(fr, hum_v(v, .06)), p), t)
        for st in range(16):
            if fill and st >= 8:
                continue
            v = 0.55 if st in (4, 12) else (0.3 if st % 2 == 0 else 0.14)
            t = bt(bar, st * S) + hum_t(0.005)
            place(buf, pan(frame_drum(hum_v(v, .15)), 0.2 if st % 2 else -0.2), t)
        if bar in (7, 15):
            sw = cym_swell(BAR * 0.9)
            place(buf, np.stack([sw, lp(sw, 9000)], axis=1) * 0.35, bt(bar + 1) - len(sw) / SR)
            c = crash(3.0, 1.0)
            place(buf, np.stack([c, np.roll(c, 30)], axis=1) * 0.3, bt((bar + 1) % 16))
    wet = reverb(buf, mix=0.22, rt60=2.0, predelay=0.02, hicut=8000, seed=16)
    wet = circ_filter(loopify(wet, L), lambda z: compress(z, -14, 2.5, 0.003, 0.15))
    out = np.zeros((L + TAIL, 2))
    out[:L] = wet
    return master_loop(out, -19.0)


# ------------------------------------------------------------------- hero layers
def build_notes(pattern, lo, vel=0.9):
    notes = []
    for bar in range(16):
        ch = PROG[bar]
        for item in pattern(bar % 4, bar // 4, ch):
            beat, spec, dur = item[:3]
            orn = item[3] if len(item) > 3 else ()
            v = item[4] if len(item) > 4 else 1.0
            m = resolve(ch, spec, lo)
            up = sstep(ch, m, 1) - m
            notes.append(dict(t=bt(bar, beat) + hum_t(0.008), d=dur * BEAT, m=m,
                              v=hum_v(vel * v, 0.06), orn=orn, up=up))
    return notes


def suona_pattern(pb, phr, ch):
    hi = 1 if phr >= 2 else 0
    if pb == 0:
        return [(0, 2 + hi, 1.5, ("scoop",)), (1.5, 3 + hi, .5), (2, 4 + hi, 1.25, ("scoop",), 1.05),
                (3.25, (3 + hi, 1), .25, ("stacc",)), (3.5, 3 + hi, .5)]
    if pb == 1:
        return [(0, 3 + hi, 2.0, ("trill",)), (2, (3 + hi, -1), .5), (2.5, 2 + hi, .5), (3, 1 + hi, 1.0, ("fall",), .9)]
    if pb == 2:
        return [(2, 1, .33, ("stacc",), .8), (2.33, 2, .33, ("stacc",), .85), (2.67, 3, .33, ("stacc",), .9),
                (3, 4, 1.0, ("scoop",), 1.05)]
    if phr == 3:   # final phrase: heroic long high note with trill and fall
        return [(0, 4, 1.5, ("trill",), 1.1), (1.5, 5, 1.5, ("scoop",), 1.1), (3.0, 4, 0.75, ("fall",))]
    return [(0, 4, 2.6, ("fall",), 1.0)]


def stem_h_fire():
    dsp.reseed(707)
    buf = new_buf()
    notes = build_notes(suona_pattern, 67)
    render_wind(notes, suona_synth, buf, glide=0.025, vib_rate=6.0, vib_cents=45, vib_delay=0.18,
                scoop=1.3, rel=0.08, pan_pos=0.12)
    buf = peak(buf, 3000, 1.0, 2)
    wet = reverb(buf, mix=0.3, rt60=2.4, predelay=0.03, hicut=8000, seed=17)
    return master_loop(wet, -20.0)


def poison_pattern(pb, phr, ch):
    if pb == 0:
        return [(0, 1, .75, (), .9), (.75, ("c", 2, -1), .25, ("stacc",), .6), (1.0, 2, .5, ("stacc",)),
                (2.0, ("c", 3, 1), .25, (), .7), (2.25, 3, .5), (2.75, ("c", 3, -1), .25, ("stacc",), .6),
                (3.0, 2, 1.0, (), .85)]
    if pb == 1:
        return [(.5, 2, .5, ("stacc",), .8), (1.0, ("c", 1, 1), .5, (), .7), (1.5, 1, .5), (2.0, 0, 1.5, (), .9)]
    if pb == 2:
        return [(1.0, 0, .25, ("stacc",), .7), (1.25, ("c", 0, 1), .25, ("stacc",), .6), (1.5, 1, .25, ("stacc",), .75),
                (1.75, ("c", 1, 1), .25, ("stacc",), .65), (2.0, 2, 1.0, (), .9), (3.0, (2, 1), .5, (), .7),
                (3.5, ("c", 2, -1), .5, (), .65)]
    return [(0, 1, 2.0, (), .95), (2.5, ("c", 1, -1), .5, (), .7), (3.0, ("c", 1, -2), 1.0, (), .7)]


def stem_h_poison():
    dsp.reseed(808)
    buf = new_buf()
    notes = build_notes(poison_pattern, 45)
    render_wind(notes, reed_synth, buf, glide=0.05, vib_rate=4.6, vib_cents=12, vib_delay=0.35,
                scoop=0.4, rel=0.12, pan_pos=-0.2)
    wet = reverb(buf, mix=0.28, rt60=2.2, predelay=0.025, hicut=6000, seed=18)
    return master_loop(wet, -20.0)


HARP_PAT = [[0, 1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1],
            [1, 2, 3, 4, 5, 6, 7, 6, 5, 4, 3, 2],
            [0, 2, 1, 3, 2, 4, 3, 5, 4, 6, 5, 7],
            [7, 6, 5, 4, 3, 2, 1, 2, 3, 4, 5, 6]]


def stem_h_water():
    dsp.reseed(909)
    buf = new_buf()
    for bar in range(16):
        ch = PROG[bar]
        pat = HARP_PAT[bar % 4]
        for k, idx in enumerate(pat):
            m = ct(ch, idx, 50)
            beat = k / 3.0
            v = (0.85 if k % 3 == 0 else 0.6) * (1.0 if k < 7 else 0.9)
            p = np.clip((m - 66) / 16, -0.8, 0.8)
            place(buf, pan(harp_note(m, hum_v(v, 0.08)), p), bt(bar, beat) + hum_t(0.006))
        r = ct(ch, 0, 38)
        place(buf, pan(harp_note(r, 0.9), -0.4), bt(bar) + hum_t(0.004))
    wet = reverb(buf, mix=0.4, rt60=2.8, predelay=0.03, hicut=7500, seed=19)
    return master_loop(wet, -20.0)


ELEC_ROOT = {"Dm": 50, "Bb": 46, "Gm": 55, "A": 57, "F": 53, "C": 48, "Asus4": 57}


def stem_h_elec():
    dsp.reseed(1010)
    buf = np.zeros(L + TAIL)
    offs = [0, 0, 12, 0, 7, 0, 12, 7, 0, 0, 12, 0, 7, 12, "3", 7]
    acc = {0, 3, 6, 8, 11, 14}
    for bar in range(16):
        ch = PROG[bar]
        r = ELEC_ROOT[ch]
        third = [m for m in range(r + 12, r + 24) if m % 12 == CH[ch][1]][0]
        riff = bar % 4 == 3
        for st in range(16):
            if riff and st >= 8:
                m = ct(ch, st - 6, r)
                a = st % 2 == 0
            else:
                o = offs[st]
                m = third if o == "3" else r + o
                a = st in acc
            dur = 0.25 * BEAT * (1.6 if a else 0.55)
            v = (1.0 if a else 0.45) * hum_v(1, 0.06)
            add(buf, elec_note(m, dur, v, accent=a and not riff), secs(bt(bar, st * 0.25) + hum_t(0.003)), wrap_len=L)
    # distortion chain (memoryless parts before the wrap)
    y = sat(buf * 2.2, 3.0)
    y = bitcrush(y * 0.9, bits=7, hold=2)
    y = lp(y, 5200, 2)
    y = peak(y, 1900, 1.2, 4)
    y = hp(y, 90)
    # sizzle: gated hiss + crackle in 16ths
    n = len(y)
    t = tvec(n)
    gate = np.exp(-((t / (BEAT / 4)) % 1.0) * 6)
    siz = hp(noise(n), 6500) * gate * 0.05
    crk = np.zeros(n)
    idx = dsp.RNG.integers(0, n, size=1600)
    crk[idx] = dsp.RNG.uniform(-1, 1, size=1600)
    crk = hp(crk, 3000) * 0.5
    siz[L:] = 0
    crk[L:] = 0
    y = y + siz + crk * gate
    st = np.stack([y, 0.55 * y + 0.45 * np.roll(y, secs(0.011))], axis=1)   # partial Haas widen (mono-safe)
    st = chorus(st, depth_ms=3, rate=0.6, mix=0.3)
    wet = reverb(st, mix=0.22, rt60=1.8, predelay=0.02, hicut=7000, seed=20)
    return master_loop(wet, -20.0)


LOOPS = [("m_lullaby", stem_lullaby, "calm", None), ("m_pad", stem_pad, "calm", None),
         ("m_pulse", stem_pulse, "tension", None), ("m_bass", stem_bass, "drive", None),
         ("m_strings", stem_strings, "tension_high", None), ("m_drums", stem_drums, "climax", None),
         ("h_fire", stem_h_fire, "hero", "fire01"), ("h_poison", stem_h_poison, "hero", "poison01"),
         ("h_water", stem_h_water, "hero", "water01"), ("h_elec", stem_h_elec, "hero", "elec01")]


# =====================================================================================
#  Stingers
# =====================================================================================
def st_buf(sec):
    return np.zeros((secs(sec), 2))


def put(buf, sig, t):
    add(buf, to_stereo(sig) if sig.ndim == 1 else sig, secs(t))


def wind_oneshot(notes, synth, sec, **kw):
    out = np.zeros(secs(sec))
    render_wind(notes, synth, None, mono_out=out, wrap=False, **kw)
    return out


def N(t, m, d, v=1.0, orn=(), up=2):
    return dict(t=t, d=d, m=m, v=v, orn=orn, up=up)


def finish_stinger(buf, rt=2.5, mix=0.3, seed=30, max_len=5.0):
    wet = reverb(buf, mix=mix, rt60=rt, predelay=0.02, hicut=8000, seed=seed)
    wet = hp(wet, 25)
    wet = compress(wet, -16, 2.5, 0.002, 0.2)
    wet = trim_silence(wet, -60)[:secs(max_len)]
    k = min(len(wet) // 3, secs(1.5))
    wet[-k:] *= (np.cos(np.linspace(0, np.pi / 2, k)) ** 2)[:, None]
    return limiter(normalize(wet, -0.5), -1.0)


def st_fire_transform():
    dsp.reseed(2001)
    b = st_buf(6.0)
    put(b, boom(4.0, 80, 28, 1.2) * 1.2, 0)
    for beat, v in [(0, 1.0), (1.0, .6), (1.5, .7), (2.0, .8), (2.5, .9), (3.0, 1.1)]:
        put(b, taiko(v, f0=58, big=1.4, dur=2.0), beat * BEAT)
    put(b, tom(110, .6), 2.75 * BEAT)
    put(b, tom(150, .6), 2.875 * BEAT)
    c = crash(4.5, 1.6)
    put(b, np.stack([c, np.roll(c, 40)], axis=1) * 0.5, 0)
    put(b, gong(70, 5.5) * 0.5, 3.0 * BEAT)
    c2 = crash(3.5, 1.4, 380)
    put(b, np.stack([np.roll(c2, 25), c2], axis=1) * 0.45, 3.0 * BEAT)
    sw = cym_swell(3.0 * BEAT)
    put(b, sw * 0.25, 0)
    notes = [N(0.0, 69, 0.33, .9, ("scoop",)), N(0.33, 74, 0.33, 1.0), N(0.66, 77, 0.6, 1.0, ("scoop",)),
             N(1.33, 81, 0.66, 1.05), N(2.0, 86, 2.6, 1.15, ("scoop", "trill"), up=2), N(4.6, 86, 0.6, 1.0, ("fall",))]
    s = wind_oneshot(notes, suona_synth, 6.0, glide=0.03, vib_rate=6.3, vib_cents=55, vib_delay=0.15, scoop=1.5)
    put(b, pan(s, 0.05) * 1.3, 0)
    # string tremolo bed
    n = secs(5.0)
    for m in (62, 65, 69, 74):
        f = np.full(n, float(midi_hz(m)))
        st_ = string_ens(f, n, detunes=(-6, 7), lp_fc=4500)
        tt = tvec(n)
        am = 0.5 + 0.5 * np.exp(-((tt * 8 / BEAT) % 1.0) * 3)
        st_ *= (am * adsr(n, 1.2, 0.1, 1, 0.8, note_len=4.0) * 0.18)[:, None]
        put(b, st_, 0)
    return finish_stinger(b, 3.0, 0.32, 31, max_len=5.0)


def st_heavy_hit():
    dsp.reseed(2002)
    b = st_buf(3.5)
    put(b, taiko(1.0, 52, big=1.6, dur=2.5) + 0.6 * taiko(1.0, 88, big=0.8, dur=2.5), 0)
    put(b, boom(2.5, 90, 32, 0.7), 0)
    s = wind_oneshot([N(0.0, 74, 0.42, 1.1, ("scoop", "fall"))], suona_synth, 1.2, scoop=1.8, vib_cents=0)
    put(b, s * 1.2, 0.0)
    c = crash(2.5, 0.8, 300)
    put(b, np.stack([c, np.roll(c, 30)], axis=1) * 0.25, 0)
    return finish_stinger(b, 2.2, 0.25, 32, max_len=3.0)


def st_poison():
    dsp.reseed(2003)
    b = st_buf(3.0)
    notes = [N(0.0, 50, 0.22, .9, ("stacc",)), N(0.22, 49, 0.18, .7), N(0.40, 48, 0.18, .7), N(0.58, 47, 0.18, .7),
             N(0.76, 46, 0.25, .8), N(1.01, 45, 0.9, .95)]
    s = wind_oneshot(notes, reed_synth, 2.6, glide=0.05, vib_rate=4.5, vib_cents=14, vib_delay=0.25, scoop=0.4)
    put(b, pan(s, -0.1) * 1.2, 0)
    # wet bubbles
    for k in range(7):
        t0 = 0.9 + k * 0.17 + 0.05 * dsp.RNG.random()
        n = secs(0.12)
        tt = tvec(n)
        f = (180 + 140 * dsp.RNG.random()) * np.exp(tt * 9)
        bub = sine(f, n) * exp_env(n, 0.03, 0.003) * 0.25
        put(b, pan(bub, dsp.RNG.uniform(-.6, .6)), t0)
    return finish_stinger(b, 2.0, 0.3, 33, max_len=3.0)


def st_water():
    dsp.reseed(2004)
    b = st_buf(3.5)
    ms = tones("Dm", 50, 89)
    for k, m in enumerate(ms):
        put(b, pan(harp_note(m, 0.55 + 0.03 * k), np.clip((m - 66) / 18, -.8, .8)), k * 0.045)
    put(b, music_box_st(86, 0.5), len(ms) * 0.045)
    put(b, music_box_st(93, 0.35), len(ms) * 0.045 + 0.02)
    return finish_stinger(b, 2.8, 0.4, 34, max_len=3.5)


def st_elec():
    dsp.reseed(2005)
    n = secs(2.5)
    y = np.zeros(n)
    seq = [50, 57, 62, 65, 69, 74]
    for k, m in enumerate(seq):
        add(y, elec_note(m, 0.08, 0.8), secs(k * BEAT / 8))
    add(y, elec_note(50, 0.7, 1.2, accent=True) + elec_note(62, 0.7, 0.8, accent=True), secs(6 * BEAT / 8))
    y = sat(y * 2.5, 3.0)
    y = bitcrush(y, 7, 2)
    y = lp(y, 5500)
    tt = tvec(n)
    zap = hp(noise(n), 4000) * (np.abs(np.sin(2 * np.pi * 37 * tt)) ** 8) * exp_env(n, 0.35) * 0.4
    y = y + zap
    st = np.stack([y, np.roll(y, secs(0.009))], axis=1)
    return finish_stinger(st, 1.6, 0.25, 35, max_len=2.5)


def st_player_turn():
    dsp.reseed(2006)
    b = st_buf(3.5)
    for t, m, v in [(0.0, 81, .8), (0.22, 86, .8), (0.44, 88, .75), (0.66, 89, .9), (1.1, 86, .7)]:
        put(b, music_box_st(m, v), t)
    put(b, music_box_st(74, .35, spread=.6), 0.66)
    return finish_stinger(b, 3.0, 0.45, 36, max_len=3.0)


def st_enemy_turn():
    dsp.reseed(2007)
    b = st_buf(4.0)
    n = secs(3.0)
    tt = tvec(n)
    for m, p in [(38, 0), (45, -.3), (50, .3), (53, -.15), (51, .15)]:
        if m == 51:   # Eb: ominous b2 colour that resolves down at the hit
            continue
        f = np.full(n, float(midi_hz(m)))
        s = string_ens(f, n, detunes=(-8, -2, 3, 9), lp_fc=8000).mean(axis=1)
        cut = 180 + 1700 * np.clip(tt / (2 * BEAT), 0, 1) ** 2
        cut[tt > 2 * BEAT] = 1880 * np.exp(-(tt[tt > 2 * BEAT] - 2 * BEAT) / 0.5) + 200
        s = sweep(s, cut, "low", q=1.2)
        env = np.clip(tt / (2 * BEAT), 0, 1) ** 2.2
        env[tt > 2 * BEAT] = np.exp(-(tt[tt > 2 * BEAT] - 2 * BEAT) / 0.55)
        env = lp(env, 40)
        put(b, pan(sat(s * env * 1.5, 1.4), p) * 0.6, 0)
    # timpani roll crescendo -> hit
    for k in range(20):
        t = k * (2 * BEAT) / 20
        v = 0.15 + 0.6 * (k / 20) ** 2
        put(b, pan(tom(72, v, 1.0), .1 if k % 2 else -.1), t)
    put(b, taiko(1.0, 50, 1.5, 2.5), 2 * BEAT)
    put(b, boom(2.0, 70, 30, 0.6) * 0.8, 2 * BEAT)
    return finish_stinger(b, 2.6, 0.3, 37, max_len=4.0)


def st_victory():
    dsp.reseed(2008)
    b = st_buf(8.0)
    chords = [(0.0, 2 * BEAT, [46, 58, 62, 65, 70]), (2 * BEAT, 2 * BEAT, [48, 60, 64, 67, 72]),
              (4 * BEAT, 3.8, [38, 57, 62, 66, 69])]
    for t0, d, ms in chords:
        for m in ms:
            n = secs(d + 2.0)
            f = np.full(n, float(midi_hz(m)))
            s = string_ens(f, n, lp_fc=2200, vib=vibrato_curve(n, 5, 7, .4, .8)) * 0.4
            s += choir(f, n, AH if m > 60 else OO) * 0.5
            s *= adsr(n, 0.35, 0.5, 1, 1.6, note_len=d)[:, None]
            put(b, s, t0)
        for k, m in enumerate(sorted(ms)[1:] + [sorted(ms)[-1] + 12]):
            put(b, pan(harp_note(m, 0.5), (k - 2) * 0.25), t0 + k * 0.09)
    mel = [(0, 86, 1.5), (1.5, 84, .5), (2, 88, 1), (3, 91, 1), (4, 90, 3), (5.5, 93, 2)]
    for beat, m, d in mel:
        put(b, music_box_st(m, 0.7 if m != 93 else 0.35), beat * BEAT)
    put(b, taiko(0.35, 60, 1.2), 0)
    put(b, taiko(0.45, 55, 1.6, 2.5), 4 * BEAT)
    put(b, gong(65, 6.0) * 0.12, 4 * BEAT)
    return finish_stinger(b, 3.5, 0.45, 38, max_len=7.5)


def st_defeat():
    dsp.reseed(2009)
    b = st_buf(7.0)
    seq = [86, 84, 82, 81, 79, 77, 76, 74, 73]
    t = 0.0
    gap = 0.28
    for k, m in enumerate(seq):
        flat = -12 * k - 2 * k * k        # mechanism winding down -> pitch sags
        a = music_box_note(m, 0.8 - 0.04 * k, 3.0, det=flat - 3)
        c = music_box_note(m, 0.8 - 0.04 * k, 3.0, det=flat + 4)
        put(b, pan(a, -.3) + pan(c, .3), t)
        t += gap
        gap *= 1.22
    # mechanism stops: muted clunk + cut of the spring
    n = secs(0.3)
    clunk = reson(noise(n) * exp_env(n, 0.004), 320, 4) * exp_env(n, 0.06) * 1.2
    clunk += reson(noise(n) * exp_env(n, 0.002), 2100, 12) * exp_env(n, 0.03) * 0.5
    put(b, pan(clunk, .1), t + 0.15)
    # dark low bed Dm -> Bbm(b) -> fade
    n = secs(5.5)
    for m in (38, 50, 53, 57):
        f = np.full(n, float(midi_hz(m)))
        s = string_ens(f, n, detunes=(-6, 6), lp_fc=900) * adsr(n, 1.0, 0.5, 1, 2.0, note_len=3.2)[:, None]
        put(b, s * 0.35, 0)
    return finish_stinger(b, 3.5, 0.45, 39, max_len=5.0)


def st_level_start():
    dsp.reseed(2010)
    b = st_buf(5.0)
    put(b, taiko(1.0, 54, 1.5, 2.5), 0)
    put(b, boom(3.0, 80, 30, 0.9), 0)
    c = crash(3.5, 1.4)
    put(b, np.stack([c, np.roll(c, 35)], axis=1) * 0.35, 0)
    n = secs(1.2)
    for m in (38, 50, 57, 62, 65, 69):   # Dm string stab
        f = np.full(n, float(midi_hz(m)))
        s = string_ens(f, n, lp_fc=4000) * adsr(n, 0.005, 0.15, 0.4, 0.4, note_len=0.35)[:, None]
        put(b, s * 0.35, 0)
    for k, m in enumerate((74, 77, 81, 86, 89)):
        put(b, pan(celesta(m, 0.6, 3.0), -0.4 + 0.2 * k), 0.45 + k * 0.16)
    return finish_stinger(b, 3.2, 0.4, 40, max_len=4.0)


STINGERS = [("st_fire_transform", st_fire_transform), ("st_heavy_hit", st_heavy_hit), ("st_poison", st_poison),
            ("st_water", st_water), ("st_elec", st_elec), ("st_player_turn", st_player_turn),
            ("st_enemy_turn", st_enemy_turn), ("st_victory", st_victory), ("st_defeat", st_defeat),
            ("st_level_start", st_level_start)]
