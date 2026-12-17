"""Sound effects. Each function returns mono or stereo float audio (unnormalised)."""
import numpy as np
from dsp import *  # noqa
import dsp
from music import (music_box_note, music_box_st, celesta, taiko, tom, crash, boom, gong,
                   heartbeat_sound, tick_sound, string_ens, midi_hz as _mh)


# ----------------------------------------------------------------- building blocks
def burst(dur, tau, lo=None, hi=None, a=0.0008):
    n = secs(dur)
    x = noise(n)
    if lo and hi:
        x = bp(x, lo, hi)
    elif lo:
        x = hp(x, lo)
    elif hi:
        x = lp(x, hi)
    return x * exp_env(n, tau, a)


def thump(dur=0.5, f_hi=140, f_lo=45, tau=0.15, ptau=0.04):
    n = secs(dur)
    t = tvec(n)
    f = f_lo + (f_hi - f_lo) * np.exp(-t / ptau)
    return sine(f, n) * exp_env(n, tau, 0.0008)


def whoosh_core(dur, f_lo=300, f_hi=3000, peak_at=0.5, q=1.2, width=0.6, stereo=True):
    n = secs(dur)
    t = np.linspace(0, 1, n)
    shape = np.where(t < peak_at, (t / peak_at) ** 2, ((1 - t) / (1 - peak_at)) ** 1.5)
    fc = f_lo * (f_hi / f_lo) ** shape
    x = noise(n)
    y = sweep(x, fc, "band", q=q) * 0.5 + sweep(x, fc * 0.5, "low", q=0.8) * 0.3
    y *= shape ** 1.2
    if not stereo:
        return y
    p = np.linspace(-width, width, n)
    a = (p + 1) * np.pi / 4
    return np.stack([y * np.cos(a), y * np.sin(a)], axis=1)


def bubble(f0, dur=0.08, rise=1.8, tau=0.025):
    n = secs(dur)
    t = tvec(n)
    f = f0 * (1 + (rise - 1) * t / dur)
    return sine(f, n) * exp_env(n, tau, 0.002)


def impulses(n, count, lo=0, hi=None, amp=(0.3, 1.0), dist="uniform", tau=None):
    hi = n if hi is None else hi
    x = np.zeros(n)
    if dist == "exp":
        pos = (lo + dsp.RNG.exponential(tau or (hi - lo) / 4, count)).astype(int)
    else:
        pos = dsp.RNG.integers(lo, hi, count)
    pos = pos[(pos >= 0) & (pos < n)]
    x[pos] += dsp.RNG.uniform(*amp, len(pos)) * dsp.RNG.choice([-1, 1], len(pos))
    return x


def crackle(n, count, fmin=1500, fmax=6000):
    """Fire crackles: impulses through random resonances."""
    out = np.zeros(n)
    for _ in range(count):
        p = dsp.RNG.integers(0, n)
        k = secs(0.02)
        ex = noise(k) * exp_env(k, 0.0015, 0.0001) * dsp.RNG.uniform(0.2, 1.0)
        y = reson(ex, dsp.RNG.uniform(fmin, fmax), dsp.RNG.uniform(3, 10))
        add(out, y, p)
    return out


def shards(dur, count, t_tau=0.15, fmin=2500, fmax=11000, amp=1.0):
    n = secs(dur)
    out = np.zeros(n)
    for _ in range(count):
        p = int(dsp.RNG.exponential(t_tau) * SR)
        if p >= n:
            continue
        sd = dsp.RNG.uniform(0.03, 0.25)
        f = dsp.RNG.uniform(fmin, fmax)
        s = partials(f, sd, [1, 1.53, 2.31], [1, .5, .3], [sd / 3, sd / 4, sd / 6], attack=0.0003)
        s *= dsp.RNG.uniform(0.2, 1.0) * amp
        add(out, s, p)
    return out


