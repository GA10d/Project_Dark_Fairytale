"""分析游戏内录下来的混音 WAV：每 0.5 秒的响度、频段能量（低/中/高），以及最大的瞬态在哪。
用法：python analyze_capture.py 录音.wav [节拍起点秒]"""
import sys
import numpy as np
from scipy.io import wavfile

path = sys.argv[1]
sr, x = wavfile.read(path)
x = x.astype(np.float64)
if x.ndim > 1:
    x = x.mean(axis=1)
peak = np.abs(x).max()
x /= 32768.0 if peak > 1.5 else 1.0
print(f"时长 {len(x)/sr:.2f}s  峰值 {20*np.log10(np.abs(x).max()+1e-9):.1f} dBFS")
win = int(sr * 0.5)
print(" 时间   RMS(dB)  低<250  中250-2k  高>2k")
for i in range(0, len(x) - win, win):
    seg = x[i:i + win]
    rms = 20 * np.log10(np.sqrt((seg ** 2).mean()) + 1e-9)
    f = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    fr = np.fft.rfftfreq(len(seg), 1 / sr)
    band = lambda a, b: 10 * np.log10((f[(fr >= a) & (fr < b)] ** 2).sum() + 1e-9)
    print(f"{i/sr:5.1f}  {rms:7.1f}  {band(20,250):6.1f}  {band(250,2000):7.1f}  {band(2000,16000):6.1f}")
# 瞬态：10ms 能量相对前 200ms 的跳升
hop = int(sr * 0.01)
e = np.array([np.sqrt((x[i:i + hop] ** 2).mean()) for i in range(0, len(x) - hop, hop)])
rise = e[20:] / (np.array([e[i - 20:i].mean() for i in range(20, len(e))]) + 1e-6)
top = np.argsort(rise)[-8:][::-1]
print("最强瞬态（秒，跳升倍数）：", ", ".join(f"{(t+20)*0.01:.2f}s×{rise[t]:.1f}" for t in sorted(top)))

# 可选：给出录音开始时的拍位置，检查最强瞬态落在拍上的程度
if len(sys.argv) > 2:
    b0 = float(sys.argv[2])
    beat = 60.0 / 90.0
    print("瞬态在拍网格上的位置（0 = 正好在拍上；±0.5 = 在两拍正中间）：")
    for t in sorted(top):
        sec = (t + 20) * 0.01
        b = b0 + sec / beat
        print(f"  {sec:6.2f}s  拍 {b:7.2f}  偏差 {b - round(b):+.2f} 拍  跳升×{rise[t]:.1f}")
