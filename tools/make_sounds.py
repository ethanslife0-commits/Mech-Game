"""Makes the game's sound effects from scratch (no recordings, nothing copied).

    python tools/make_sounds.py          # all sounds -> assets/audio/sfx/*.wav
    python tools/make_sounds.py rain     # only sounds whose name contains "rain"

Each sound is a small recipe built from sine waves, noise and envelopes.
These are placeholders: drop a real recording in with the same file name and
nothing in the game's code has to change.
"""
import math
import os
import random
import struct
import sys
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")
TAU = math.pi * 2


# ------------------------------------------------------------------ basics
def silence(sec):
    return [0.0] * int(sec * RATE)


def n(sec):
    return int(sec * RATE)


def noise(sec, seed=None):
    r = random.Random(seed)
    return [r.uniform(-1, 1) for _ in range(n(sec))]


def tone(freq, sec, wave_type="sine", freq_end=None, phase=0.0):
    """A tone. freq_end slides the pitch (exponentially) over the length."""
    out = []
    count = n(sec)
    ph = phase
    for i in range(count):
        t = i / max(1, count - 1)
        f = freq if freq_end is None else freq * (freq_end / freq) ** t
        ph += TAU * f / RATE
        if wave_type == "sine":
            v = math.sin(ph)
        elif wave_type == "square":
            v = 1.0 if math.sin(ph) >= 0 else -1.0
        elif wave_type == "saw":
            v = ((ph / TAU) % 1.0) * 2 - 1
        elif wave_type == "tri":
            x = (ph / TAU) % 1.0
            v = 4 * x - 1 if x < 0.5 else 3 - 4 * x
        else:
            raise ValueError(wave_type)
        out.append(v)
    return out


def env(sig, attack=0.005, decay=None, hold=0.0, curve=3.0):
    """Attack, hold, then an exponential-ish fade to zero by the end."""
    count = len(sig)
    a = max(1, n(attack))
    h = n(hold)
    d = count - a - h if decay is None else n(decay)
    out = []
    for i, v in enumerate(sig):
        if i < a:
            g = i / a
        elif i < a + h:
            g = 1.0
        else:
            t = (i - a - h) / max(1, d)
            g = max(0.0, 1.0 - t) ** curve
        out.append(v * g)
    return out


def fade(sig, fin=0.01, fout=0.01):
    count = len(sig)
    a, b = n(fin), n(fout)
    out = list(sig)
    for i in range(min(a, count)):
        out[i] *= i / a
    for i in range(min(b, count)):
        out[count - 1 - i] *= i / b
    return out


def lowpass(sig, cutoff):
    """One-pole low-pass. cutoff can be a number or a function of t (0..1)."""
    out = []
    y = 0.0
    count = len(sig)
    for i, x in enumerate(sig):
        c = cutoff(i / max(1, count - 1)) if callable(cutoff) else cutoff
        a = 1 - math.exp(-TAU * c / RATE)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(sig, cutoff):
    low = lowpass(sig, cutoff)
    return [x - l for x, l in zip(sig, low)]


def bandpass(sig, lo, hi):
    return lowpass(highpass(sig, lo), hi)


def gain(sig, g):
    return [v * g for v in sig]


def mix(*parts):
    """mix((signal, start_seconds, gain), ...) -> one signal long enough for all."""
    length = max(n(start) + len(s) for s, start, _ in parts)
    out = [0.0] * length
    for s, start, g in parts:
        o = n(start)
        for i, v in enumerate(s):
            out[o + i] += v * g
    return out


def cat(*sigs):
    out = []
    for s in sigs:
        out.extend(s)
    return out


def room(sig, amount=0.25, size=1.0):
    """A small, cheap echo so things don't sound like they're in a vacuum."""
    delays = [int(RATE * d * size) for d in (0.023, 0.031, 0.041, 0.053)]
    out = list(sig) + [0.0] * int(RATE * 0.35 * size)
    for d in delays:
        buf = [0.0] * len(out)
        for i in range(d, len(out)):
            buf[i] = out[i - d] * 0.5 + buf[i - d] * 0.45
        out = [o + b * amount / len(delays) * 2 for o, b in zip(out, buf)]
    return out