def glass_shatter(dur=1.5, count=140):
    n = secs(dur)
    y = burst(dur, 0.05, 2000, 14000) * 0.8
    y += shards(dur, count, 0.18)
    y += shards(dur, count // 3, 0.5, 4000, 12000, 0.4)   # late tinkles
    return y


def creak(dur, rate0=40, rate1=70, f_body=(420, 980, 1750), amp_curve=None):
    n = secs(dur)
    t = np.linspace(0, 1, n)
    rate = rate0 + (rate1 - rate0) * t + 12 * lp(noise(n), 3) * 5
    ph = np.cumsum(np.maximum(rate, 5)) / SR
    tr = np.zeros(n)
    tr[np.nonzero(np.diff(np.floor(ph)) > 0)[0]] = 1.0
    tr *= 0.6 + 0.4 * dsp.RNG.random(n)
    y = sum(reson(tr, f, 12) * g for f, g in zip(f_body, (1, .7, .4)))
    if amp_curve is not None:
        y *= amp_curve
    return y


def whisper_voice(dur, syl_rate=5.0, seed_shift=0.0):
    vowels = [[(300, 100, 1), (2300, 200, .6), (3000, 250, .4)],    # ii
              [(700, 120, 1), (1200, 150, .7), (2600, 250, .4)],    # aa
              [(400, 100, 1), (800, 120, .6), (2400, 250, .3)],     # oo
              [(500, 100, 1), (1800, 160, .7), (2600, 250, .4)]]    # eh
    n = secs(dur)
    nz = noise(n)
    out = np.zeros(n)
    t = tvec(n)
    seg = secs(1.0 / syl_rate)
    for s in range(0, n, seg):
        v = vowels[dsp.RNG.integers(0, 4)]
        e = min(n, s + seg + secs(0.05))
        part = formant_bank(nz[s:e], v)
        k = e - s
        env = np.sin(np.linspace(0, np.pi, k)) ** 1.5 * dsp.RNG.uniform(0.4, 1.0)
        out[s:e] += part * env
    sib = hp(nz, 4500) * (np.sin(2 * np.pi * syl_rate * 0.5 * t + seed_shift) > 0.7) * 0.35
    return hp(out + lp(sib, 10000), 250)


def buzz(n, f=110, jitter=0.25):
    fm = f * (1 + jitter * lp(noise(n), 30) * 4)
    y = saw(fm) + 0.5 * pulse(fm * 2.01, duty=0.2)
    return hp(sat(y * 2, 2.5), 200)


def gated(n, rate=25, duty=0.35):
    """Random on/off gate (electric arcs)."""
    g = np.zeros(n)
    pos = 0
    while pos < n:
        on = secs(dsp.RNG.exponential(duty / rate))
        off = secs(dsp.RNG.exponential((1 - duty) / rate))
        g[pos:pos + on] = dsp.RNG.uniform(0.4, 1.0)
        pos += on + off
    return lp(g, 400)


def seamless(bed, events, Lr):
    """bed: continuous texture (len >= Lr + X), events: wrap-added. Returns loop of Lr samples."""
    X = len(bed) - Lr
    out = bed[:Lr].copy()
    th = np.linspace(0, np.pi / 2, X)
    w_in, w_out = np.sin(th), np.cos(th)
    if out.ndim == 2:
        w_in, w_out = w_in[:, None], w_out[:, None]
    out[:X] = bed[:X] * w_in + bed[Lr:Lr + X] * w_out
    return out + loopify(events, Lr)


def room(x, mix=0.2, rt=0.8, seed=50):
    return reverb(x, mix=mix, rt60=rt, predelay=0.008, hicut=8000, seed=seed)


# ----------------------------------------------------------------- UI
def ui_click():
    y = burst(0.12, 0.004, 1200, 6000) * 0.6
    n = len(y)
    y += sine(2200, n) * exp_env(n, 0.012) * 0.5 + sine(1100, n) * exp_env(n, 0.02) * 0.3
    return room(y, 0.08, 0.3)


def ui_hover():
    n = secs(0.14)
    t = tvec(n)
    f = 1700 + 500 * t / t[-1]
    y = sine(f, n) * seg_env(n, [(0, 0), (0.01, 1), (0.14, 0)]) ** 2 * 0.5
    y += sine(f * 2, n) * exp_env(n, 0.02) * 0.1
    return room(y, 0.15, 0.4)


def ui_confirm():
    b = np.zeros((secs(0.9), 2))
    add(b, music_box_st(81, 0.8, 1.2), 0)
    add(b, music_box_st(86, 1.0, 1.2), secs(0.08))
    add(b, pan(celesta(93, 0.25, 0.8), .2), secs(0.08))
    return room(b, 0.25, 1.0)


def ui_cancel():
    b = np.zeros((secs(0.7), 2))
    add(b, music_box_st(81, 0.7, 1.0), 0)
    add(b, music_box_st(74, 0.8, 1.0), secs(0.09))
    return room(lp(b, 5000), 0.2, 0.8)


def ui_deny():
    n = secs(0.32)
    y = np.zeros(n)
    for k in range(2):
        m = secs(0.11)
        s = pulse(155, m, duty=0.4) + 0.5 * saw(158, m)
        s = lp(s, 900) * adsr(m, 0.003, 0.05, 0.6, 0.02, note_len=0.09)
        add(y, s, secs(k * 0.13))
    return room(sat(y, 1.5), 0.1, 0.4)


def intent_tick():
    y = tick_sound(1.0, False)
    y = np.concatenate([y, np.zeros(secs(0.02))])
    return y


# ----------------------------------------------------------------- movement / combat
def step_light():
    y = thump(0.25, 190, 90, 0.04, 0.01) * 0.7
    y += burst(0.25, 0.018, 200, 2500) * 0.4
    return room(y, 0.12, 0.5)


def step_heavy():
    n = secs(0.7)
    y = thump(0.7, 120, 42, 0.16, 0.03) * 1.0
    y += burst(0.7, 0.03, 80, 1200) * 0.6
    y += burst(0.7, 0.008, 1500, 6000) * 0.15
    cr = creak(0.35, 45, 25, (380, 900, 1600))
    cr *= exp_env(len(cr), 0.12)
    add(y, cr * 0.12, secs(0.03))
    y = sat(y * 1.3, 1.4)
    return room(y, 0.18, 0.7)


def whoosh():
    return room(whoosh_core(0.55, 250, 3500, 0.45, 1.5, 0.7), 0.12, 0.6)


def hit_light():
    y = burst(0.35, 0.006, 1500, 9000) * 0.7
    y += thump(0.35, 220, 80, 0.06, 0.012) * 0.9
    y += burst(0.35, 0.04, 300, 1500) * 0.3
    return room(sat(y * 1.4, 1.5), 0.12, 0.5)


def hit_heavy():
    n = secs(0.9)
    y = burst(0.9, 0.003, 2500, 14000) * 1.0           # transient
    y += thump(0.9, 160, 38, 0.22, 0.03) * 1.3          # low thump
    cr = sat(burst(0.9, 0.035, 1200, 6000) * 3, 3) * 0.5  # crack
    add(y, cr, secs(0.004))
    y += burst(0.9, 0.09, 150, 900) * 0.4
    y = sat(y * 1.3, 1.6)
    return room(y, 0.2, 0.9)


def push_collide():
    y = thump(0.6, 110, 50, 0.13, 0.02) * 1.2
    y += burst(0.6, 0.05, 60, 600) * 0.6
    rat = impulses(secs(0.6), 25, secs(0.02), secs(0.35), (0.05, 0.3), "exp", secs(0.08))
    y += reson(rat, 1300, 5) * 0.3 + reson(rat, 2900, 8) * 0.15
    return room(sat(y * 1.2, 1.3), 0.15, 0.6)


def death():
    dur = 2.2
    n = secs(dur)
    t = tvec(n)
    w = np.stack([whisper_voice(dur, 6, 0), whisper_voice(dur, 4.5, 1)], axis=1)
    env = seg_env(n, [(0, 0), (0.15, 1), (1.2, .6), (dur, 0)])
    w *= env[:, None] * 0.9
    f = 110 * 2 ** (-1.5 * t / dur)
    drone = (saw(f) + saw(f * 1.01)) * 0.5
    drone = lp(drone, 600) * seg_env(n, [(0, 0), (0.1, .7), (dur, 0)]) * 0.5
    gr = np.zeros(n)                         # dissolving grains
    for _ in range(160):
        p = int(dsp.RNG.uniform(0.05, 1.8) * SR)
        g = burst(0.03, 0.006, 1500, 7000) * dsp.RNG.uniform(.1, .5) * (1 - p / n)
        add(gr, g, p)
    y = w + pan(drone, 0) + pan(gr, dsp.RNG.uniform(-.5, .5))
    return reverb(y, 0.45, 2.2, 0.03, hicut=6000, seed=51)


def spawn():
    dur = 1.8
    n = secs(dur)
    rum = lp(brown(n), 110, 2) * seg_env(n, [(0, 0), (0.6, 1), (1.4, .7), (dur, 0)]) * 1.2
    rum += lp(noise(n), 400) * seg_env(n, [(0, 0), (0.8, .3), (dur, 0)]) * 0.3
    cr = creak(1.3, 25, 70, (330, 760, 1450), seg_env(secs(1.3), [(0, 0), (0.3, 1), (1.0, .8), (1.3, 0)]))
    y = rum.copy()
    add(y, cr * 0.25, secs(0.3))
    deb = impulses(n, 60, secs(0.2), n, (0.05, 0.4))
    y += reson(deb, 900, 4) * 0.2 + reson(deb, 2200, 6) * 0.1
    return reverb(sat(y, 1.2), 0.25, 1.4, seed=52)


def heartbeat():
    b = np.zeros(secs(0.9))
    add(b, heartbeat_sound(1.0), 0)
    add(b, heartbeat_sound(0.65, True), secs(0.24))
    return room(b, 0.15, 0.7)


# ----------------------------------------------------------------- fire
def fire_ignite():
    dur = 1.3
    n = secs(dur)
    y = np.zeros(n)
    scr = burst(0.12, 0.04, 2000, 7000) * (1 + 0.5 * np.sin(np.arange(secs(0.12)) / 9))
    add(y, scr * 0.5, 0)
    wh = whoosh_core(1.1, 150, 1800, 0.25, 0.9, stereo=False)
    add(y, wh * 1.2, secs(0.06))
    add(y, crackle(secs(1.2), 25) * 0.5 * np.linspace(0.3, 1, secs(1.2)), secs(0.1))
    add(y, thump(0.4, 90, 40, 0.15) * 0.6, secs(0.08))
    return room(y, 0.15, 0.8)


def fire_loop():
    Lr = secs(4.0)
    X = secs(0.8)
    n = Lr + X
    t = tvec(n)
    roar = lp(brown(n), 350) * 0.8 + bp(noise(n), 300, 1500) * 0.25
    roar *= 0.75 + 0.25 * lp(noise(n), 3) * 6
    hiss = hp(noise(n), 3000) * 0.05
    bed = roar + hiss
    ev = crackle(Lr + secs(0.2), 140, 1200, 7000)
    pops = impulses(Lr + secs(0.2), 18, amp=(0.5, 1.0))
    ev += reson(pops, 300, 3) * 0.8 + reson(pops, 2400, 5) * 0.4
    y = seamless(bed, ev * 0.7, Lr)
    st = np.stack([y, np.roll(y, secs(0.017))], axis=1)
    return st


def fire_burst():
    dur = 1.6
    n = secs(dur)
    t = tvec(n)
    x = noise(n)
    fc = np.interp(t, [0, 0.12, 0.5, dur], [200, 3200, 1200, 400])
    y = sweep(x, fc, "low", 1.4) * seg_env(n, [(0, 0), (0.05, 1), (0.4, .7), (dur, 0)]) * 1.3
    y += thump(dur, 110, 32, 0.35, 0.05) * 1.1
    y += crackle(n, 50) * np.linspace(1, 0, n) * 0.5
    y = sat(y * 1.2, 1.5)
    return reverb(pan(y, 0) + whoosh_core(dur, 200, 2500, 0.2, 1.0) * 0.4, 0.2, 1.6, seed=53)


def explosion():
    dur = 2.8
    n = secs(dur)
    t = tvec(n)
    y = boom(dur, 75, 26, 1.0) * 1.4
    y += lp(brown(n), 300) * exp_env(n, 0.5, 0.002) * 0.9
    y += sat(burst(dur, 0.06, 500, 5000) * 3, 2.5) * 0.4      # crunch
    y += burst(dur, 0.004, 3000, 15000) * 0.6
    deb = np.zeros(n)
    for _ in range(120):
        p = int(dsp.RNG.exponential(0.35) * SR) + secs(0.1)
        if p >= n:
            continue
        k = secs(0.05)
        d = reson(noise(k) * exp_env(k, 0.003), dsp.RNG.uniform(800, 5000), 6) * dsp.RNG.uniform(.05, .3)
        add(deb, d * (1 - p / n), p)
    y = sat(y * 1.1, 1.4)
    st = pan(y, 0) + np.stack([deb, np.roll(deb, 400)], axis=1)
    return reverb(st, 0.3, 2.2, 0.02, hicut=6000, seed=54)


def burn_tick():
    n = secs(0.45)
    y = bp(noise(n), 2000, 9000) * seg_env(n, [(0, 0), (0.02, 1), (0.45, 0)]) * 0.35
    y += crackle(n, 10) * 0.8
    y += thump(0.45, 160, 70, 0.05) * 0.3
    return room(y, 0.1, 0.5)


# ----------------------------------------------------------------- water
def water_splash():
    dur = 1.3
    n = secs(dur)
    y = burst(dur, 0.12, 400, 5000) * 0.8
    y += burst(dur, 0.25, 150, 1200) * 0.3
    y += thump(dur, 150, 60, 0.07) * 0.6
    drops = np.zeros(n)
    for _ in range(35):
        p = int(dsp.RNG.exponential(0.25) * SR) + secs(0.05)
        if p < n - secs(0.1):
            add(drops, bubble(dsp.RNG.uniform(800, 3200), 0.06, dsp.RNG.uniform(1.5, 2.5), 0.015) *
                dsp.RNG.uniform(.1, .5), p)
    y += drops
    return reverb(pan(y, 0), 0.2, 1.0, seed=55)


def water_wave():
    dur = 2.6
    n = secs(dur)
    t = tvec(n)
    x = np.stack([noise(n), noise(n)], axis=1)
    fc = np.interp(t, [0, 1.0, 1.6, dur], [300, 3500, 2000, 500])
    y = np.stack([sweep(x[:, c], fc * (1 + 0.1 * c), "low", 0.9) for c in range(2)], axis=1)
    env = seg_env(n, [(0, 0), (1.0, 1), (1.4, .9), (dur, 0)]) ** 1.3
    y *= env[:, None]
    fizz = hp(noise(n), 4000) * seg_env(n, [(0, 0), (1.1, .1), (1.5, .35), (dur, 0)])
    y += np.stack([fizz, np.roll(fizz, 300)], axis=1)
    y += pan(lp(brown(n), 120) * env * 0.6, 0)
    return reverb(y, 0.2, 1.5, seed=56)


def water_slap():
    dur = 0.55
    n = secs(dur)
    y = burst(dur, 0.025, 600, 6000) * 1.0
    y += thump(dur, 200, 70, 0.05) * 0.8
    for _ in range(8):
        p = secs(dur * dsp.RNG.uniform(0.05, 0.4))
        add(y, bubble(dsp.RNG.uniform(1000, 3000), 0.05, 2.0, 0.012) * dsp.RNG.uniform(.1, .4), p)
    return room(sat(y * 1.3, 1.4), 0.12, 0.6)


def water_bubble():
    dur = 1.1
    n = secs(dur)
    y = np.zeros(n)
    t = 0.0
    while t < dur - 0.12:
        add(y, bubble(dsp.RNG.uniform(350, 1300), 0.1, dsp.RNG.uniform(1.4, 2.2), 0.03) *
            dsp.RNG.uniform(.3, 1.0), secs(t))
        t += dsp.RNG.exponential(0.07)
    return room(y, 0.2, 0.6)


# ----------------------------------------------------------------- poison
def poison_bubble():
    dur = 1.3
    n = secs(dur)
    y = np.zeros(n)
    t = 0.0
    while t < dur - 0.2:
        f = dsp.RNG.uniform(120, 420)
        b = bubble(f, 0.18, dsp.RNG.uniform(1.6, 2.6), 0.06)
        b = sat(b * 1.5, 1.5) + reson(b, f * 3, 4) * 0.3
        add(y, b * dsp.RNG.uniform(.4, 1.0), secs(t))
        t += dsp.RNG.exponential(0.12)
    y += lp(brown(n), 200) * 0.15
    return room(y, 0.15, 0.7)


def poison_gas():
    dur = 2.0
    n = secs(dur)
    t = tvec(n)
    x = np.stack([noise(n), noise(n)], axis=1)
    fc = np.interp(t, [0, 0.4, dur], [2500, 6000, 3500])
    y = np.stack([sweep(x[:, c], fc, "band", 1.2) for c in range(2)], axis=1)
    y += hp(x, 7000) * 0.3
    env = seg_env(n, [(0, 0), (0.15, 1), (1.2, .7), (dur, 0)])
    y *= env[:, None] * (0.85 + 0.15 * np.sin(2 * np.pi * 7 * t))[:, None]
    return reverb(y, 0.2, 1.2, seed=57)


def poison_burst():
    dur = 1.5
    n = secs(dur)
    y = np.zeros(n)
    pop = bubble(90, 0.25, 3.0, 0.06) * 1.2 + burst(0.25, 0.03, 300, 3000) * 0.6
    add(y, sat(pop * 1.5, 1.6), 0)
    splat = np.zeros(secs(0.5))
    for _ in range(14):
        add(splat, bubble(dsp.RNG.uniform(200, 900), 0.08, 2.0, 0.02) * dsp.RNG.uniform(.2, .6),
            secs(dsp.RNG.uniform(0, 0.35)))
    add(y, splat, secs(0.03))
    hiss = hp(noise(n), 3500) * seg_env(n, [(0, 0), (0.08, .5), (0.5, .35), (dur, 0)])
    y += hiss
    return reverb(pan(y, 0), 0.2, 1.1, seed=58)


def whisper():
    dur = 2.0
    n = secs(dur)
    out = np.zeros((n, 2))
    for k in range(4):
        w = whisper_voice(dur - 0.2, 4 + k, k)
        env = seg_env(len(w), [(0, 0), (0.25, 1), (1.3, .8), (dur - 0.2, 0)])
        add(out, pan(w * env * (0.9 - 0.15 * k), [-0.7, 0.6, -0.25, 0.3][k]), secs(0.05 * k))
    # dark undertone
    t = tvec(n)
    under = lp(saw(55 * (1 + 0.01 * np.sin(2 * np.pi * 0.5 * t))), 300) * seg_env(n, [(0, 0), (0.5, .2), (dur, 0)])
    out += pan(under, 0)
    return reverb(out, 0.4, 2.0, 0.03, hicut=7000, seed=59)


# ----------------------------------------------------------------- electric
def zap():
    dur = 0.4
    n = secs(dur)
    y = buzz(n, 120, 0.4) * gated(n, 40, 0.6) * exp_env(n, 0.12)
    y += hp(noise(n), 5000) * exp_env(n, 0.04) * 0.6
    y += burst(dur, 0.003, 3000, 15000) * 0.8
    y = bitcrush(y * 0.8, 8, 2)
    return room(y, 0.1, 0.5)


def zap_chain():
    dur = 1.3
    n = secs(dur)
    y = buzz(n, 95, 0.5) * gated(n, 18, 0.55) * seg_env(n, [(0, 1), (1.0, .8), (dur, 0)]) * 0.6
    t = 0.0
    while t < dur - 0.15:
        k = secs(0.08)
        s = burst(0.08, 0.008, 2000, 14000) + buzz(k, dsp.RNG.uniform(150, 300), 0.6) * exp_env(k, 0.02) * 0.6
        add(y, s * dsp.RNG.uniform(.5, 1), secs(t))
        t += dsp.RNG.uniform(0.06, 0.18)
    y = bitcrush(y * 0.8, 8, 2)
    st = np.stack([y, np.roll(y, secs(0.006))], axis=1)
    return reverb(st, 0.15, 0.9, seed=60)


def thunder():
    dur = 4.5
    n = secs(dur)
    crack = burst(0.4, 0.05, 1000, 12000) * 1.0 + burst(0.4, 0.12, 200, 3000) * 0.6
    crack = sat(crack * 2, 2)
    out = np.zeros((n, 2))
    add(out, pan(crack, -0.2), 0)
    for c in range(2):
        rum = lp(brown(n), 160, 2)
        am = np.zeros(n)
        for _ in range(9):
            p = int(dsp.RNG.uniform(0.05, 2.6) * SR)
            k = secs(dsp.RNG.uniform(0.3, 1.2))
            seg = np.sin(np.linspace(0, np.pi, k)) * dsp.RNG.uniform(0.4, 1.0)
            add(am, seg, p)
        am = lp(am, 20) * seg_env(n, [(0, .4), (0.2, 1), (2.5, .8), (dur, 0)])
        out[:, c] += rum * am * 1.3
    out += pan(thump(dur, 70, 28, 0.9, 0.1), 0) * 0.5
    return reverb(sat(out, 1.2), 0.3, 3.0, 0.02, hicut=5000, seed=61)


def storm_loop():
    Lr = secs(4.0)
    X = secs(1.0)
    n = Lr + X
    t = tvec(n)
    rain = np.stack([bp(noise(n), 900, 9000), bp(noise(n), 900, 9000)], axis=1) * 0.35
    rain *= (0.85 + 0.15 * lp(noise(n), 2) * 6)[:, None]
    rum = lp(brown(n), 90) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 4.0) ** 2)
    bed = rain + pan(rum, 0) * 0.8
    ev = np.zeros((Lr + secs(0.5), 2))
    for _ in range(500):
        p = dsp.RNG.integers(0, Lr)
        k = secs(0.012)
        d = reson(noise(k) * exp_env(k, 0.001), dsp.RNG.uniform(2000, 7000), 8) * dsp.RNG.uniform(.05, .3)
        add(ev, pan(d, dsp.RNG.uniform(-.9, .9)), p)
    # distant roll
    k = secs(2.5)
    roll = lp(brown(k), 120) * np.sin(np.linspace(0, np.pi, k)) ** 2 * 0.9
    add(ev, pan(roll, 0.3), secs(1.2))
    y = seamless(bed, ev, Lr)
    return y


