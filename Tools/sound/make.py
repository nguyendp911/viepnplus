"""Makes the short sounds in App/Sounds.

The cat and the dog are cut from recordings that their authors gave to the public domain (CC0):
  cat  5-214759  "Cat meowing x5" by peridactyloptrix   freesound.org/s/214759
  dog  2-114587  "Buddy Bark.wav" by InDaHouse20        freesound.org/s/114587
  dog  5-9032    small dog, see the ESC-50 LICENSE file  freesound.org/s/9032
as clipped by github.com/karolpiczak/ESC-50 (folder audio). Everything else is drawn in code below.

    python3 Tools/sound/make.py <folder with the ESC-50 clips> App/Sounds
"""
import sys
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, resample_poly, sosfilt

SR = 32000
clips, out = Path(sys.argv[1]), Path(sys.argv[2])
dice = np.random.default_rng(8)


def band(x, low=None, high=None, order=2):
    if low and high:
        sos = butter(order, [low, high], "band", fs=SR, output="sos")
    elif low:
        sos = butter(order, low, "high", fs=SR, output="sos")
    else:
        sos = butter(order, high, "low", fs=SR, output="sos")
    return sosfilt(sos, x)


def clock(seconds):
    return np.arange(int(seconds * SR)) / SR


def fade(x, start=0.004, end=0.03):
    a, b = max(1, int(start * SR)), max(1, int(end * SR))
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def save(name, x, peak, tail=0.03):
    """Peak in dB below full scale. A page must be quieter than a bark."""
    x = fade(np.asarray(x, float), end=tail)
    x -= x.mean()
    x = x / np.abs(x).max() * 10 ** (peak / 20)
    wavfile.write(out / f"{name}.wav", SR, np.round(x * 32767).astype(np.int16))


