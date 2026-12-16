"""Offline synthesis of the whole demo soundtrack + SFX.

    python tools/audio/make_audio.py            (from Game/godot)

Writes assets/audio/music/*.wav, assets/audio/sfx/*.wav, assets/audio/manifest.json
and prints a verification table. Deterministic (fixed seeds). numpy + scipy only.
"""
import json
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import dsp  # noqa: E402
import music  # noqa: E402
import sfx  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "audio"))
MUSIC_DIR = os.path.join(ROOT, "music")
SFX_DIR = os.path.join(ROOT, "sfx")
SR = dsp.SR
PEAK_MAX = dsp.db(-1.0)


def _loop_job(i):
    name, fn, role, hero = music.LOOPS[i]
    t = time.time()
    y = fn()
    dsp.write_wav(os.path.join(MUSIC_DIR, name + ".wav"), y)
    return name, time.time() - t


def _stinger_job(i):
    name, fn = music.STINGERS[i]
    t = time.time()
    y = fn()
    dsp.write_wav(os.path.join(MUSIC_DIR, name + ".wav"), y)
    return name, time.time() - t


def _sfx_job(i):
    name = sfx.SFX[i]
    t = time.time()
    y = sfx.render_sfx(name, 5000 + i)
    dsp.write_wav(os.path.join(SFX_DIR, name + ".wav"), y)
    return name, time.time() - t


def read(path):
    sr, x = wavfile.read(path)
    assert sr == SR, (path, sr)
    return x.astype(np.float64) / 32767.0, x


def previews():
    stems = {}
    for name, *_ in music.LOOPS:
        stems[name], _ = read(os.path.join(MUSIC_DIR, name + ".wav"))
    full = sum(stems.values()) * dsp.db(-9)
    full = dsp.limiter(full, -1.0, circular=True)
    dsp.write_wav(os.path.join(MUSIC_DIR, "_preview_full_mix.wav"), full)
    calm = (stems["m_lullaby"] + stems["m_pad"]) * dsp.db(-2)
    calm = dsp.limiter(calm, -1.0, circular=True)
    dsp.write_wav(os.path.join(MUSIC_DIR, "_preview_calm_mix.wav"), calm)
    return full


def chord_check(full):
    """Per-bar chroma of the full mix vs. the written chord (diagnostic)."""
    mono = full.mean(axis=1)
    names = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
    rows = []
    hits = 0
    for bar in range(16):
        seg = mono[bar * music.BAR_N:(bar + 1) * music.BAR_N]
        spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
        f = np.fft.rfftfreq(len(seg), 1 / SR)
        m = (f > 60) & (f < 2000)
        midi = 69 + 12 * np.log2(f[m] / 440)
        pc = np.round(midi).astype(int) % 12
        chroma = np.bincount(pc, weights=spec[m] ** 2, minlength=12)
        top = list(np.argsort(chroma)[::-1][:3])
        ch = music.PROG[bar]
        ok = sum(1 for p in top if p in music.CH[ch])
        hits += ok
        rows.append(f"bar{bar + 1:2d} {ch:6s} top3={','.join(names[p] for p in top):12s} in-chord {ok}/3")
    return rows, hits / 48