# ----------------------------------------------------------------- magic / special
def shield():
    dur = 1.4
    n = secs(dur)
    b = np.zeros((n, 2))
    for k, m in enumerate((74, 81, 86, 90)):
        y = fm_bell(float(_mh(m)), dur, ratio=2.01, index=2.5, tau=0.6, itau=0.15) * 0.35
        add(b, pan(y, -0.5 + 0.33 * k), secs(0.03 * k))
    t = tvec(n)
    hum = (sine(110, n) + 0.5 * sine(220.7, n)) * seg_env(n, [(0, 0), (0.08, .6), (dur, 0)]) * 0.4
    b += pan(hum, 0)
    b += whoosh_core(dur, 1000, 8000, 0.15, 2.0, 0.4) * 0.3
    return reverb(b, 0.35, 1.8, seed=62)


def teleport():
    dur = 1.1
    n = secs(dur)
    t = tvec(n)
    f = 300 * 2 ** (4 * np.sin(np.pi * t / dur))
    y = sine(f, n) * 0.3 + sine(f * 1.5, n) * 0.15
    y *= np.sin(np.pi * t / dur) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 22 * t))
    sh = hp(noise(n), 6000) * np.sin(np.pi * t / dur) ** 3 * 0.25
    st = pan(y + sh, 0) + whoosh_core(dur, 400, 6000, 0.5, 1.5, 0.9) * 0.6
    return reverb(st, 0.35, 1.5, seed=63)