def cut(clip, start, end, pitch=1.0):
    """A higher pitch makes a smaller animal: the piece is simply played faster."""
    rate, x = wavfile.read(clips / clip)
    x = x[int(start * rate):int(end * rate)] / 32768
    top = int(round(SR / pitch / 100))
    return band(resample_poly(x, top, rate // 100), 170)


def lay(length, *pieces):
    x = np.zeros(int(length * SR))
    for at, piece in pieces:
        i = int(at * SR)
        piece = piece[:len(x) - i]
        x[i:i + len(piece)] += piece
    return x


def paper(seconds, crackle, turn):
    """A sheet lifts, swings over and lands: airy noise that brightens, crinkles, then a soft slap."""
    t = clock(seconds)
    u = t / seconds
    noise = dice.standard_normal(len(t))
    lift = band(noise, 900, 3800) * np.exp(-((u - turn) / 0.20) ** 2)
    air = band(noise, 3500, 9500) * np.exp(-((u - turn - 0.10) / 0.15) ** 2) * 0.75
    crinkle = np.zeros(len(t))
    for _ in range(crackle):
        i = int(np.clip(dice.normal(turn, 0.17), 0.02, 0.9) * len(t))
        n = min(len(t) - i, int(dice.uniform(0.001, 0.005) * SR))
        crinkle[i:i + n] += dice.standard_normal(n) * np.linspace(1, 0, n) * dice.uniform(0.3, 1.4)
    slap = band(dice.standard_normal(len(t)), 180, 1500) * np.exp(-np.maximum(0, u - 0.80) * 42) * (u > 0.80)
    return lift + air + band(crinkle, 1500, 9000) * 0.8 + slap * 0.55


def string(frequency, seconds, force=1.0, bright=0.5):
    """Karplus-Strong, the same đàn tranh voice as App/FilmMusic.swift."""
    size = int(SR / frequency)
    bend = SR / frequency - size
    line = dice.uniform(-1, 1, size)
    for _ in range(2):
        line[1:] = (line[1:] + line[:-1]) / 2
    x, at = np.zeros(int(seconds * SR)), 0
    for n in range(len(x)):
        after = 0 if at + 1 == size else at + 1
        x[n] = line[at]
        line[at] = (line[at] * (1 - bend * bright) + line[after] * (1 + bend * bright)) / 2 * 0.9965
        at = after
    return x * force


def room(x):
    y = x.copy()
    for delay, amount in ((0.031, 0.22), (0.047, 0.17), (0.083, 0.11)):
        d = int(delay * SR)
        y[d:] += x[:-d] * amount
    return y


# The calendar.
for i, (long, crackle, turn) in enumerate(((0.34, 26, 0.42), (0.30, 20, 0.38), (0.38, 32, 0.45))):
    save(f"page{i}", paper(long, crackle, turn), -15)
save("done", room(lay(1.15, (0, string(784, 1.1, 0.8)), (0.09, string(1175, 1.0, 0.9)), (0.18, string(1568, 0.95, 0.7)))), -11, 0.25)
save("welcome", room(lay(2.6, *[(0.085 * i, string(392 * 2 ** (n / 12), 2.0, 0.45 + 0.06 * i)) for i, n in enumerate((0, 2, 4, 7, 9, 12, 14, 16))])), -9, 0.7)

# The camera.
t = clock(0.20)
sweep = np.sin(2 * np.pi * np.cumsum(330 + 520 * np.minimum(1, t / 0.07)) / SR)
save("pop", sweep * np.exp(-t * 26) * np.minimum(1, t / 0.006), -13)
t = clock(0.16)
click = lambda at: band(dice.standard_normal(len(t)), 1400, 7000) * np.exp(-np.maximum(0, t - at) * 330) * (t >= at)
save("shutter", click(0) + 0.8 * click(0.062) + 0.2 * np.sin(2 * np.pi * 240 * t) * np.exp(-t * 60), -13)

# Mướp.
save("cat0", cut("5-214759-A-5.wav", 0.0, 0.80, 1.10), -7, 0.08)
save("cat1", cut("5-214759-A-5.wav", 4.17, 4.95, 1.14), -7, 0.08)
save("cat2", cut("5-214759-B-5.wav", 2.38, 3.20, 1.10), -7, 0.08)
t = clock(1.9)
rate = 25 + 2.2 * np.sin(2 * np.pi * 0.62 * t)
beat = np.cumsum(rate) / SR
pulse = np.exp(-(beat % 1) * 7.5)
breath = 0.55 + 0.45 * np.sin(2 * np.pi * 0.62 * t - 0.8)
purr = band(dice.standard_normal(len(t)), 90, 620) * pulse + 0.35 * band(dice.standard_normal(len(t)), 600, 2200) * pulse
save("purr", purr * breath, -12, 0.35)

# Bắp.
bark = lambda a, b, p=1.0: fade(cut("2-114587-A-0.wav", a, b, p), 0.003, 0.03)
yip = lambda a, b, p=1.0: fade(cut("5-9032-A-0.wav", a, b, p), 0.003, 0.03)
save("dog0", lay(0.24, (0, bark(0.62, 0.82))), -8, 0.05)
save("dog1", lay(0.50, (0, bark(0.32, 0.50)), (0.25, bark(0.94, 1.14))), -8, 0.05)
save("dog2", lay(0.46, (0, yip(0.78, 0.94, 0.94)), (0.22, yip(1.13, 1.30, 0.94))), -9, 0.05)

# Bông. Rabbits hardly speak: a small nasal squeak, and a thump of the hind foot.
def squeak(seconds, low, high):
    t = clock(seconds)
    u = t / seconds
    pitch = low + (high - low) * np.sin(np.pi * np.minimum(1, u * 1.15)) + 9 * np.sin(2 * np.pi * 31 * t)
    phase = 2 * np.pi * np.cumsum(pitch) / SR
    voice = sum(np.sin(k * phase) * a for k, a in ((1, 1), (2, 0.62), (3, 0.34), (4, 0.20), (5, 0.08)))
    breath = band(dice.standard_normal(len(t)), 1800, 5200) * 0.10
    return (voice + breath) * np.sin(np.pi * u) ** 0.7


def thump(seconds=0.20):
    t = clock(seconds)
    tone = np.sin(2 * np.pi * np.cumsum(72 + 95 * np.exp(-t * 38)) / SR) * np.exp(-t * 24)
    return tone + 0.45 * band(dice.standard_normal(len(t)), 250, 1300) * np.exp(-t * 95)


save("rabbit0", lay(0.32, (0, squeak(0.12, 620, 900)), (0.16, squeak(0.14, 700, 1040))), -13)
save("rabbit1", squeak(0.20, 560, 980), -13)
save("thump", lay(0.42, (0, thump()), (0.19, thump())), -8)

# A biscuit for everybody.
crunch = []
for at in (0.02, 0.27, 0.50, 0.75):
    n = int(0.11 * SR)
    grain = np.zeros(n)
    for _ in range(26):
        i = int(dice.uniform(0, 0.8) * n)
        m = min(n - i, int(dice.uniform(0.001, 0.004) * SR))
        grain[i:i + m] += dice.standard_normal(m) * dice.uniform(0.3, 1)
    crunch.append((at, band(grain, 500, 4200) * np.sin(np.pi * np.arange(n) / n) ** 0.5))
save("munch", lay(0.95, *crunch), -14)
