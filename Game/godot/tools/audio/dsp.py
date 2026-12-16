"""Small offline DSP toolkit (numpy + scipy only) used by make_audio.py.

All signals are float64 numpy arrays at SR. Mono = shape (n,), stereo = shape (n, 2).
"""
import numpy as np
from scipy import signal
from scipy.ndimage import maximum_filter1d, minimum_filter1d, uniform_filter1d

SR = 44100
RNG = np.random.default_rng(1234)


def reseed(seed):
    global RNG
    RNG = np.random.default_rng(seed)


def rng():
    return RNG


# ----------------------------------------------------------------- basics
def secs(n):
    return int(round(n * SR))


def tvec(n):
    return np.arange(n) / SR


def midi_hz(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=float) - 69.0) / 12.0)


def db(x):
    return 10 ** (x / 20.0)


def to_stereo(x):
    return x if x.ndim == 2 else np.stack([x, x], axis=1)


def pan(x, p):
    """Equal-power pan of a mono signal, p in [-1, 1]."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def add(buf, sig, start, wrap_len=None):
    """Mix sig into buf at sample start (handles mono/stereo, clipping to bounds).
    If wrap_len given and start < 0, the event is moved to start + wrap_len (loop)."""
    start = int(start)
    if wrap_len is not None and start < 0:
        start += wrap_len
    if buf.ndim == 2 and sig.ndim == 1:
        sig = np.stack([sig, sig], axis=1)
    if start < 0:
        sig = sig[-start:]
        start = 0
    end = min(len(buf), start + len(sig))
    if end > start:
        buf[start:end] += sig[: end - start]


def loopify(buf, L):
    """Wrap everything past L back onto the start (overlap-add) -> seamless loop."""
    out = buf[:L].copy()
    tail = buf[L:]
    while len(tail):
        k = min(len(tail), L)
        out[:k] += tail[:k]
        tail = tail[k:]
    return out


def fade(x, fin=0.002, fout=0.01):
    x = x.copy()
    a, b = secs(fin), secs(fout)
    if a > 0:
        r = np.linspace(0, 1, a) ** 2
        x[:a] *= r if x.ndim == 1 else r[:, None]
    if b > 0:
        r = np.linspace(1, 0, b) ** 2
        x[-b:] *= r if x.ndim == 1 else r[:, None]
    return x


def trim_silence(x, thr_db=-70, keep=0.02):
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    idx = np.nonzero(a > db(thr_db))[0]
    if len(idx) == 0:
        return x
    end = min(len(x), idx[-1] + secs(keep))
    return x[:end]


# ----------------------------------------------------------------- envelopes
def adsr(n, a=0.01, d=0.1, s=0.7, r=0.2, note_len=None, curve=3.0):
    """ADSR of total length n samples. note_len (s) = gate time; release after it."""
    t = tvec(n)
    if note_len is None:
        note_len = max(n / SR - r, a)
    env = np.empty(n)
    # attack
    m = t < a
    env[m] = (t[m] / max(a, 1e-6)) ** 0.8
    # decay to sustain
    m2 = ~m
    td = t[m2] - a
    env[m2] = s + (1 - s) * np.exp(-curve * td / max(d, 1e-6))
    # release
    rel = t >= note_len
    if np.any(rel):
        i0 = np.argmax(rel)
        lvl = env[i0 - 1] if i0 > 0 else env[0]
        tr = t[rel] - note_len
        env[rel] = lvl * np.exp(-5.0 * tr / max(r, 1e-6))
    return env


def exp_env(n, tau, a=0.0015):
    t = tvec(n)
    env = np.exp(-t / tau)
    k = secs(a)
    if k > 1:
        env[:k] *= np.linspace(0, 1, k)
    return env


def seg_env(n, points):
    """Piecewise-linear envelope; points = [(time_s, level), ...]."""
    t = tvec(n)
    ts = [p[0] for p in points]
    ls = [p[1] for p in points]
    return np.interp(t, ts, ls)


# ----------------------------------------------------------------- oscillators
def _phase(freq, n=None, phase0=0.0):
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,)) if n else np.asarray(freq, float)
    dt = f / SR
    ph = (phase0 + np.cumsum(dt)) % 1.0
    return ph, np.maximum(dt, 1e-9)


def _blep(ph, dt):
    y = np.zeros_like(ph)
    m = ph < dt
    t = ph[m] / dt[m]
    y[m] = t + t - t * t - 1
    m = ph > 1 - dt
    t = (ph[m] - 1) / dt[m]
    y[m] = t * t + t + t + 1
    return y


def saw(freq, n=None, phase0=None):
    if phase0 is None:
        phase0 = RNG.random()
    ph, dt = _phase(freq, n, phase0)
    return 2 * ph - 1 - _blep(ph, dt)


def pulse(freq, n=None, duty=0.5, phase0=None):
    if phase0 is None:
        phase0 = RNG.random()
    ph, dt = _phase(freq, n, phase0)
    ph2 = (ph + 1 - duty) % 1.0
    s1 = 2 * ph - 1 - _blep(ph, dt)
    s2 = 2 * ph2 - 1 - _blep(ph2, dt)
    y = s1 - s2
    return y - np.mean(y)


def sine(freq, n=None, phase0=0.0):
    ph, _ = _phase(freq, n, phase0)
    return np.sin(2 * np.pi * ph)


def tri(freq, n=None, phase0=0.0):
    ph, _ = _phase(freq, n, phase0)
    return 2 * np.abs(2 * ph - 1) - 1


def noise(n):
    return RNG.standard_normal(n)


def brown(n):
    x = np.cumsum(RNG.standard_normal(n))
    x = hp(x, 15)
    return x / (np.std(x) + 1e-12)


def vibrato_curve(n, rate=5.5, depth_cents=20, delay=0.3, ramp=0.4, jitter=0.15):
    """Pitch-ratio curve with delayed-onset vibrato and slight rate jitter."""
    t = tvec(n)
    r = rate * (1 + jitter * (lp(RNG.standard_normal(n), 2.0) * 3))
    ph = np.cumsum(r) / SR
    depth = np.clip((t - delay) / max(ramp, 1e-3), 0, 1) * depth_cents
    return 2 ** (depth * np.sin(2 * np.pi * ph) / 1200)


def drift(n, cents=4, speed=0.7):
    x = lp(RNG.standard_normal(n), speed)
    x = x / (np.std(x) + 1e-12)
    return 2 ** (cents * x / 1200)


# ----------------------------------------------------------------- filters
def _sos(order, fc, btype):
    fc = np.clip(fc, 5, SR / 2 * 0.95) if np.isscalar(fc) else [min(max(f, 5), SR / 2 * 0.95) for f in fc]
    return signal.butter(order, fc, btype=btype, fs=SR, output="sos")


def lp(x, fc, order=2):
    return signal.sosfilt(_sos(order, fc, "low"), x, axis=0)


def hp(x, fc, order=2):
    return signal.sosfilt(_sos(order, fc, "high"), x, axis=0)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(_sos(order, [lo, hi], "band"), x, axis=0)


def peak(x, fc, q=2.0, gain_db=6.0):
    """RBJ peaking EQ."""
    A = 10 ** (gain_db / 40)
    w0 = 2 * np.pi * fc / SR
    al = np.sin(w0) / (2 * q)
    b = [1 + al * A, -2 * np.cos(w0), 1 - al * A]
    a = [1 + al / A, -2 * np.cos(w0), 1 - al / A]
    return signal.lfilter(b, a, x, axis=0)


def reson(x, fc, q=10.0):
    """Constant-peak-gain resonator (RBJ bandpass)."""
    w0 = 2 * np.pi * fc / SR
    al = np.sin(w0) / (2 * q)
    b = [al, 0, -al]
    a = [1 + al, -2 * np.cos(w0), 1 - al]
    return signal.lfilter(b, a, x, axis=0)


def formant_bank(x, formants):
    """formants = [(freq, bandwidth, gain), ...]"""
    out = np.zeros_like(x)
    for f, bw, g in formants:
        out += g * reson(x, f, q=f / bw)
    return out


def sweep(x, fc_curve, btype="low", q=0.707, block=128):
    """Time-varying biquad filter (RBJ), coefficients updated per block."""
    n = len(x)
    y = np.zeros_like(x)
    zi = np.zeros(2) if x.ndim == 1 else np.zeros((2, x.shape[1]))
    for s in range(0, n, block):
        e = min(n, s + block)
        fc = float(np.clip(fc_curve[s], 20, SR * 0.45))
        w0 = 2 * np.pi * fc / SR
        al = np.sin(w0) / (2 * q)
        c = np.cos(w0)
        if btype == "low":
            b = [(1 - c) / 2, 1 - c, (1 - c) / 2]
        elif btype == "high":
            b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]
        else:  # band, peak gain = q
            b = [q * al, 0, -q * al]
        a = [1 + al, -2 * c, 1 - al]
        b = np.array(b) / a[0]
        a = np.array(a) / a[0]
        seg = x[s:e]
        if x.ndim == 1:
            y[s:e], zi = signal.lfilter(b, a, seg, zi=zi)
        else:
            for ch in range(x.shape[1]):
                y[s:e, ch], zi[:, ch] = signal.lfilter(b, a, seg[:, ch], zi=zi[:, ch])
    return y


# ----------------------------------------------------------------- nonlinear
def sat(x, drive=2.0):
    return np.tanh(drive * x) / np.tanh(drive)


def bitcrush(x, bits=6, hold=3):
    if hold > 1:
        idx = (np.arange(len(x)) // hold) * hold
        x = x[idx]
    q = 2 ** (bits - 1)
    return np.round(x * q) / q


# ----------------------------------------------------------------- synthesis primitives
def ks(f, dur, t60=2.0, bright=0.6, pick=0.3):
    """Karplus-Strong with a T60 target. Returns mono."""
    n = secs(dur)
    P = SR / f
    N = int(np.floor(P - 0.5))
    d = P - 0.5 - N
    c0, c1, c2 = 0.5 * (1 - d), 0.5, 0.5 * d
    # per-period loss so that amplitude reaches -60 dB after t60 seconds
    g = 10 ** (-3.0 * P / (SR * t60))
    exc = lp(RNG.standard_normal(N), 600 + 10000 * bright, order=1)
    k = max(1, int(N * pick))
    exc2 = exc.copy()
    exc2[k:] -= exc[:-k]
    exc2 -= exc2.mean()
    exc2 /= np.max(np.abs(exc2)) + 1e-9
    pad = N + 3
    y = np.zeros(n + pad)
    y[pad: pad + N] = exc2
    for s in range(pad + N, n + pad, N):
        e = min(n + pad, s + N)
        m = e - s
        y[s:e] = g * (c0 * y[s - N:s - N + m] + c1 * y[s - N - 1:s - N - 1 + m] + c2 * y[s - N - 2:s - N - 2 + m])
    return y[pad:]


def fm_bell(f, dur, ratio=3.5, index=4.0, tau=1.5, itau=0.4, amp=1.0):
    n = secs(dur)
    t = tvec(n)
    I = index * np.exp(-t / itau)
    mod = np.sin(2 * np.pi * f * ratio * t)
    car = np.sin(2 * np.pi * f * t + I * mod)
    return amp * car * exp_env(n, tau, 0.001)


def partials(f, dur, ratios, amps, taus, attack=0.002, detune_cents=0.0, phases=None):
    n = secs(dur)
    t = tvec(n)
    out = np.zeros(n)
    fd = f * 2 ** (detune_cents / 1200)
    for i, (r, a, ta) in enumerate(zip(ratios, amps, taus)):
        if fd * r > SR * 0.45:
            continue
        ph = RNG.random() * 2 * np.pi if phases is None else phases
        out += a * np.sin(2 * np.pi * fd * r * t + ph) * np.exp(-t / ta)
    k = secs(attack)
    if k > 1:
        out[:k] *= np.linspace(0, 1, k)
    return out


def membrane(f0, dur, drop=1.8, drop_tau=0.05, tau=0.4, modes=((1, 1), (1.59, .45), (2.14, .25), (2.65, .12)),
             noise_amt=0.3, noise_lp=1200):
    """Drum: pitch-dropping fundamental with inharmonic modes + filtered noise attack."""
    n = secs(dur)
    t = tvec(n)
    fcurve = f0 * (1 + (drop - 1) * np.exp(-t / drop_tau))
    out = np.zeros(n)
    for r, a in modes:
        ph = np.cumsum(fcurve * r) / SR
        out += a * np.sin(2 * np.pi * ph) * np.exp(-t / (tau / (r ** 0.7)))
    nz = lp(RNG.standard_normal(n), noise_lp) * np.exp(-t / 0.025) * noise_amt
    out += nz
    k = secs(0.0008)
    out[:k] *= np.linspace(0, 1, k)
    return out


def metal(f0, dur, ratios=(1, 1.47, 2.09, 2.56, 3.21, 4.07, 5.11, 6.33), tau=2.0, bright=1.0):
    n = secs(dur)
    t = tvec(n)
    out = np.zeros(n)
    for i, r in enumerate(ratios):
        fr = f0 * r * (1 + 0.002 * RNG.standard_normal())
        if fr > SR * 0.45:
            continue
        a = (0.8 ** i) * (1 + 0.3 * RNG.random()) * (bright if i > 3 else 1)
        beat = 1 + 0.15 * np.sin(2 * np.pi * (0.5 + RNG.random() * 2) * t)
        out += a * np.sin(2 * np.pi * fr * t + RNG.random() * 6.28) * np.exp(-t / (tau / (1 + 0.35 * i))) * beat
    return out


# ----------------------------------------------------------------- space
_IR_CACHE = {}


def make_ir(rt60=2.0, length=None, predelay=0.02, lowcut=150, hicut=7000, seed=7, early=True):
    key = (rt60, length, predelay, lowcut, hicut, seed)
    if key in _IR_CACHE:
        return _IR_CACHE[key]
    r = np.random.default_rng(seed)
    if length is None:
        length = min(rt60 * 1.2, 6.0)
    n = secs(length)
    t = tvec(n)
    irs = []
    for ch in range(2):
        nz = r.standard_normal(n)
        # three bands with different decay -> natural damping
        lo = lp(nz, 600) * 10 ** (-3 * t / (rt60 * 1.15))
        mid = bp(nz, 600, 3000) * 10 ** (-3 * t / rt60)
        hi = hp(nz, 3000) * 10 ** (-3 * t / (rt60 * 0.5))
        ir = lo + mid + 0.7 * hi
        ir = hp(lp(ir, hicut), lowcut)
        # soft onset
        k = secs(0.01)
        ir[:k] *= np.linspace(0, 1, k)
        if early:
            for _ in range(8):
                p = r.integers(secs(0.003), secs(0.06))
                ir[p] += r.choice([-1, 1]) * r.uniform(0.3, 0.8) * 8 * np.std(ir[:secs(0.1)])
        ir = np.concatenate([np.zeros(secs(predelay) + ch * secs(0.0007)), ir])
        irs.append(ir)
    m = max(len(i) for i in irs)
    irs = [np.pad(i, (0, m - len(i))) for i in irs]
    ir = np.stack(irs, axis=1)
    ir /= np.sqrt(np.sum(ir ** 2) / 2)
    _IR_CACHE[key] = ir
    return ir


def reverb(x, mix=0.25, rt60=2.0, predelay=0.02, lowcut=150, hicut=7000, seed=7, dry=1.0):
    """Returns stereo, length len(x) + len(ir)."""
    x = to_stereo(x)
    ir = make_ir(rt60, None, predelay, lowcut, hicut, seed)
    wl = signal.fftconvolve(x[:, 0], ir[:, 0]) + 0.25 * signal.fftconvolve(x[:, 1], ir[:, 0])
    wr = signal.fftconvolve(x[:, 1], ir[:, 1]) + 0.25 * signal.fftconvolve(x[:, 0], ir[:, 1])
    wet = np.stack([wl, wr], axis=1) * 0.8
    out = wet * mix
    out[: len(x)] += dry * x
    return out


def chorus(x, depth_ms=6, rate=0.3, mix=0.5):
    """Stereo chorus via modulated fractional delay (linear interpolation)."""
    x1 = x if x.ndim == 1 else x.mean(axis=1)
    n = len(x1)
    t = tvec(n)
    outs = []
    for ph in (0, np.pi / 2):
        d = (depth_ms / 2 * (1 + np.sin(2 * np.pi * rate * t + ph)) + 8) * SR / 1000
        idx = np.arange(n) - d
        i0 = np.floor(idx).astype(int)
        fr = idx - i0
        i0 = np.clip(i0, 0, n - 2)
        outs.append(x1[i0] * (1 - fr) + x1[i0 + 1] * fr)
    st = to_stereo(x) if x.ndim == 2 else np.stack([x1, x1], axis=1)
    return st * (1 - mix) + mix * np.stack(outs, axis=1)


def delay_echo(x, time_s, fb=0.35, mix=0.3, lp_fc=3000, n_taps=6):
    x = to_stereo(x)
    d = secs(time_s)
    out = np.zeros((len(x) + d * n_taps, 2))
    out[: len(x)] += x
    tap = x.copy()
    for i in range(1, n_taps + 1):
        tap = lp(tap, lp_fc) * fb if i > 1 else lp(tap, lp_fc) * mix
        ch = i % 2
        out[d * i: d * i + len(tap), ch] += tap[:, ch] * 1.3
        out[d * i: d * i + len(tap), 1 - ch] += tap[:, 1 - ch] * 0.5
    return out


# ----------------------------------------------------------------- dynamics / levels
def peak_of(x):
    return float(np.max(np.abs(x))) if len(x) else 0.0


def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)


def normalize(x, peak_db=-1.0):
    p = peak_of(x)
    return x * (db(peak_db) / p) if p > 0 else x


def limiter(x, thr_db=-1.0, window_ms=30.0, circular=False):
    """Look-ahead brickwall-ish limiter: min-hold then moving-average of gain
    (moving average of a min-filtered gain never exceeds the required gain)."""
    thr = db(thr_db)
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    w = max(3, int(window_ms * SR / 1000) | 1)
    mode = "wrap" if circular else "nearest"
    pk = maximum_filter1d(a, size=w, mode=mode)
    g = np.minimum(1.0, thr / np.maximum(pk, 1e-12))
    g = minimum_filter1d(g, size=w, mode=mode)
    g = uniform_filter1d(g, size=w, mode=mode)
    y = x * (g if x.ndim == 1 else g[:, None])
    return np.clip(y, -thr, thr)


def compress(x, thr_db=-18, ratio=3.0, att=0.005, rel=0.12, makeup_db=0.0):
    """Feed-forward RMS-ish compressor (envelope via one-pole filters)."""
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    # attack/release envelope follower approximated with two one-poles + max
    ca = np.exp(-1 / (att * SR))
    cr = np.exp(-1 / (rel * SR))
    ea = signal.lfilter([1 - ca], [1, -ca], a)
    er = signal.lfilter([1 - cr], [1, -cr], a)
    env = np.maximum(ea, er)
    lvl = 20 * np.log10(env + 1e-9)
    over = np.maximum(0, lvl - thr_db)
    gr = -over * (1 - 1 / ratio)
    g = db(gr + makeup_db)
    return x * (g if x.ndim == 1 else g[:, None])


def level_stem(x, target_rms_db=-20.0, peak_db=-1.0, circular=True, max_iter=4):
    """Bring a stem to target RMS while keeping peaks <= peak_db (limiter)."""
    y = x.copy()
    for _ in range(max_iter):
        y = y * db(target_rms_db - rms_db(y))
        y = limiter(y, peak_db - 0.1, circular=circular)
        if abs(rms_db(y) - target_rms_db) < 0.3:
            break
    return y


# ----------------------------------------------------------------- io
def write_wav(path, x):
    from scipy.io import wavfile
    x = np.nan_to_num(x)
    x = np.clip(x, -1.0, 1.0)
    pcm = np.round(x * 32767.0).astype(np.int16)
    wavfile.write(path, SR, pcm)