def lantern_smash():
    dur = 1.6
    gl = glass_shatter(dur, 120)
    n = len(gl)
    cl = metal(620, dur, ratios=(1, 2.76, 5.40, 8.93), tau=0.9) * 0.6
    cl += thump(dur, 300, 150, 0.04) * 0.4
    y = gl * 0.9 + cl
    st = np.stack([y, np.roll(y, 200)], axis=1)
    return reverb(st, 0.2, 1.2, seed=64)


def chrysalis_form():
    dur = 3.2
    n = secs(dur)
    t = tvec(n)
    rise = 2 ** (7 / 12 * (t / dur) ** 1.5)
    b = np.zeros((n, 2))
    for m, p in ((50, -.3), (57, .3), (62, -.1), (69, .1)):
        f = float(_mh(m)) * rise
        s = string_ens(f, n, lp_fc=1500 + 3000 * 0, detunes=(-12, 12))
        b += s * 0.25
    sh = np.zeros(n)
    for k, m in enumerate((81, 86, 89, 93, 98)):
        sh += sine(float(_mh(m)) * rise, n) * (0.5 + 0.5 * np.sin(2 * np.pi * (6 + k) * t + k)) * 0.08
    env = seg_env(n, [(0, 0), (2.6, 1), (3.0, .8), (dur, 0)])
    b += pan(sh, 0) * 1.0
    b *= env[:, None]
    b += whoosh_core(dur, 500, 9000, 0.85, 1.2, 0.5) * 0.25
    return reverb(b, 0.35, 2.0, seed=65)


