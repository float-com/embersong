"""Render the four original Embersong loops offline. No samples or MIDI inputs.

Python 3.11 + NumPy (tested with Blender 4.2's Python) and FFmpeg/libvorbis.
    python tools/audio_pipeline/generate_bgm.py --ffmpeg <path to ffmpeg.exe>
The seeds, score, synthesis parameters and Vorbis stream serials are fixed.
Use --out <directory> to compare a second render without touching game files.
"""
from argparse import ArgumentParser
from pathlib import Path
import subprocess

import numpy as np


RATE = 44100
TAU = 2 * np.pi
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def attack(t, rise):
    return 1 - np.exp(-t / rise)


def noise(rng, t, low, high):
    """Unit RMS air or scrape, two soft high/low cutoffs."""
    n = len(t)
    f = np.fft.rfftfreq(n, 1 / RATE)
    band = (1 - np.exp(-(f / low) ** 2)) / (1 + (f / high) ** 4)
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * band, n)
    return x / np.std(x)


class Score:
    def __init__(self, bpm, bars, seed):
        self.b = 60 / bpm
        self.bars = bars
        self.rng = np.random.default_rng(seed)
        self.mix = np.zeros((round(RATE * bars * 4 * self.b), 2))
        self.send = np.zeros(len(self.mix))

    def add(self, beat, x, level, pan, wet, jitter=.007):
        """Wrap each release around bar one, including early grace notes."""
        frame = round((beat * self.b + self.rng.uniform(-jitter, jitter)) * RATE) % len(self.mix)
        x *= level * self.rng.uniform(.94, 1.04)
        x[-256:] *= np.linspace(1, 0, 256)
        sides = np.sqrt([1 - pan, 1 + pan])
        cut = min(len(self.mix) - frame, len(x))
        self.mix[frame:frame + cut] += x[:cut, None] * sides
        self.send[frame:frame + cut] += wet * x[:cut]
        if cut < len(x):
            self.mix[:len(x) - cut] += x[cut:, None] * sides
            self.send[:len(x) - cut] += wet * x[cut:]

    def pluck(self, beat, note, level=1, pan=-.32, short=False, bend=0):
        """Two stiff strings. High partials decay early, finger pressure bends late."""
        f = hz(note)
        decay = (.22 if short else .66) * (220 / f) ** .24
        t = time(decay * 5)
        phase = TAU * f * (t + .00067 * attack(t, .022))
        phase += TAU * f * .057 * bend * np.maximum(0, t - .095) * attack(t, .21)
        point = .138 if short else .195
        x = np.zeros_like(t)
        for n in range(1, min(16, int(13500 / f))):
            partial = phase * n * np.sqrt(1 + .00014 * (n * n - 1))
            pair = np.sin(partial) + .38 * np.sin(1.0024 * partial)
            weight = np.sin(n * np.pi * point) / n ** 1.18
            x += weight * pair * np.exp(-t * (1 + n ** 1.5 * .15) / decay)
        x += .23 * noise(self.rng, t, 1800, 6200) * np.exp(-t * 166)
        self.add(beat, x * attack(t, .0017), .39 * level, pan, .42)

    def lead(self, beat, note, beats, level=1, bowed=False, scoop=.75, pan=.16):
        """Breath and bow pressure shape the sustain separately from the tone."""
        hold = beats * self.b
        t = time(hold + .25)
        f = hz(note)
        wobble = 5.38 + self.rng.uniform(-.48, .42)
        vibrato = (.011 if bowed else .006) * attack(t, .21) * np.sin(TAU * wobble * t)
        pitch = 1 + vibrato - .057 * scoop * np.exp(-t / .039)
        pitch -= .016 * np.clip((t - hold + .06) / .12, 0, 1)
        phase = TAU * f * np.cumsum(pitch) / RATE
        env = attack(t, .026 if bowed else .041) * np.exp(-np.maximum(t - hold, 0) / .045)
        env *= .82 + .18 * np.sin(np.pi * t / (hold + .2)) + .04 * np.sin(TAU * wobble * t)
        if bowed:
            x = np.zeros_like(t)
            for n in range(1, min(18, int(12000 / f))):
                body = 1 + 1.25 * np.exp(-((f * n - 1090) / 440) ** 2)
                x += body * np.sin(phase * n) / n ** 1.16
            x = np.tanh(x) + .056 * noise(self.rng, t, 480, 4200)
        else:
            air = noise(self.rng, t, 800, 4300)
            x = np.sin(phase + .15 * np.sin(2 * phase))
            x += (.24 + .19 * np.exp(-t * 14)) * np.sin(2 * phase) + .08 * np.sin(3 * phase)
            x += (.051 + .17 * np.exp(-t * 21)) * air
        self.add(beat, x * env, .35 * level, pan, .48)

    def line(self, start, phrase, level=1, bowed=False, transpose=0):
        for beat, note, length in phrase:
            self.lead(start + beat, note + transpose, length, level, bowed,
                      scoop=1.7 if length > 1.1 else .36)

    def bass(self, beat, note, beats, level=1, drive=.3):
        t = time(self.b * beats + .32)
        phase = TAU * hz(note) * (t + .0016 * attack(t, .023))
        x = np.sin(phase) + .31 * np.sin(2 * phase) + .21 * np.sin(phase * 3.003)
        x += drive * np.exp(-t * 6) * np.sin(4 * phase)
        env = attack(t, .012) * np.exp(-np.maximum(t - self.b * beats, 0) * 17)
        self.add(beat, np.tanh(x * (1 + drive)) * env, .47 * level, 0, .025, 0)

    def strings(self, beat, chord, beats, level):
        for note, pan in zip(chord, (-.52, .39, .62, -.34)):
            t = time(self.b * beats + 1.4)
            phase = TAU * hz(note) * t
            x = np.zeros_like(t)
            for detune in (.995, 1.001, 1.004):
                p = phase * detune + self.rng.uniform(0, TAU)
                x += np.sin(p) + .35 * np.sin(2 * p) + .19 * np.sin(3 * p)
            env = attack(t, .32) * np.exp(-np.maximum(t - self.b * beats, 0) / .28)
            self.add(beat, x * env, .069 * level, pan, .6)

    def metal(self, beat, note, level, pan, gong=False):
        decay = 1.12 if gong else .59
        t = time(decay * 5)
        phase = TAU * hz(note) * t
        x = np.zeros_like(t)
        for i, ratio in enumerate((1, 1.518, 2.015, 2.69, 3.76, 5.12, 6.31)):
            p = phase * ratio
            if gong:
                p += np.sin(phase * 1.473) * (2 + i) * np.exp(-t * 4)
            x += np.sin(p) * np.exp(-t * (1 + .42 * i) / decay) / (1 + .71 * i)
        self.add(beat, np.tanh(x) * attack(t, .004), .32 * level, pan, .69)

    def wood(self, beat, level, pan=.43, freq=780):
        t = time(.29)
        p = TAU * freq * t
        x = .9 * np.sin(p) + .56 * np.sin(1.71 * p) + .21 * np.sin(p * 3.23)
        x += .33 * noise(self.rng, t, 840, 4900) * np.exp(-t * 96)
        self.add(beat, x * attack(t, .0008) * np.exp(-t * 34), .29 * level, pan, .39)

    def drum(self, beat, level=1, f=59, pan=0, snare=False):
        """Taiko membrane, shell harmonics and stick transient."""
        sustain = .24 * (56 / f) ** .76
        t = time(6 * sustain)
        p = TAU * f * (t + .013 * attack(t, .014) + .009 * attack(t, .078))
        x = np.sin(p) + np.exp(-t * 8) * (.49 * np.sin(1.59 * p) + .21 * np.sin(2.28 * p))
        x += .18 * noise(self.rng, t, 180, 820) * np.exp(-t * 18)
        x += .38 * noise(self.rng, t, 1400, 6800) * np.exp(-t * 104)
        if snare:
            x += .63 * noise(self.rng, t, 950, 8500) * np.exp(-t * 7)
        self.add(beat, x * np.exp(-t / sustain) * attack(t, .0012), .68 * level, pan, .19, .003)

    def brush(self, beat, level, pan=.39, length=.031):
        t = time(6 * length)
        x = noise(self.rng, t, 5200, 10000) * attack(t, .0016) * np.exp(-t / length)
        self.add(beat, x, level * .127, pan, .24)

    def wind(self, beat, beats, level, pan):
        t = time(self.b * beats)
        x = noise(self.rng, t, 110, 440) + .25 * noise(self.rng, t, 900, 3900)
        self.add(beat, x * np.sin(np.pi * t / t[-1]) ** 2, level * .121, pan, .56)

    def render(self, filename, ffmpeg, rms):
        # Convolve the reverb send on a circle so reflections cross the loop.
        n = len(self.mix)
        send = np.fft.rfft(self.send)
        f = np.fft.rfftfreq(n, 1 / RATE)
        eq = (1 - np.exp(-(f / 29) ** 4)) / (1 + (f / 14600) ** 6)
        for side in (0, 1):
            t = time(2.9)
            impulse = noise(self.rng, t, 210, 4900) * attack(t, .065) * np.exp(-t / .42)
            impulse *= .52 / np.linalg.norm(impulse)
            for delay, amp in ((.041, .32), (.076, .27), (.156, .19), (self.b * .75, .32)):
                impulse[round(RATE * (delay + .012 * side))] += amp
            channel = np.fft.rfft(self.mix[:, side]) + send * np.fft.rfft(impulse, n)
            self.mix[:, side] = np.fft.irfft(channel * eq, n)
        gain = rms / np.sqrt(np.mean(self.mix ** 2))
        pcm = (.59 * np.tanh(self.mix * gain / .59)).astype("<f4")
        subprocess.run([ffmpeg, "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE),
                        "-ac", "2", "-i", "pipe:0", "-map_metadata", "-1", "-bitexact",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", "4", str(filename)],
                       input=pcm.tobytes(), check=True)
        print(f"{filename.name}: {n / RATE:.2f}s, {filename.stat().st_size:,} bytes", flush=True)


def title():
    """Lantern riddle. Flute in A yu, answered by plucked strings and bells."""
    s = Score(80, 16, 4572)
    harmony = [(45, 52, 57, 60, 64), (43, 50, 55, 57, 62),
               (38, 45, 53, 57, 62), (45, 52, 55, 60, 64),
               (41, 48, 53, 57, 60), (43, 50, 55, 60, 62),
               (40, 47, 52, 57, 62), (45, 52, 57, 60, 64)]
    for bar in range(16):
        at = bar * 4
        chord = harmony[bar % 8]
        s.strings(at - .35, chord[:4], 3.8, .42 if bar < 8 else .52)
        arpeggio = [(0, 0), (.5, 2), (.75, 3), (1.5, 4), (2.5, 1), (3.25, 3)]
        if bar % 2:
            arpeggio = [(0, 1), (.5, 3), (1, 2), (1.75, 4), (2, 3), (3, 0)]
        for step, k in arpeggio:
            s.pluck(at + step, chord[k], .77 if step == 0 else .54)
        if bar not in (3, 7, 15):
            s.wood(at + 1, .35)
            s.wood(at + 2.75, .24, .56, 1020)
        if bar >= 8:
            s.drum(at, .22, 92)
            s.pluck(at + 2.5, chord[2] + 12, .44, .43, True)
        if bar % 4 == 3:
            for i, note in enumerate([76, 74, 72, 69, 67]):
                s.pluck(at + 2.25 + i * .26, note, .64 - i * .055, .46, True)
            s.metal(at + 3.75, 81 if bar < 15 else 76, .59, -.42)
    s.metal(.125, 76, .71, .48)
    s.line(0, [(.68, 67, .17), (.89, 69, 1.3), (2.5, 72, .33), (2.94, 76, .76),
               (4.05, 74, 1.4), (5.75, 69, .37), (6.43, 67, .67),
               (8, 64, .36), (8.5, 69, .95), (9.75, 67, .31), (10.25, 62, .71),
               (11.6, 64, 1.85)], .83)
    s.line(16, [(.92, 69, .68), (1.75, 72, .21), (2, 74, .68), (3, 76, .61),
                (4.25, 79, .54), (4.94, 76, .38), (5.59, 74, 1.24),
                (7.75, 72, .44), (8.5, 69, .95), (10, 67, .22), (10.28, 69, .54),
                (11.65, 64, .32), (12, 60, 1.36)], .84)
    s.line(32, [(0, 76, .34), (.5, 72, .63), (1.5, 69, .31), (1.96, 72, 1.2),
                (4.2, 74, .76), (5.35, 67, .44), (6, 69, 1.33),
                (8.5, 62, .42), (9.06, 64, .7), (10.24, 67, .3), (10.75, 69, 2.5)], .86)
    s.line(48, [(0, 72, 1.66), (2.5, 69, .6), (3.25, 76, .47),
                (4.08, 74, .63), (5, 72, .3), (5.5, 67, 1.1), (7.68, 69, .22),
                (8.04, 67, .85), (9.25, 64, .46), (10.22, 62, .41),
                (11, 60, .52), (11.77, 57, 1.96)], .76)
    return s


def wuwang():
    """Ash path. A syncopated bass figure with a low xiao call across the bar."""
    s = Score(112, 24, 16951)
    for bar in range(24):
        at = bar * 4
        note = (38, 38, 36, 33, 34, 36, 31, 33)[bar % 8]
        s.strings(at - .16, (note + 12, note + 19, 60), 3.66, .44)
        for step, length in ((0, .48), (.75, .36), (1.5, .67), (2.75, .39), (3.5, .27)):
            s.bass(at + step, note + (12 if step == 2.75 else 0), length, .68, .51)
        for step in ((0, 1.5, 2.75) if bar % 2 == 0 else (0, .75, 2, 3.5)):
            s.drum(at + step, .8 if step == 0 else .62, 53)
        s.drum(at + 1, .48, 155, -.11, True)
        s.drum(at + 3, .56, 168, -.09, True)
        for k in range(8):
            s.brush(at + k / 2, .78 if k % 2 else .41)
        if bar % 4 == 3:
            for k, pitch in enumerate((146, 121, 92, 122, 69)):
                s.drum(at + 2.5 + k * .25, .39 + .07 * k, pitch, .37 - .14 * k)
        if bar % 8 == 0:
            s.metal(at, 62, .74, -.45)
            s.wind(at - 2.8, 4, .55, .4)
        motif = (62, 65, 69, 72, 67, 65) if bar % 2 == 0 else (60, 62, 67, 69, 65, 62)
        for step, pitch in zip((0, .75, 1.5, 2.25, 2.75, 3.5), motif):
            s.pluck(at + step, pitch - (12 if bar < 8 or bar > 15 else 0),
                    .78 if step in (0, 1.5) else .54, -.33, True)
        if bar >= 16:
            s.wood(at + .75, .48, .49, 611)
            s.wood(at + 3.25, .34, .53, 777)
    call = [(1.5, 57, .27), (2, 62, 1.21), (3.5, 65, .31), (4.25, 62, .83),
            (5.5, 60, .43), (6, 57, 1.38), (8, 55, .44), (8.75, 60, 1.18),
            (10.25, 62, .44), (11, 60, .57), (12, 57, 2.22)]
    answer = [(.32, 65, .72), (1.5, 69, .43), (2.25, 72, .57), (3.18, 69, 1.52),
              (5.5, 65, .38), (6, 67, .95), (7.75, 62, 1.51), (10, 60, .39),
              (10.75, 62, .72), (12, 57, .48), (12.75, 60, .44), (13.5, 62, 1.52)]
    s.line(0, call)
    s.line(16, answer)
    s.line(32, [(1, 50, 2.34), (4, 53, 1.08), (5.75, 57, 1.53),
                (9, 60, .5), (9.75, 55, 1.68), (12.25, 57, 2.4)], .92, True)
    s.line(48, call, .9)
    s.line(64, call, .84, transpose=12)
    s.line(80, answer, .96)
    return s


def shadow(blood):
    """The same bent four-note challenge, compressed against a war-drum roll."""
    s = Score(160 if blood else 128, 24, 21804 if blood else 21803)
    for bar in range(24):
        at = bar * 4
        note = (38, 38, 34, 33, 38, 36, 31, 33)[bar % 8]
        s.strings(at - .25, (note + 12, note + 19, 62), 3.8, .84)
        for step in (0, 1.5, 2.5):
            s.bass(at + step, note, .93 if step == 0 else .62,
                   1.03 if blood else .67, .73 if blood else .37)
        if blood:
            s.bass(at + .97, note + 12, .27, .78, .84)
            s.bass(at + 3.5, note + 12, .42, .7, .84)
        for step, force in ((0, 1.3), (.75, .59), (1.5, 1), (2.5, 1.02), (3, .79)):
            s.drum(at + step, force, 51 if force > .8 else 87)
        for k in range(8):
            if k % 2 or blood:
                s.drum(at + k / 2, .44 + .22 * (k % 3 == 0),
                       (124, 97, 106, 82)[k % 4], -.49 if k % 2 else .42)
            s.brush(at + k / 2, .82 if k % 2 else .44, .46)
            if blood:
                s.drum(at + k / 2 + .25, .42 if k % 2 else .28, 145, .36)
                s.brush(at + k / 2 + .25, .49, -.4)
        if bar % 4 == 3:
            for k in range(6):
                s.drum(at + 2.5 + k * .25, .56 + .09 * k, 166 - 18 * k, -.52 + .19 * k)
        if bar % 4 == 0:
            s.metal(at, 45, 1.48, .28, True)
            s.wind(at - 3, 4.25, 1.23, -.48)
        if bar % 2 == 1 or blood:
            s.metal(at + 1.5, 78, .63, -.47)
            s.wood(at + 3.5, .55, .5, 918)
        for step, pitch in zip((0, .75, 1.5, 2.5, 3.5), (50, 57, 62, 60, 57)):
            s.pluck(at + step, pitch, .88, -.4, False, -.85 if step == 2.5 else 0)
        if blood:
            for step, pitch in zip((.5, 1.25, 2, 2.75, 3.25), (69, 74, 77, 74, 72)):
                s.pluck(at + step, pitch, .91, .43, True)
    challenge = [(0, 62, .52), (.75, 69, .49), (1.5, 68, .69), (2.5, 65, 1.08),
                 (4, 62, .37), (4.5, 65, .47), (5.5, 69, 1.64), (7.25, 67, .43),
                 (8, 65, 1.22), (9.75, 62, .51), (10.5, 60, 1.04),
                 (12, 61, 1.07), (13.5, 57, 1.63)]
    echo = [(0, 50, 1.36), (1.5, 57, .52), (2.5, 62, 1.25),
            (4.5, 60, .58), (5.5, 55, 1.47), (8, 53, .54), (8.75, 55, .47),
            (9.5, 57, 1.34), (11.5, 61, .68), (12.5, 62, 2.68)]
    for part in range(3):
        start = part * 32
        s.line(start, challenge, 1.52, True, -12 if part == 1 else 0)
        s.line(start + 16, echo, 1.43, True, 12 if part == 2 else 0)
        if blood:
            s.line(start, [(1.5, 74, .49), (2.5, 77, .8), (4, 81, 1.18),
                           (7.5, 79, .6), (9, 77, 1.47), (12.5, 73, 2.52)], .85)
            s.line(start + 16, [(2.5, 69, 1.22), (5.5, 72, 1.24),
                                (8, 74, 1.69), (11.5, 73, .66), (12.5, 74, 2.36)], .91)
    return s


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--out", type=Path, default=OUT)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    title().render(args.out / "bgm_title_hub.ogg", args.ffmpeg, .092)
    wuwang().render(args.out / "bgm_wuwang.ogg", args.ffmpeg, .104)
    shadow(False).render(args.out / "bgm_boss_p1.ogg", args.ffmpeg, .112)
    shadow(True).render(args.out / "bgm_boss_p2.ogg", args.ffmpeg, .126)


if __name__ == "__main__":
    main()