def thud(freq=70, sec=0.25, drop=0.5):
    """A soft low hit (things landing)."""
    body = env(tone(freq, sec, "sine", freq * drop), 0.002, curve=2.5)
    click = env(lowpass(noise(0.03), 2500), 0.001, curve=4)
    return mix((body, 0, 1.0), (click, 0, 0.5))


def clank(freq=900, sec=0.4, seed=1):
    """Metal: a few out-of-tune partials that ring and die."""
    r = random.Random(seed)
    parts = []
    for ratio, g in ((1.0, 1.0), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2)):
        f = freq * ratio * r.uniform(0.98, 1.02)
        parts.append((env(tone(f, sec), 0.001, curve=3 + ratio * 0.6), 0, g))
    hit = env(highpass(noise(0.02, seed), 2000), 0.0005, curve=3)
    parts.append((hit, 0, 0.6))
    return mix(*parts)


def rustle(sec, seed=0, lo=1500, hi=7000, grains=40):
    """Plastic or paper: lots of tiny crackles."""
    r = random.Random(seed)
    out = [0.0] * n(sec)
    for _ in range(grains):
        g = env(bandpass(noise(r.uniform(0.006, 0.03), r.random()), lo, hi), 0.001, curve=2)
        o = r.randint(0, max(0, len(out) - len(g)))
        amp = r.uniform(0.3, 1.0)
        for i, v in enumerate(g):
            out[o + i] += v * amp
    return env(out, 0.01, curve=1.5)


def normalize(sig, peak=0.85):
    m = max(1e-6, max(abs(v) for v in sig))
    return [v * peak / m for v in sig]


def save(name, sig, peak=0.85):
    sig = normalize(sig, peak)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in sig))
    print("  ", name, "%.2fs" % (len(sig) / RATE))


def loop_seam(sig, overlap=0.4):
    """Crossfade the end into the start so a loop has no click."""
    o = n(overlap)
    body = sig[:len(sig) - o]
    tail = sig[len(sig) - o:]
    for i in range(o):
        t = i / o
        body[i] = body[i] * t + tail[i] * (1 - t)
    return body


# ------------------------------------------------------------------ recipes
def ui_tap():
    return env(tone(1250, 0.06, "sine", 900), 0.001, curve=3)


def ui_back():
    return env(tone(700, 0.08, "sine", 480), 0.001, curve=3)


def ui_open():
    return mix((env(tone(600, 0.08, "tri"), 0.002), 0, 0.6), (env(tone(900, 0.1, "tri"), 0.002), 0.05, 0.6))


def toast():
    return room(mix((env(tone(1046, 0.25), 0.003, curve=4), 0, 0.6),
                    (env(tone(1568, 0.35), 0.003, curve=4), 0.07, 0.5)), 0.2)


def got_item():
    notes = [784, 988, 1175, 1568]
    parts = [(env(tone(f, 0.3, "tri"), 0.003, curve=3), i * 0.07, 0.5) for i, f in enumerate(notes)]
    return room(mix(*parts), 0.3)


def blip():
    return env(tone(560, 0.035, "square"), 0.001, curve=2)


def step(seed):
    r = random.Random(seed)
    scuff = env(bandpass(noise(0.07, seed), 200, r.uniform(1800, 2600)), 0.003, curve=3)
    knock = env(tone(r.uniform(90, 120), 0.05, "sine", 60), 0.001, curve=3)
    return mix((scuff, 0, 0.8), (knock, 0, 0.6))


def cane_tap():
    return mix((clank(1900, 0.12, 7), 0, 0.25), (thud(150, 0.06), 0, 0.8))


def trash_pickup():
    return mix((rustle(0.45, 3, 800, 6000, 55), 0, 1.0), (thud(110, 0.12), 0.02, 0.4))