def chrysalis_crack():
    dur = 0.8
    n = secs(dur)
    y = np.zeros(n)
    for k in range(4):
        p = secs(dsp.RNG.uniform(0, 0.35))
        c = burst(0.05, 0.004, 1500, 12000) + reson(burst(0.05, 0.002), dsp.RNG.uniform(600, 1500), 6) * 0.6
        add(y, c * dsp.RNG.uniform(.4, 1.0), p)
    cr = creak(0.5, 90, 40, (700, 1600, 3200)) * exp_env(secs(0.5), 0.2) * 0.2
    add(y, cr, secs(0.05))
    y += shards(dur, 25, 0.2, 3000, 10000, 0.25)
    return room(y, 0.2, 0.8)


def chrysalis_burst():
    dur = 2.2
    n = secs(dur)
    y = glass_shatter(dur, 220) * 1.0
    y += boom(dur, 90, 30, 0.7) * 1.1
    y += burst(dur, 0.15, 200, 2000) * 0.3
    st = np.stack([y, np.roll(y, 250)], axis=1) + whoosh_core(dur, 300, 6000, 0.1, 1.0, 0.8) * 0.4
    return reverb(st, 0.3, 2.0, seed=66)


def wings_unfurl():
    dur = 2.1
    n = secs(dur)
    t = tvec(n)
    wh = whoosh_core(dur, 120, 2500, 0.45, 1.0, 0.9) * 1.2
    flap = whoosh_core(0.5, 100, 900, 0.5, 0.8, 0.3)
    b = wh
    add(b, flap * 0.8, secs(0.2))
    roar = lp(brown(n), 500) * 0.7 + bp(noise(n), 300, 2500) * 0.3
    roar *= seg_env(n, [(0, 0), (0.6, .3), (1.0, 1), (1.6, .8), (dur, 0)])
    roar += crackle(n, 60) * seg_env(n, [(0, 0), (0.9, 1), (dur, 0)]) * 0.5
    b += np.stack([roar, np.roll(roar, secs(0.013))], axis=1)
    b += pan(thump(dur, 80, 35, 0.4) * seg_env(n, [(0, 0), (0.85, 0), (0.9, 1), (dur, 1)]), 0) * 0.5
    return reverb(sat(b, 1.2), 0.25, 1.8, seed=67)


def flash_impact():
    dur = 0.3
    y = burst(dur, 0.002, 1500, 16000) * 1.0
    y += thump(dur, 180, 45, 0.08, 0.01) * 1.2
    y += burst(dur, 0.03, 100, 3000) * 0.6
    return room(sat(y * 2.0, 2.5), 0.08, 0.4)