def verify():
    rows = []
    allok = True
    hdr = f"{'file':34s} {'ch':>2s} {'samples':>9s} {'sec':>6s} {'peak dB':>7s} {'rms dB':>7s} {'seam':>14s}  ok"
    rows.append(hdr)
    rows.append("-" * len(hdr))
    loop_names = {n for n, *_ in music.LOOPS}
    files = [(MUSIC_DIR, n) for n, *_ in music.LOOPS] + [(MUSIC_DIR, n) for n, _ in music.STINGERS] + \
            [(MUSIC_DIR, "_preview_full_mix"), (MUSIC_DIR, "_preview_calm_mix")] + [(SFX_DIR, n) for n in sfx.SFX]
    total_bytes = 0
    for d, n in files:
        p = os.path.join(d, n + ".wav")
        total_bytes += os.path.getsize(p)
        x, raw = read(p)
        ch = 1 if x.ndim == 1 else x.shape[1]
        pk = np.max(np.abs(x))
        pk_db = 20 * np.log10(pk + 1e-12)
        rms = dsp.rms_db(x)
        ok = bool(np.isfinite(x).all()) and pk <= PEAK_MAX + 1e-4 and raw.dtype == np.int16
        seam = ""
        is_loop = n in loop_names or n.startswith("_preview") or n in sfx.SFX_LOOPS
        if n in loop_names or n.startswith("_preview"):
            ok &= len(x) == music.L
        if is_loop:
            xx = x if x.ndim == 2 else x[:, None]
            jump = np.max(np.abs(xx[0] - xx[-1]))
            typ = np.percentile(np.abs(np.diff(xx, axis=0)), 99.9)
            # spectral: HF energy across the seam vs. the same window at the other bar lines
            hpx = dsp.hp(np.concatenate([xx[-4096:], xx, xx[:4096]]), 8000)[4096:-4096]
            w = 512

            def hfe(pos):
                idx = np.arange(pos - w // 2, pos + w // 2) % len(hpx)
                return float(np.sum(hpx[idx] ** 2))
            if n in sfx.SFX_LOOPS:
                ref = [hfe(int(k)) for k in np.linspace(0, len(x), 9)[1:-1]]
            else:
                ref = [hfe(b * music.BAR_N) for b in range(1, 16)]
            ratio = hfe(0) / (max(ref) + 1e-12)
            seam = f"{jump / (typ + 1e-12):4.2f}x/{ratio:4.2f}"
            ok &= jump <= typ and ratio < 2.0
        allok &= ok
        rows.append(f"{n:34s} {ch:2d} {len(x):9d} {len(x) / SR:6.2f} {pk_db:7.2f} {rms:7.2f} {seam:>14s}  "
                    f"{'PASS' if ok else 'FAIL'}")
    rows.append(f"total size: {total_bytes / 1e6:.1f} MB   files: {len(files)}")
    return rows, allok


def manifest():
    m = {
        "bpm": music.BPM, "beats_per_bar": 4, "bars": music.BARS, "loop_samples": music.L,
        "sample_rate": SR, "key": "D minor", "progression": music.PROG,
        "loops": {}, "stingers": [n for n, _ in music.STINGERS], "sfx": list(sfx.SFX),
        "sfx_loops": sorted(sfx.SFX_LOOPS),
        "files": {"music_dir": "res://assets/audio/music/", "sfx_dir": "res://assets/audio/sfx/"},
    }
    for name, _, role, hero in music.LOOPS:
        e = {"role": role if hero is None else "hero"}
        if hero:
            e["hero"] = hero
        m["loops"][name] = e
    with open(os.path.join(ROOT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(m, f, indent=2, ensure_ascii=False)


def main():
    t0 = time.time()
    os.makedirs(MUSIC_DIR, exist_ok=True)
    os.makedirs(SFX_DIR, exist_ok=True)
    workers = min(12, os.cpu_count() or 4)
    with ProcessPoolExecutor(workers) as ex:
        futs = [ex.submit(_loop_job, i) for i in range(len(music.LOOPS))]
        futs += [ex.submit(_stinger_job, i) for i in range(len(music.STINGERS))]
        futs += [ex.submit(_sfx_job, i) for i in range(len(sfx.SFX))]
        for f in futs:
            name, dt = f.result()
            print(f"  rendered {name:22s} {dt:5.1f}s", flush=True)
    full = previews()
    manifest()
    rows, ok = verify()
    print("\n".join(rows))
    crow, frac = chord_check(full)
    print("\nchord check (full mix chroma top-3 vs written chord):")
    print("\n".join(crow))
    print(f"chord-tone share of top-3 pitch classes: {frac * 100:.0f}%")
    print(f"\nALL CHECKS {'PASSED' if ok else 'FAILED'}   ({time.time() - t0:.0f}s wall)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