def trash_drop():
    lid = clank(320, 0.6, 11)
    return room(mix((thud(55, 0.4, 0.6), 0, 1.0), (rustle(0.3, 4, 600, 5000, 30), 0, 0.6), (lid, 0.04, 0.45)), 0.35)


def tire_pickup():
    squeak = env(tone(380, 0.12, "saw", 300), 0.01, curve=2)
    return mix((thud(80, 0.2, 0.7), 0, 1.0), (lowpass(squeak, 1200), 0.02, 0.25))


def tire_drop():
    return room(mix((thud(60, 0.35, 0.55), 0, 1.0), (thud(75, 0.25, 0.6), 0.13, 0.6), (thud(70, 0.2, 0.6), 0.22, 0.35)), 0.3)


def sweep():
    s = noise(0.35, 5)
    s = lowpass(highpass(s, 600), lambda t: 1500 + 4000 * math.sin(t * math.pi))
    return env(s, 0.06, curve=1.5)


def dig():
    parts = [(clank(r, 0.25, i), i * 0.07, 0.35) for i, r in enumerate((1400, 1050, 1700))]
    parts.append((rustle(0.35, 9, 300, 3000, 25), 0, 0.8))
    parts.append((thud(95, 0.15), 0.12, 0.5))
    return room(mix(*parts), 0.25)


def wrench_clink():
    return room(mix((clank(1300, 0.35, 21), 0, 0.6), (clank(1720, 0.3, 22), 0.05, 0.35)), 0.2)


def ratchet():
    clicks = []
    for i in range(9):
        c = env(highpass(noise(0.012, 40 + i), 1500), 0.0005, curve=3)
        clicks.append((c, i * 0.045, 1.0 if i % 3 else 0.6))
    return room(mix(*clicks), 0.15)


def creeper_roll():
    r = random.Random(3)
    rumble = lowpass(noise(0.8, 30), lambda t: 300 + 300 * math.sin(t * math.pi))
    rattle = [v * (0.4 + 0.6 * abs(math.sin(i / RATE * TAU * 13))) for i, v in enumerate(bandpass(noise(0.8, 31), 500, 2500))]
    return fade(mix((rumble, 0, 1.0), (rattle, 0, 0.12)), 0.08, 0.2)


def sign_letter():
    """A big metal letter falls, bangs, clatters."""
    return room(mix((clank(260, 1.0, 50), 0.0, 0.9), (clank(410, 0.5, 51), 0.18, 0.45),
                    (clank(330, 0.4, 52), 0.31, 0.25), (thud(70, 0.3), 0, 0.6)), 0.4, 1.3)


def phone_buzz():
    one = [v * 0.6 + w * 0.4 for v, w in zip(tone(170, 0.45, "square"), lowpass(noise(0.45, 60), 600))]
    one = lowpass(fade(one, 0.02, 0.04), 900)
    return cat(one, silence(0.18), one)


def phone_ring():
    """A friendly two-note ringtone (one cycle; the game loops it)."""
    def note(f, d):
        return env(mix((tone(f, d, "tri"), 0, 0.7), (tone(f * 2, d), 0, 0.25)), 0.004, curve=1.6)
    phrase = cat(note(988, 0.14), note(1319, 0.14), note(988, 0.14), note(1319, 0.22))
    return cat(phrase, silence(0.15), phrase, silence(0.9))


def phone_answer():
    return cat(env(tone(880, 0.07, "tri"), 0.002), env(tone(1320, 0.1, "tri"), 0.002))


def phone_hangup():
    click = env(highpass(noise(0.015, 70), 1200), 0.0005, curve=3)
    beep = fade(tone(480, 0.18, "tri"), 0.01, 0.02)
    return mix((click, 0, 1.0), (beep, 0.12, 0.25), (beep, 0.4, 0.25))