def crawler_bite():
    dur = 0.45
    n = secs(dur)
    y = np.zeros(n)
    for p in (0, 0.09):
        c = burst(0.1, 0.006, 1200, 6000) * 0.8 + thump(0.1, 300, 120, 0.02) * 0.6
        add(y, c, secs(p))
    crunch = sat(burst(0.25, 0.05, 800, 3500) * 3, 3) * 0.4
    crunch *= (1 + 0.8 * np.sign(np.sin(2 * np.pi * 45 * tvec(len(crunch)))))
    add(y, crunch, secs(0.1))
    add(y, bubble(400, 0.08, 1.8, 0.02) * 0.4, secs(0.12))
    return room(y, 0.1, 0.5)


def spit():
    dur = 0.55
    n = secs(dur)
    t = tvec(n)
    fc = np.interp(t, [0, 0.08, dur], [5000, 2500, 900])
    y = sweep(noise(n), fc, "band", 1.6) * seg_env(n, [(0, 0), (0.01, 1), (0.15, .5), (dur, 0)])
    for _ in range(6):
        add(y, bubble(dsp.RNG.uniform(600, 1800), 0.05, 2.2, 0.012) * dsp.RNG.uniform(.1, .4),
            secs(dsp.RNG.uniform(0.02, 0.25)))
    return room(y, 0.12, 0.5)


def roll():
    dur = 1.1
    n = secs(dur)
    t = tvec(n)
    y = lp(brown(n), 220) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 4.5 * t)))
    y += sine(55 + 10 * np.sin(2 * np.pi * 4.5 * t), n) * 0.3
    deb = impulses(n, 40, amp=(0.05, 0.3))
    y += reson(deb, 1500, 5) * 0.2
    y *= seg_env(n, [(0, 0), (0.1, 1), (0.85, .9), (dur, 0)])
    return reverb(pan(y, 0) * np.linspace([1.2, 0.6], [0.6, 1.2], n), 0.15, 0.8, seed=68)


def lamp_throw():
    dur = 1.3
    n = secs(dur)
    b = whoosh_core(0.6, 300, 4000, 0.5, 1.5, 0.8)
    b = np.concatenate([b, np.zeros((n - len(b), 2))])
    ring = partials(1480, 1.0, [1, 2.32, 4.25, 6.8], [1, .6, .35, .2], [0.5, .3, .18, .1], 0.003)
    ring *= 0.6 + 0.4 * np.sin(2 * np.pi * 5 * tvec(len(ring)))
    add(b, pan(ring * 0.35, 0.3), secs(0.05))
    return reverb(b, 0.25, 1.2, seed=69)


def globe_hit():
    dur = 0.7
    y = burst(dur, 0.004, 500, 5000) * 0.6
    y += partials(1210, dur, [1, 2.71, 5.1, 8.3], [1, .5, .3, .15], [0.25, .14, .07, .04], 0.0005) * 0.6
    y += thump(dur, 400, 200, 0.03) * 0.4
    return room(y, 0.15, 0.6)


def globe_crack():
    dur = 0.9
    y = burst(dur, 0.006, 1500, 14000) * 0.8
    y += partials(1210, dur, [1, 2.71, 5.1], [1, .5, .3], [0.12, .08, .05], 0.0005) * 0.4
    y += shards(dur, 30, 0.12, 3000, 11000, 0.5)
    k = secs(0.3)
    add(y, creak(0.3, 150, 60, (1800, 3500, 6000)) * exp_env(k, 0.1) * 0.25, secs(0.02))
    return room(y, 0.15, 0.7)


def globe_shatter():
    dur = 2.0
    y = glass_shatter(dur, 200)
    y += partials(1210, dur, [1, 2.71, 5.1], [1, .5, .3], [0.1, .06, .04], 0.0005) * 0.4
    y += thump(dur, 200, 70, 0.1) * 0.5
    st = np.stack([y, np.roll(y, 180)], axis=1)
    return reverb(st, 0.25, 1.4, seed=70)


# ----------------------------------------------------------------- 23 §8 D：新元素和外壳（霜、蜡、草、风、泡泡、小火车、油、治疗、界面）
def heal():
    """回血：柔和的八音盒上行三音 + 亮闪。"""
    b = np.zeros((secs(1.2), 2))
    for k, m in enumerate([74, 78, 81]):
        add(b, music_box_st(m, 0.7, 1.0), secs(k * 0.07))
    sh = shards(0.8, 30, 0.25, 4000, 11000, 0.25)
    add(b, to_stereo(sh), secs(0.12))
    return room(b, 0.3, 1.2)


def frost_hit():
    """霜攻：冰晶碎裂 + 高频脆响 + 冷风尾。"""
    y = burst(0.5, 0.01, 2500, 12000) * 0.5
    add(y, shards(0.6, 45, 0.12, 3000, 12000, 0.7), 0)
    n = len(y)
    y += partials(1568, 0.5, [1, 2.76, 5.4], [1, .4, .2], [0.25, 0.12, 0.06])[:n] * 0.35
    st = to_stereo(y)
    add(st, whoosh_core(0.5, 2000, 7000, 0.3, 2.0, 0.5) * 0.25, secs(0.05))
    return room(st, 0.2, 0.9)


def freeze():
    """结冰：冰面蔓延的噼啪 + 上升的晶体泛音。"""
    n = secs(1.1)
    t = tvec(n)
    y = crackle(n, 70, 2500, 9000) * (0.3 + 0.7 * t / t[-1])
    f = 900 + 900 * t / t[-1]
    y += sine(f, n) * seg_env(n, [(0, 0), (0.6, 0.25), (1.1, 0)]) * 0.25
    y += sine(f * 2.01, n) * seg_env(n, [(0, 0), (0.7, 0.12), (1.1, 0)]) * 0.2
    return room(pan(y, 0.0), 0.25, 1.0)


def thaw():
    """融化：几滴水 + 轻微的嘶。"""
    y = np.zeros(secs(0.9))
    for k, f0 in enumerate([1400, 1100, 1700]):
        add(y, bubble(f0, 0.09, 1.6, 0.02) * 0.6, secs(0.05 + k * 0.17))
    y += burst(0.9, 0.25, 3000, 9000) * 0.08
    return room(y, 0.25, 0.8)


