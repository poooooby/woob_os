"""Builds assets/sfx/*.ogg from the originals in tools/sfx (kept out of git: they are other people's files).

    python tools/build_sfx.py          needs numpy, and ffmpeg on the path

Each one has the silence at its start and end cut (a menu's sound has to come with the press) and is brought to one
loudness: its loudest 50 ms, the measure that matches how loud a short sound seems. The game's own menu sounds are
about -19 to -14 dB by it.
"""
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "sfx")
OUT = os.path.join(HERE, "..", "assets", "sfx")
RATE = 44100

# the shipped name, the original, the loudest 50 ms in dB
SOUNDS = [
    ("confirm", "confirm.wav", -17),
    ("success", "confirm.ogg", -17),
    ("switch", "switch.ogg", -18),
    ("click", "click_1.wav", -18),
    ("pad_open", "ui_menu_open.ogg", -17),
    ("pad_close", "ui_menu_close.ogg", -17),
    ("cursor_move", "cursor_move.ogg", -23),
    ("maximize", "maximize.ogg", -18),
    ("minimize", "minimize.ogg", -18),
    ("scroll", "scroll.ogg", -30),
    ("scratch", "scratch.ogg", -20),
    ("keypress", "keypress.ogg", -19),
    ("cancel", "cancel.ogg", -18),
    ("toggle_on", "toggle_on.ogg", -18),
    ("purchase", "ui_purchase.ogg", -16),
    ("deny", "ui_deny.wav", -17),
    ("outbid", "outbid.wav", -16),
    ("page_turn", "page_turn.wav", -19),
    ("notification", "notification_1.mp3", -16),
    ("notification_bad", "notification_bad.mp3", -16),
    ("pc_log_on", "pc_log_on.wav", -16),
    ("pc_log_off", "pc_log_off.wav", -16),
    ("pick_up", "pick_up.wav", -18),
    ("put_down", "put_down.wav", -18),
]
PEAK = -2.0      # no sample louder than this
# a tick that starts at full volume, all treble, is harsh however quiet: eased in over `ease` ms, its treble taken off
# from `low` Hz up, no louder than `peak` dB (cursor_move plays most of all)
SOFT = {
    "cursor_move": dict(ease=3, low=1800, peak=-16.0),
}
START, END = -34.0, -48.0     # under these, against the sound's own peak, is silence


def run(args, data=None):
    p = subprocess.run(args, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode:
        sys.exit(p.stderr.decode("utf-8", "replace"))
    return p.stdout


def read(path):
    raw = run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"])
    return np.frombuffer(raw, dtype="<f4").reshape(-1, 2).astype(np.float64)


def db(v):
    return 20 * np.log10(max(v, 1e-9))


def loudest(a):
    w = int(RATE * 0.05)
    p = np.concatenate([np.mean(a * a, axis=1), np.zeros(w)])
    c = np.concatenate([[0], np.cumsum(p)])
    return db(np.sqrt(np.max(c[w:] - c[:-w]) / w))


def trim(a):
    level = np.max(np.abs(a), axis=1)
    top = np.max(level)
    start = np.nonzero(level > top * 10 ** (START / 20))[0][0]
    end = np.nonzero(level > top * 10 ** (END / 20))[0][-1]
    first, last = max(0, start - int(RATE * 0.001)), min(len(a), end + int(RATE * 0.02))
    a = a[first:last].copy()
    n = int(RATE * 0.001)
    a[:n] *= np.linspace(0, 1, n)[:, None]
    n = min(len(a), int(RATE * 0.015))
    a[-n:] *= np.linspace(1, 0, n)[:, None]
    return a, first / RATE


def soften(a, ease, low):
    # (6 dB an octave twice over, in the frequencies: no ringing before the tick)
    pad = np.zeros((int(RATE * 0.02), 2))
    a = np.concatenate([pad[:int(RATE * 0.002)], a, pad])
    f = np.fft.rfftfreq(len(a), 1 / RATE)
    a = np.fft.irfft(np.fft.rfft(a, axis=0) / (1 + 1j * f / low)[:, None] ** 2, len(a), axis=0)
    n = int(RATE * ease / 1000)
    first = int(RATE * 0.002)
    a[:first] = 0
    a[first:first + n] *= (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n)))[:, None]
    return a


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for name, original, target in SOUNDS:
        a, cut = trim(read(os.path.join(SRC, original)))
        soft = SOFT.get(name)
        if soft:
            a = trim(soften(a, soft["ease"], soft["low"]))[0]
        gain = min(target - loudest(a), (soft["peak"] if soft else PEAK) - db(np.max(np.abs(a))))
        a *= 10 ** (gain / 20)
        dest = os.path.join(OUT, name + ".ogg")
        run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1",
             "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", dest],
            a.astype("<f4").tobytes())
        back = read(dest)
        size = os.path.getsize(dest)
        total += size
        print("%-17s %-21s %.2fs  start cut %3d ms  gain %+5.1f  loudest %.1f  peak %.1f  %5d B" % (
            name, original, len(back) / RATE, cut * 1000, gain, loudest(back), db(np.max(np.abs(back))), size))
    print("%d sounds, %d KB" % (len(SOUNDS), total // 1024))


main()