def car_arrive():
    """Engine rolling in with bass music thumping from inside, then the brakes."""
    sec = 2.6
    count = n(sec)
    eng = []
    ph = 0.0
    for i in range(count):
        t = i / count
        f = 38 + 14 * (1 - t) ** 2
        ph += TAU * f / RATE
        eng.append(math.sin(ph) * 0.6 + (((ph / TAU) % 1.0) * 2 - 1) * 0.4)
    eng = lowpass(eng, 500)
    beat = [0.0] * count
    for b in range(int(sec / 0.42)):
        k = thud(52, 0.3, 0.6)
        o = n(b * 0.42)
        for j, v in enumerate(k):
            if o + j < count:
                beat[o + j] += v
        bass = env(tone(55 if (b // 2) % 2 == 0 else 65, 0.38, "saw"), 0.01, curve=1.5)
        bass = lowpass(bass, 220)
        o2 = n(b * 0.42 + 0.21)
        for j, v in enumerate(bass):
            if o2 + j < count:
                beat[o2 + j] += v * 0.5
    swell = [min(1.0, i / count * 1.6) for i in range(count)]
    beat = [v * s for v, s in zip(beat, swell)]
    squeal = env(bandpass(tone(2300, 0.35, "saw", 1900), 1500, 4000), 0.05, curve=1.5)
    return fade(mix((eng, 0, 0.7), (beat, 0, 0.9), (squeal, sec - 0.45, 0.12)), 0.6, 0.1)


def car_bump():
    return room(mix((thud(48, 0.35, 0.6), 0, 1.0), (clank(520, 0.25, 80), 0.01, 0.15)), 0.3)


def car_door():
    return room(mix((thud(85, 0.25, 0.6), 0, 1.0), (clank(700, 0.18, 90), 0.0, 0.25),
                    (env(highpass(noise(0.02, 91), 2000), 0.0005), 0, 0.5)), 0.25)


def check_slap():
    slap = env(bandpass(noise(0.08, 100), 600, 5000), 0.0005, curve=4)
    return room(mix((slap, 0, 1.0), (thud(120, 0.1), 0, 0.7), (rustle(0.15, 101, 1500, 7000, 12), 0.02, 0.3)), 0.2)


def paper():
    return rustle(0.4, 110, 1500, 8000, 45)


def hang_frame():
    tap = mix((clank(2100, 0.1, 120), 0, 0.4), (thud(200, 0.05), 0, 0.6))
    return room(mix((tap, 0, 1.0), (tap, 0.16, 0.8), (rustle(0.2, 121, 1200, 6000, 15), 0.3, 0.4)), 0.2)


def hug():
    return env(lowpass(noise(0.5, 130), lambda t: 900 + 1500 * math.sin(t * math.pi)), 0.12, curve=1.6)


def cleanup_done():
    notes = [523, 659, 784, 1046, 784, 1046]
    times = [0, 0.1, 0.2, 0.3, 0.5, 0.6]
    parts = [(env(tone(f, 0.45, "tri"), 0.004, curve=2.5), t, 0.5) for f, t in zip(notes, times)]
    parts += [(env(tone(f / 2, 0.8, "sine"), 0.01, curve=2), 0.5, 0.35) for f in (523, 659)]
    return room(mix(*parts), 0.35)


def whoosh():
    s = noise(0.7, 140)
    s = bandpass(s, 300, 4000)
    s = lowpass(s, lambda t: 400 + 3500 * math.sin(t * math.pi) ** 2)
    return env(s, 0.3, curve=1.5)


def chapter_sting():
    """A warm chord swell for chapter titles."""
    chord = [196, 247, 294, 392]
    parts = [(env(lowpass(tone(f, 2.2, "saw"), 1400), 0.5, curve=1.8), 0, 0.3) for f in chord]
    parts.append((env(tone(98, 2.2), 0.4, curve=1.8), 0, 0.5))
    return room(mix(*parts), 0.35, 1.5)


def flashback_drain():
    """A low, sad tone that sinks as the old shop fades."""
    a = env(tone(220, 3.0, "sine", 165), 0.6, curve=1.4)
    b = env(tone(277, 3.0, "sine", 208), 0.6, curve=1.4)
    c = env(lowpass(noise(3.0, 150), 400), 1.0, curve=1.2)
    return room(mix((a, 0, 0.5), (b, 0, 0.35), (c, 0, 0.3)), 0.4, 1.6)


# ---- loops (the game loops these)
def rain_loop():
    sec = 6.4
    hiss = bandpass(noise(sec, 200), 900, 7000)
    hiss = [v * (0.75 + 0.25 * math.sin(i / RATE * TAU * 0.3)) for i, v in enumerate(hiss)]
    drops = [0.0] * n(sec)
    r = random.Random(201)
    for _ in range(int(sec * 60)):
        d = env(bandpass(noise(0.01, r.random()), 2000, 9000), 0.0005, curve=3)
        o = r.randint(0, len(drops) - len(d))
        a = r.uniform(0.1, 0.6)
        for i, v in enumerate(d):
            drops[o + i] += v * a
    rumble = lowpass(noise(sec, 202), 180)
    return loop_seam(mix((hiss, 0, 0.6), (drops, 0, 0.5), (rumble, 0, 0.5)))


def shop_hum():
    """Fluorescent buzz and a faint room tone for inside the garage."""
    sec = 5.0
    hum = mix((tone(120, sec), 0, 0.4), (tone(240, sec), 0, 0.15), (tone(360, sec), 0, 0.06))
    air = lowpass(noise(sec, 210), 350)
    return loop_seam(mix((hum, 0, 0.3), (air, 0, 0.7)))


def street_loop():
    """Distant traffic and a little wind."""
    sec = 8.0
    base = lowpass(noise(sec, 220), lambda t: 250 + 120 * math.sin(t * TAU * 2))
    cars = [0.0] * n(sec)
    for k, (start, dur) in enumerate(((0.8, 2.6), (4.2, 3.0))):
        c = lowpass(noise(dur, 230 + k), 700)
        c = [v * math.sin(i / len(c) * math.pi) ** 2 for i, v in enumerate(c)]
        o = n(start)
        for i, v in enumerate(c):
            cars[o + i] += v
    return loop_seam(mix((base, 0, 0.8), (cars, 0, 0.7)))


def apartment_loop():
    """Quiet room: fridge hum and rain on the window."""
    sec = 6.0
    fridge = lowpass(mix((tone(58, sec), 0, 0.4), (tone(116, sec), 0, 0.2)), 300)
    rain = bandpass(noise(sec, 240), 1500, 5000)
    return loop_seam(mix((fridge, 0, 0.6), (rain, 0, 0.25)))


def car_music_loop():
    """The bass coming out of Rob's car (4 beats, loops)."""
    beat = 0.42
    out = [0.0] * n(beat * 4)
    for b in range(4):
        k = thud(52, 0.3, 0.6)
        o = n(b * beat)
        for j, v in enumerate(k):
            if o + j < len(out):
                out[o + j] += v
        bass = lowpass(env(tone((55, 55, 65, 49)[b], beat * 0.9, "saw"), 0.01, curve=1.5), 220)
        o2 = n(b * beat + beat / 2)
        for j, v in enumerate(bass):
            out[(o2 + j) % len(out)] += v * 0.5
    return out


# ---- Scenes 8-22
def cash():
    """Register ding plus a coin jingle."""
    ding = env(mix((tone(1760, 0.5), 0, 0.6), (tone(2637, 0.4), 0, 0.3)), 0.002, curve=3)
    coins = mix(*[(clank(2400 + i * 310, 0.18, 300 + i), i * 0.045, 0.25) for i in range(4)])
    return room(mix((coins, 0, 1.0), (ding, 0.12, 0.7)), 0.2)


def alarm():
    """Two-tone alarm (one cycle; loop it)."""
    a = fade(tone(880, 0.32, "square"), 0.005, 0.005)
    b = fade(tone(660, 0.32, "square"), 0.005, 0.005)
    return lowpass(cat(a, b), 3500)


def alert():
    """The sting when a guard notices you."""
    return room(mix((env(tone(1200, 0.25, "saw", 1500), 0.002, curve=2), 0, 0.5),
                    (env(tone(600, 0.3, "square", 750), 0.002, curve=2), 0, 0.3)), 0.3)


def hide():
    return mix((rustle(0.35, 400, 400, 3000, 30), 0, 1.0), (thud(90, 0.12), 0.05, 0.4))


def bolt_drop():
    return room(mix((clank(1500, 0.6, 410), 0, 0.8), (clank(1900, 0.3, 411), 0.16, 0.4),
                    (clank(1700, 0.2, 412), 0.27, 0.25)), 0.4, 1.4)


def dog_bark():
    def woof(seed):
        f = 380 + seed * 20
        body = env(lowpass(tone(f, 0.16, "saw", f * 0.7), 1400), 0.005, curve=1.8)
        return mix((body, 0, 1.0), (env(bandpass(noise(0.12, seed), 400, 2500), 0.003, curve=2), 0, 0.4))
    return room(lowpass(mix((woof(1), 0, 1.0), (woof(2), 0.24, 0.8)), 2200), 0.5, 2.0)


def garage_door():
    """A roll-up door going up: rattling chain, motor hum, thunk at the top."""
    sec = 2.6
    hum = lowpass(tone(95, sec, "saw"), 400)
    rattle = [v * (0.5 + 0.5 * abs(math.sin(i / RATE * TAU * 9))) for i, v in enumerate(bandpass(noise(sec, 420), 700, 3500))]
    return fade(mix((hum, 0, 0.4), (rattle, 0, 0.35), (thud(70, 0.35), sec - 0.1, 0.9),
                    (clank(600, 0.4, 421), sec - 0.08, 0.3)), 0.2, 0.05)


def lift_up():
    sec = 2.2
    whine = lowpass(tone(140, sec, "saw", 210), 900)
    return fade(mix((whine, 0, 0.5), (lowpass(noise(sec, 430), 600), 0, 0.3), (thud(60, 0.3), sec - 0.05, 0.6)), 0.15, 0.05)


def lights_on():
    """Fluorescent tubes flickering on."""
    parts = []
    for i, t in enumerate((0, 0.12, 0.2, 0.45)):
        parts.append((clank(3000, 0.05, 440 + i), t, 0.3))
        parts.append((tone(120, 0.08), t, 0.3))
    parts.append((fade(mix((tone(120, 1.0), 0, 0.3), (tone(240, 1.0), 0, 0.12)), 0.05, 0.5), 0.5, 1.0))
    return room(mix(*parts), 0.25)


def car_start():
    crank = cat(*[env(lowpass(noise(0.11, 450 + i), 500), 0.01, curve=1.5) for i in range(4)])
    sec = 1.4
    idle = []
    ph = 0.0
    for i in range(n(sec)):
        f = 30 + 25 * math.exp(-i / n(0.3))
        ph += TAU * f / RATE
        idle.append(math.sin(ph) * 0.6 + (((ph / TAU) % 1.0) * 2 - 1) * 0.4)
    idle = fade(lowpass(idle, 450), 0.02, 0.3)
    return mix((crank, 0, 0.8), (idle, 0.42, 1.0))


def peel_out():
    sec = 1.8
    rev = []
    ph = 0.0
    for i in range(n(sec)):
        t = i / n(sec)
        f = 40 + 80 * min(1.0, t * 2.5)
        ph += TAU * f / RATE
        rev.append(math.sin(ph) * 0.5 + (((ph / TAU) % 1.0) * 2 - 1) * 0.5)
    rev = lowpass(rev, 900)
    squeal = env(bandpass(tone(2100, 1.2, "saw", 1700), 1200, 4500), 0.05, curve=1.2)
    return fade(mix((rev, 0, 0.8), (squeal, 0.1, 0.25)), 0.02, 0.4)


def police_pass():
    """A cruiser rolling slowly past: engine swell and a short siren chirp."""
    sec = 3.5
    eng = lowpass(tone(42, sec, "saw"), 350)
    eng = [v * math.sin(i / len(eng) * math.pi) ** 2 for i, v in enumerate(eng)]
    chirp = env(tone(700, 0.35, "square", 1300), 0.01, curve=1.5)
    return mix((eng, 0, 1.0), (lowpass(chirp, 2500), 1.4, 0.18))


def paper_rip():
    return env(bandpass(noise(0.45, 460), 800, 6000), 0.01, curve=0.8)


def socket_click():
    return mix((clank(2600, 0.08, 470), 0, 0.5), (env(highpass(noise(0.01, 471), 3000), 0.0005), 0, 0.6))


def pour():
    sec = 1.2
    s = bandpass(noise(sec, 480), 300, 2200)
    s = [v * (0.6 + 0.4 * math.sin(i / RATE * TAU * 7)) for i, v in enumerate(s)]
    return fade(s, 0.1, 0.2)


def air_hiss():
    return env(highpass(noise(0.6, 490), 2500), 0.02, curve=1.3)


def success():
    return room(mix((env(tone(784, 0.2, "tri"), 0.003), 0, 0.6), (env(tone(1175, 0.35, "tri"), 0.003), 0.09, 0.6)), 0.2)


def fail():
    return mix((env(tone(300, 0.25, "square", 220), 0.003, curve=1.5), 0, 0.35),)


def heartbeat():
    beat = cat(thud(55, 0.15, 0.7), silence(0.12), gain(thud(50, 0.15, 0.7), 0.7), silence(0.45))
    return lowpass(beat, 300)


def night_loop():
    """Crickets and far-off traffic."""
    sec = 6.0
    crick = [0.0] * n(sec)
    r = random.Random(500)
    for k in range(int(sec * 3)):
        o = n(r.uniform(0, sec - 0.2))
        f = r.choice((4200, 4600, 5000))
        for j in range(5):
            c = env(tone(f, 0.018), 0.002, curve=2)
            oo = o + n(j * 0.028)
            for i, v in enumerate(c):
                if oo + i < len(crick):
                    crick[oo + i] += v * 0.3
    far = lowpass(noise(sec, 501), 220)
    return loop_seam(mix((crick, 0, 0.5), (far, 0, 0.8)))


def luckys_loop():
    """Old jukebox soul from inside, people talking outside."""
    sec = 6.72
    beat = 0.56
    out = [0.0] * n(sec)
    chords = [(196, 247, 294), (165, 208, 247), (175, 220, 262), (196, 247, 294)]
    for b in range(int(sec / beat)):
        ch = chords[(b // 3) % 4]
        for f in ch:
            s = env(lowpass(tone(f, beat * 0.95, "tri"), 900), 0.02, curve=1.5)
            o = n(b * beat)
            for i, v in enumerate(s):
                if o + i < len(out):
                    out[o + i] += v * 0.2
        k = thud(60, 0.2, 0.7)
        o = n(b * beat)
        for i, v in enumerate(k):
            if o + i < len(out):
                out[o + i] += v * (0.5 if b % 2 == 0 else 0.25)
    music = lowpass(out, 1200)
    chatter = bandpass(noise(sec, 510), 300, 1500)
    chatter = [v * (0.5 + 0.5 * abs(math.sin(i / RATE * TAU * 1.7)) * abs(math.sin(i / RATE * TAU * 0.6)))
               for i, v in enumerate(chatter)]
    return loop_seam(mix((music, 0, 0.8), (chatter, 0, 0.25)))


def tv_loop():
    """A small TV in another room: muffled voice-like babble."""
    sec = 5.0
    babble = []
    r = random.Random(520)
    ph = 0.0
    f = 180.0
    for i in range(n(sec)):
        if i % n(0.12) == 0:
            f = r.uniform(150, 260)
        ph += TAU * f / RATE
        babble.append(math.sin(ph) * (0.5 + 0.5 * math.sin(i / RATE * TAU * 4)))
    return loop_seam(lowpass(mix((babble, 0, 0.6), (bandpass(noise(sec, 521), 400, 2000), 0, 0.2)), 1100))


def radio_loop():
    """A guard's radio: static and a far-away voice."""
    sec = 4.0
    static = bandpass(noise(sec, 530), 800, 3500)
    v = []
    ph = 0.0
    for i in range(n(sec)):
        ph += TAU * (210 + 40 * math.sin(i / RATE * TAU * 3)) / RATE
        v.append(math.sin(ph) * max(0.0, math.sin(i / RATE * TAU * 0.7)))
    return loop_seam(mix((static, 0, 0.25), (bandpass(v, 300, 2500), 0, 0.5)))


def crack():
    """Plastic clip snapping: a sharp click and a short splintery crackle."""
    snap = env(highpass(noise(0.05, 520), 1800), 0.001, curve=2.5)
    splinter = env(bandpass(noise(0.18, 521), 1200, 5000), 0.002, curve=2.0)
    return room(mix((snap, 0, 1.0), (splinter, 0.02, 0.5), (env(tone(2400, 0.04, "square"), 0.001, curve=3), 0, 0.2)), 0.15)


def zap():
    """A spark off a wrong wire: buzzy crackle with a quick pitch drop."""
    buzz = env(tone(140, 0.22, "saw", 90), 0.002, curve=1.6)
    crackle = env(highpass(noise(0.2, 530), 3000), 0.001, curve=1.4)
    crackle = [v if (i // 180) % 3 else v * 0.2 for i, v in enumerate(crackle)]
    return mix((buzz, 0, 0.5), (crackle, 0, 0.6))


def splash():
    """Oil spilling over: a wet slop and a few drips."""
    slop = env(lowpass(noise(0.35, 540), 900), 0.01, curve=1.6)
    drips = [env(tone(900 + k * 230, 0.06, "sine", 500), 0.002, curve=2) for k in range(3)]
    return room(mix((slop, 0, 0.9), (drips[0], 0.25, 0.3), (drips[1], 0.38, 0.25), (drips[2], 0.5, 0.2)), 0.2)


SOUNDS = {
    "ui_tap": ui_tap, "ui_back": ui_back, "ui_open": ui_open, "toast": toast, "got_item": got_item,
    "blip": blip, "step_1": lambda: step(1), "step_2": lambda: step(2), "step_3": lambda: step(3),
    "cane_tap": cane_tap,
    "trash_pickup": trash_pickup, "trash_drop": trash_drop, "tire_pickup": tire_pickup, "tire_drop": tire_drop,
    "sweep": sweep, "dig": dig, "cleanup_done": cleanup_done,
    "wrench_clink": wrench_clink, "ratchet": ratchet, "creeper_roll": creeper_roll, "sign_letter": sign_letter,
    "phone_buzz": phone_buzz, "phone_ring": phone_ring, "phone_answer": phone_answer, "phone_hangup": phone_hangup,
    "car_arrive": car_arrive, "car_bump": car_bump, "car_door": car_door,
    "check_slap": check_slap, "paper": paper, "hang_frame": hang_frame, "hug": hug,
    "whoosh": whoosh, "chapter_sting": chapter_sting, "flashback_drain": flashback_drain,
    "loop_rain": rain_loop, "loop_shop": shop_hum, "loop_street": street_loop, "loop_apartment": apartment_loop,
    "loop_car_music": car_music_loop,
    "cash": cash, "alarm": alarm, "alert": alert, "hide": hide, "bolt_drop": bolt_drop, "dog_bark": dog_bark,
    "garage_door": garage_door, "lift_up": lift_up, "lights_on": lights_on, "car_start": car_start,
    "peel_out": peel_out, "police_pass": police_pass, "paper_rip": paper_rip, "socket_click": socket_click,
    "crack": crack, "zap": zap, "splash": splash,
    "pour": pour, "air_hiss": air_hiss, "success": success, "fail": fail, "heartbeat": heartbeat,
    "loop_night": night_loop, "loop_luckys": luckys_loop, "loop_tv": tv_loop, "loop_radio": radio_loop,
}

if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for name, fn in SOUNDS.items():
        if only in name:
            save(name, fn(), 0.6 if name.startswith("loop_") else 0.85)