def ice_slide():
    """冰面滑行：带音高的刮擦。"""
    n = secs(0.6)
    t = tvec(n)
    x = bp(noise(n), 1800, 5000)
    x = sweep(x, 2500 + 2500 * t / t[-1], "band", 4.0)
    y = x * seg_env(n, [(0, 0), (0.04, 1), (0.45, 0.6), (0.6, 0)]) * 0.6
    return room(pan(y, -0.2), 0.12, 0.5)


def wax_splat():
    """蜡：黏稠的落地啪嗒 + 余温的嘶。"""
    y = thump(0.4, 220, 80, 0.06, 0.015) * 0.7
    y += burst(0.4, 0.02, 300, 2500) * 0.5
    add(y, bubble(500, 0.12, 0.6, 0.04) * 0.4, secs(0.03))
    y += burst(0.4, 0.15, 4000, 10000) * 0.06
    return room(sat(y, 1.3), 0.15, 0.6)


def wax_harden():
    """蜡块凝固：低沉的咔 + 木质共鸣。"""
    y = burst(0.35, 0.004, 800, 4000) * 0.7
    n = len(y)
    y += partials(240, 0.35, [1, 2.3, 3.9], [1, .5, .2], [0.12, 0.06, 0.03])[:n] * 0.5
    return room(y, 0.18, 0.6)


def grass_rustle():
    """草：一阵沙沙的叶子声。"""
    n = secs(0.7)
    y = np.zeros(n)
    for k in range(9):
        m = secs(0.12)
        g = bp(noise(m), 2500, 8000) * seg_env(m, [(0, 0), (0.02, 1), (0.12, 0)])
        add(y, g * (0.4 + 0.5 * rng().random()), secs(0.04 + k * 0.06 + 0.02 * rng().random()))
    y += burst(0.7, 0.2, 600, 2500) * 0.15
    return pan(y, 0.15)


def vine_whip():
    """藤蔓：抽打的破风 + 啪。"""
    st = whoosh_core(0.35, 600, 5000, 0.6, 2.0, 0.4) * 0.6
    snap = burst(0.25, 0.005, 1500, 9000) * 0.8
    add(st, to_stereo(snap), secs(0.2))
    return room(st, 0.12, 0.5)


def grow():
    """长草、发芽：快速上行的木质泛音 + 沙沙。"""
    n = secs(0.8)
    t = tvec(n)
    f = 300 * (2 ** (2 * t / t[-1]))
    y = tri(f, n) * seg_env(n, [(0, 0), (0.05, 0.4), (0.7, 0.2), (0.8, 0)]) * 0.35
    st = to_stereo(lp(y, 2000))
    add(st, grass_rustle() * 0.6, 0)
    return room(st, 0.2, 0.8)


def wind_gust():
    """风：从远到近的阵风。"""
    n = secs(1.2)
    t = tvec(n)
    x = lp(noise(n), 2500)
    x = sweep(x, 280 + 900 * np.sin(np.pi * t / t[-1]) ** 2, "band", 1.5)
    x += lp(brown(n), 400) * 0.3
    y = x * seg_env(n, [(0, 0), (0.45, 1), (1.2, 0)]) * 0.7
    l = y
    r = np.concatenate([np.zeros(secs(0.02)), y[:-secs(0.02)]])
    st = np.stack([l, r], axis=1)
    return room(st, 0.15, 0.7)


def pinwheel():
    """纸风车：快速的纸片哗啦旋转。"""
    n = secs(0.8)
    t = tvec(n)
    rate = 14 + 20 * np.exp(-t / 0.4)
    gate = (np.sin(2 * np.pi * np.cumsum(rate) / dsp.SR) > 0.3).astype(float)
    y = bp(noise(n), 2000, 7000) * gate * seg_env(n, [(0, 0), (0.03, 1), (0.8, 0)]) * 0.5
    return room(y, 0.12, 0.5)


def bubble_pop():
    """泡泡：一串清亮的啵。"""
    y = np.zeros(secs(0.7))
    for k in range(5):
        f0 = 700 + 900 * rng().random()
        add(y, bubble(f0, 0.07, 2.2, 0.015) * (0.5 + 0.4 * rng().random()), secs(0.02 + k * 0.08 + 0.03 * rng().random()))
    add(y, burst(0.08, 0.004, 3000, 10000) * 0.5, secs(0.36))
    return room(y, 0.2, 0.7)


def bubble_trap():
    """困泡：包住的嗡 + 软弹。"""
    n = secs(0.9)
    t = tvec(n)
    y = sine(320 + 60 * np.sin(2 * np.pi * 6 * t), n) * seg_env(n, [(0, 0), (0.05, 0.5), (0.9, 0)]) * 0.4
    y += sine(640, n) * exp_env(n, 0.2) * 0.15
    add(y, bubble(450, 0.15, 0.8, 0.05) * 0.5, 0)
    return room(y, 0.3, 1.0)


def train_chug():
    """铁皮小火车：两声 choo-choo + 铁轨咔嗒。"""
    b = np.zeros((secs(1.3), 2))
    for k in range(2):
        m = secs(0.35)
        x = bp(noise(m), 500, 2200) * seg_env(m, [(0, 0), (0.02, 1), (0.3, 0.2), (0.35, 0)])
        wh = (sine(587, m) + 0.6 * sine(740, m)) * seg_env(m, [(0, 0), (0.04, 0.4), (0.3, 0.3), (0.35, 0)])
        add(b, to_stereo(x * 0.5 + wh * 0.35), secs(k * 0.42))
    for k in range(4):
        add(b, to_stereo(burst(0.06, 0.004, 2000, 8000) * 0.5), secs(0.85 + k * 0.1))
    return room(b, 0.15, 0.6)


def oil_splat():
    """油：滑腻的泼洒。"""
    y = burst(0.5, 0.05, 200, 1800) * 0.6
    for k in range(3):
        add(y, bubble(300 + 150 * k, 0.1, 0.5, 0.04) * 0.4, secs(0.02 + k * 0.05))
    return room(lp(y, 3000), 0.12, 0.5)


def steam_hiss():
    """蒸汽：尖锐的嘶。"""
    n = secs(0.9)
    y = hp(noise(n), 3500) * seg_env(n, [(0, 0), (0.03, 1), (0.5, 0.5), (0.9, 0)]) * 0.45
    return room(pan(y, 0.1), 0.15, 0.6)


def ui_page():
    """翻页（帮助、制作人员）：纸张的唰。"""
    n = secs(0.35)
    t = tvec(n)
    x = sweep(noise(n), 1500 + 4000 * t / t[-1], "band", 1.5)
    y = x * seg_env(n, [(0, 0), (0.05, 1), (0.35, 0)]) * 0.5
    return room(y, 0.1, 0.3)


