"""Synthesises every sound in the game. Usage: python make_audio.py <output dir>"""
import array, math, random, sys, wave
from pathlib import Path

SR = 32000
OUT = Path(sys.argv[1])
random.seed(4)


def save(name, s, gain=0.9):
    peak = max(1e-6, max(abs(v) for v in s))
    data = array.array("h", (int(max(-1, min(1, v / peak * gain)) * 32767) for v in s))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())


def tone(dur, f0, f1, decay, shape="sin", noise=0.0, lp=1.0, drive=1.0):
    out, ph, low = [], 0.0, 0.0
    n = int(dur * SR)
    for i in range(n):
        t = i / SR
        ph += (f1 + (f0 - f1) * math.exp(-t * 18)) / SR
        x = ph % 1
        v = {"sin": math.sin(2 * math.pi * ph), "sq": 1.0 if x < 0.5 else -1.0, "saw": 2 * x - 1}[shape]
        v = v * (1 - noise) + random.uniform(-1, 1) * noise
        low += (v - low) * lp
        out.append(math.tanh(low * drive) * math.exp(-t * decay) * min(1, i / 40) * min(1, (n - i) / 200))
    return out


def mix(*parts):
    n = max(int(o * SR) + len(s) for o, g, s in parts)
    out = [0.0] * n
    for o, g, s in parts:
        k = int(o * SR)
        for i, v in enumerate(s):
            out[k + i] += v * g
    return out


def crunch(dur, dens, lp):
    """Crispy batter: random clicks through a filter."""
    out, env, low = [], 0.0, 0.0
    for i in range(int(dur * SR)):
        if random.random() < dens * (1 - i / (dur * SR)):
            env = random.uniform(0.4, 1)
        env *= 0.985
        low += (random.uniform(-1, 1) * env - low) * lp
        out.append(low)
    return out


save("hit1", mix((0, 1, tone(.14, 420, 130, 28, noise=.35, lp=.5, drive=2)), (0, .7, crunch(.12, .01, .7))))
save("hit2", mix((0, 1.2, tone(.28, 300, 62, 13, noise=.25, lp=.4, drive=3)), (0, .8, crunch(.22, .012, .6))))
save("hit3", mix((0, 1.4, tone(.5, 260, 42, 7, noise=.2, lp=.35, drive=4)), (0, 1, crunch(.4, .014, .55)), (0, .4, tone(.3, 1400, 300, 14, "saw"))))
save("block", mix((0, 1, tone(.12, 900, 420, 35, "sq", noise=.3, lp=.3)), (0, .5, crunch(.08, .01, .8))), .6)
save("swing1", tone(.12, 700, 300, 22, noise=.95, lp=.12), .35)
save("swing2", tone(.2, 500, 200, 14, noise=.95, lp=.08), .5)
save("jump", tone(.16, 220, 520, 14, "sin"), .35)
save("land", tone(.12, 150, 60, 25, noise=.4, lp=.2), .4)
save("dash", tone(.22, 900, 200, 11, noise=.9, lp=.2), .5)
save("shot", mix((0, 1, tone(.35, 900, 180, 9, "saw", noise=.2, lp=.3)), (0, .5, tone(.3, 200, 400, 10))), .7)
save("splat", mix((0, 1, tone(.25, 240, 90, 14, noise=.6, lp=.15)), (.03, .5, crunch(.2, .006, .3))), .7)
save("wall", mix((0, 1.3, tone(.6, 180, 38, 6, noise=.3, lp=.3, drive=4)), (0, .5, tone(.5, 1900, 1750, 9, "sq", lp=.4))))
save("break", mix((0, 1.2, crunch(.9, .02, .8)), (0, 1, tone(.7, 1200, 90, 5, "saw", noise=.4, lp=.4))))
save("super", mix((0, .8, tone(1.0, 80, 900, 2, "saw", lp=.2)), (0, .5, tone(1.0, 160, 1200, 2.5, "sq", lp=.2)), (0, .6, tone(.5, 90, 40, 5, drive=3))))
save("burst", mix((0, 1.2, tone(.8, 700, 45, 5, noise=.5, lp=.4, drive=3)), (0, .7, crunch(.7, .02, .6))))
save("ko", mix((0, 1.5, tone(1.6, 200, 30, 2.6, noise=.15, lp=.3, drive=5)), (0, .8, crunch(1.1, .015, .5)), (.05, .4, tone(1.4, 660, 110, 2.5, "saw", lp=.3))))
save("select", mix((0, 1, tone(.07, 880, 880, 20, "sq", lp=.4))), .35)
save("confirm", mix((0, 1, tone(.1, 660, 660, 14, "sq", lp=.4)), (.07, 1, tone(.25, 990, 990, 10, "sq", lp=.4))), .45)
save("bell", mix(*[(0, g, tone(1.4, f, f, d)) for f, g, d in ((880, 1, 3), (1320, .6, 4), (2217, .4, 6), (3110, .25, 9))]), .6)
save("clear", mix(*[(i * .09, 1, tone(.4, f, f, 7, "sq", lp=.35)) for i, f in enumerate((523, 659, 784, 1047))]), .5)

# music: 8 bars, 144 bpm, minor pentatonic riff
beat = 60 / 144
total = int(32 * beat * SR)
song = [0.0] * total


def put(at, s, g):
    k = int(at * SR)
    for i, v in enumerate(s):
        song[(k + i) % total] += v * g  # wraps so tails cross the loop point


note = lambda n: 440 * 2 ** ((n - 69) / 12)
kick, snare = tone(.25, 220, 45, 14, drive=2), tone(.18, 300, 180, 20, noise=.75, lp=.5)
hat = tone(.05, 6000, 6000, 70, noise=1.0, lp=.95)
roots = [40, 40, 43, 45, 40, 40, 48, 47]
riff = [0, None, 12, 0, None, 10, None, 7]
lead = [[64, 67, 69, 71], [71, 69, 67, 64], [67, 71, 74, 71], [69, 72, 76, 74], [76, 74, 71, 69], [71, 74, 76, 79], [79, 76, 72, 67], [78, 75, 71, 66]]
rhythm = [0, 1.5, 2.5, 3]
for bar in range(8):
    b0 = bar * 4 * beat
    for q in range(4):
        put(b0 + q * beat, kick if q % 2 == 0 else snare, .9 if q % 2 == 0 else .6)
        for e in range(2):
            put(b0 + (q + e / 2) * beat, hat, .22 if e else .12)
    put(b0 + 2.5 * beat, kick, .6)
    for i, r in enumerate(riff):
        if r is not None:
            f = note(roots[bar] + r)
            put(b0 + i * beat / 2, tone(beat * .48, f, f, 5, "saw", lp=.16, drive=1.6), .5)
    for i, n in enumerate(lead[bar]):
        f = note(n)
        put(b0 + rhythm[i] * beat, tone(beat * .9, f, f, 4, "sq", lp=.2), .2)
save("music", song, .8)