def tip_chime():
    """提示卡出现：两声轻柔的钢片琴。"""
    b = np.zeros((secs(1.0), 2))
    add(b, pan(celesta(88, 0.5, 0.9), -.2), 0)
    add(b, pan(celesta(93, 0.45, 0.9), .2), secs(0.1))
    return room(b, 0.3, 1.0)


# ----------------------------------------------------------------- 策划案 20 第 4 批：牙仙、缝线布偶
def tooth_tink():
    """牙仙：小牙齿敲在地板上的"叮" + 一声小硬币。"""
    y = burst(0.5, 0.003, 2500, 9000) * 0.5
    n = len(y)
    y += partials(2093, 0.5, [1, 2.4, 4.1], [1, .35, .15], [0.18, 0.08, 0.04])[:n] * 0.45
    b = np.zeros((n + secs(0.4), 2))
    add(b, pan(y, -0.1), 0)
    add(b, music_box_st(93, 0.5, 0.6), secs(0.09))
    return room(b, 0.2, 0.8)


def floor_crack():
    """裂地板 / 塌陷：木板吱嘎 + 断裂的咔 + 下落的闷响。"""
    n = secs(0.9)
    t = tvec(n)
    creak = sweep(bp(noise(n), 200, 1800), 500 - 250 * t / t[-1], "band", 8.0) * seg_env(n, [(0, 0), (0.05, 0.6), (0.35, 0.4), (0.45, 0)])
    y = creak * 0.5
    add(y, burst(0.3, 0.006, 700, 5000) * 0.9, secs(0.32))
    add(y, crackle(secs(0.3), 18, 1500, 6000) * 0.4, secs(0.34))
    add(y, thump(0.5, 110, 40, 0.12, 0.03) * 0.7, secs(0.4))
    return room(sat(y, 1.2), 0.18, 0.7)


def needle_stitch():
    """缝线布偶：针扎进布的噗 + 线被拉紧的嗖。"""
    y = burst(0.15, 0.01, 1200, 6000) * 0.5
    st = to_stereo(np.concatenate([y, np.zeros(secs(0.45))]))
    pull = whoosh_core(0.35, 2500, 9000, 0.7, 4.0, 0.3) * 0.35
    add(st, pull, secs(0.12))
    add(st, to_stereo(burst(0.12, 0.004, 3000, 10000) * 0.3), secs(0.42))
    return room(st, 0.15, 0.6)


def cotton_burst():
    """爆棉：闷闷的"噗"一下炸开 + 棉絮落下的沙沙。"""
    y = thump(0.6, 160, 55, 0.1, 0.02) * 0.8
    y += lp(burst(0.6, 0.09, 200, 3000), 2500) * 0.6
    st = to_stereo(sat(y, 1.6))
    fluff = np.zeros(secs(1.0))
    for k in range(12):
        m = secs(0.08)
        g = bp(noise(m), 3000, 9000) * seg_env(m, [(0, 0), (0.01, 1), (0.08, 0)])
        add(fluff, g * (0.15 + 0.15 * rng().random()), secs(0.15 + k * 0.06 + 0.03 * rng().random()))
    add(st, pan(fluff, 0.2), 0)
    return room(st, 0.22, 0.9)


# ----------------------------------------------------------------- 剪纸夜灯界面（策划案 36）
def coin():
    """商店买下：两三枚硬币叮当落进罐子"""
    b = np.zeros((secs(0.7), 2))
    for k, (f, t) in enumerate([(2630, 0.0), (3120, 0.07), (2890, 0.16)]):
        m = secs(0.45)
        y = (sine(f, m) + 0.6 * sine(f * 2.76, m) + 0.35 * sine(f * 5.4, m)) * exp_env(m, 0.09) * 0.4
        y += bp(noise(m), 4000, 11000) * exp_env(m, 0.004) * 0.5
        add(b, pan(y, -0.25 + 0.25 * k), secs(t))
    return room(b, 0.2, 0.7)


def card_deal():
    """一张纸卡落下：短促的纸声 + 一点点轻拍"""
    n = secs(0.16)
    y = bp(noise(n), 1800, 7000) * seg_env(n, [(0, 0), (0.008, 1), (0.05, 0.35), (0.16, 0)]) * 0.7
    y += lp(noise(n), 400) * exp_env(n, 0.01) * 0.5
    return room(y, 0.1, 0.35)


SFX = ["ui_click", "ui_hover", "ui_confirm", "ui_cancel", "ui_deny", "intent_tick", "step_light", "step_heavy",
       "whoosh", "hit_light", "hit_heavy", "push_collide", "death", "spawn", "heartbeat",
       "fire_ignite", "fire_loop", "fire_burst", "explosion", "burn_tick",
       "water_splash", "water_wave", "water_slap", "water_bubble",
       "poison_bubble", "poison_gas", "poison_burst", "whisper",
       "zap", "zap_chain", "thunder", "storm_loop",
       "shield", "teleport", "lantern_smash", "chrysalis_form", "chrysalis_crack", "chrysalis_burst",
       "wings_unfurl", "flash_impact", "crawler_bite", "spit", "roll", "lamp_throw",
       "globe_hit", "globe_crack", "globe_shatter",
       # 新加的放在最后：前面音效的随机种子（5000 + 序号）不变
       "heal", "frost_hit", "freeze", "thaw", "ice_slide", "wax_splat", "wax_harden", "grass_rustle", "vine_whip", "grow",
       "wind_gust", "pinwheel", "bubble_pop", "bubble_trap", "train_chug", "oil_splat", "steam_hiss", "ui_page", "tip_chime",
       "tooth_tink", "floor_crack", "needle_stitch", "cotton_burst", "coin", "card_deal"]
SFX_LOOPS = {"fire_loop", "storm_loop"}


def render_sfx(name, seed):
    dsp.reseed(seed)
    y = globals()[name]()
    if name in SFX_LOOPS:
        pad = secs(1.0)
        y = np.concatenate([y[-pad:], y, y[:pad]])
        y = hp(y, 25)[pad:-pad]
        return limiter(normalize(y, -1.0), -1.0, circular=True)
    y = hp(y, 25)
    y = trim_silence(y, -54, 0.03)
    y = fade(y, 0.0005, min(0.08, len(y) / SR * 0.2))
    return limiter(normalize(y, -1.0), -1.0)
