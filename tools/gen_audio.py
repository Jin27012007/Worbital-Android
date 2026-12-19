#!/usr/bin/env python3
"""Sonoplastia do ASTRAL FRONT: sintetiza todos os efeitos e trilhas em WAV.

Nada aqui vem de bancos de som: cada arquivo é gerado por síntese (osciladores, ruído,
filtros e envelopes), de forma determinística (sementes fixas). Rode de novo para regenerar:

    python3 tools/gen_audio.py [pasta_saida]   # padrão: assets/audio

Requer numpy. Saída: WAV PCM 16 bits mono, 22 050 Hz (o Godot importa e comprime).
"""
import os
import sys
import wave

import numpy as np

SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "audio")


# ---------------------------------------------------------------- Blocos

def t_of(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur, seed):
    return np.random.default_rng(seed).uniform(-1.0, 1.0, int(dur * SR))


def osc(freq, dur, shape="sine", phase0=0.0):
    """Oscilador com frequência constante ou variável (array)."""
    n = int(dur * SR)
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    ph = 2 * np.pi * np.cumsum(f) / SR + phase0
    if shape == "sine":
        return np.sin(ph)
    if shape == "tri":
        return 2 / np.pi * np.arcsin(np.sin(ph))
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    if shape == "square":
        return np.sign(np.sin(ph))
    raise ValueError(shape)


def expdecay(dur, k):
    return np.exp(-k * t_of(dur))


def adsr(dur, a=0.005, d=0.05, s=0.6, r=0.1):
    n = int(dur * SR)
    e = np.full(n, s)
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = max(na, 1)
    e[:na] = np.linspace(0, 1, na)
    e[na:na + nd] = np.linspace(1, s, len(e[na:na + nd]))
    if nr > 0:
        e[-nr:] *= np.linspace(1, 0, nr)
    return e


def lowpass(x, cutoff):
    """Passa-baixa de um polo; cutoff constante ou por amostra (Hz)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * np.clip(c, 10, SR * 0.45) / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def lowpass2(x, cutoff):
    return lowpass(lowpass(x, cutoff), cutoff)


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def bandpass(x, lo, hi):
    return highpass(lowpass(x, hi), lo)


def pad(x, dur):
    n = int(dur * SR)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def at(x, delay, total=None):
    """Desloca x por `delay` segundos."""
    z = np.zeros(int(delay * SR))
    y = np.concatenate([z, x])
    return pad(y, total) if total else y


def echo(x, delays=(0.07, 0.13, 0.21, 0.34), gain=0.35, tail=0.6):
    out = pad(x, len(x) / SR + tail)
    g = gain
    for d in delays:
        out = mix(out, at(x * g, d))
        g *= 0.62
    return out


def finish(x, peak=0.9, fade=0.01):
    x = np.tanh(x * 1.1)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    nf = int(fade * SR)
    if nf > 0 and len(x) > 2 * nf:
        x[:nf] *= np.linspace(0, 1, nf)
        x[-nf:] *= np.linspace(1, 0, nf)
    return x


def write(name, x, peak=0.9):
    x = finish(x, peak)
    path = os.path.join(OUT, name + ".wav")
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print("%-22s %5.2f s" % (name, len(x) / SR))


def boom(dur, seed, lo=60.0, bright=1800.0, thump_hz=55.0, k=4.0):
    """Explosão: estalo + corpo de ruído filtrado que escurece + pancada grave."""
    n = noise(dur, seed)
    cut = bright * 0.6 * np.exp(-3.5 * t_of(dur)) + lo * 3
    body = lowpass2(n, cut) * expdecay(dur, k)
    crack = highpass(noise(0.03, seed + 1), 2000) * expdecay(0.03, 120)
    thump = osc(thump_hz * np.exp(-4 * t_of(dur)) + 25, dur) * expdecay(dur, k * 1.4)
    return mix(body * 1.4, crack * 0.6, thump * 1.1)


def bell(freq, dur, k=5.0, seed=0):
    t = t_of(dur)
    tone = (np.sin(2 * np.pi * freq * t) + 0.5 * np.sin(2 * np.pi * freq * 2.76 * t) * np.exp(-3 * t)
            + 0.25 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-6 * t))
    return tone * expdecay(dur, k)


def note_hz(semitones_from_a4):
    return 440.0 * 2 ** (semitones_from_a4 / 12.0)


# ---------------------------------------------------------------- Interface

def ui():
    t = t_of(0.06)
    write("ui_tap", osc(1500 - 6000 * t, 0.06, "tri") * expdecay(0.06, 70) * 0.6, 0.55)
    write("ui_tab", mix(osc(880, 0.08, "tri") * expdecay(0.08, 40), at(osc(1320, 0.07, "tri") * expdecay(0.07, 45), 0.035)), 0.5)
    write("ui_open", osc(500 + 900 * t_of(0.12), 0.12, "sine") * adsr(0.12, 0.005, 0.03, 0.5, 0.06), 0.5)
    write("ui_close", osc(1100 - 800 * t_of(0.1), 0.1, "sine") * adsr(0.1, 0.004, 0.03, 0.4, 0.05), 0.45)
    c = mix(bell(note_hz(3), 0.5, 7), at(bell(note_hz(10), 0.6, 6), 0.07))
    write("ui_confirm", echo(c, gain=0.25, tail=0.3), 0.6)
    e = mix(osc(220, 0.22, "square") * adsr(0.22, 0.003, 0.05, 0.5, 0.08), at(osc(165, 0.2, "square") * adsr(0.2, 0.003, 0.05, 0.5, 0.08), 0.1))
    write("ui_error", lowpass(e, 1400), 0.5)
    write("aim_on", osc(300 + 700 * t_of(0.18) ** 0.5, 0.18, "tri") * adsr(0.18, 0.01, 0.05, 0.6, 0.08), 0.45)
    write("aim_off", osc(900 - 600 * t_of(0.15), 0.15, "tri") * adsr(0.15, 0.01, 0.05, 0.5, 0.07), 0.4)
    ch = mix(bell(note_hz(-2), 1.1, 4), at(bell(note_hz(5), 1.0, 4), 0.11), at(bell(note_hz(10), 1.2, 3.5), 0.22))
    write("turn_start", echo(ch, gain=0.3), 0.6)
    write("turn_enemy", echo(mix(bell(note_hz(-5), 0.9, 4.5), at(bell(note_hz(-9), 1.0, 4), 0.13)), gain=0.25), 0.5)


# ---------------------------------------------------------------- Disparos

def fire():
    # Cinético: estalo seco + pancada grave curta.
    k = mix(highpass(noise(0.05, 11), 1500) * expdecay(0.05, 80) * 0.8,
            osc(140 * np.exp(-9 * t_of(0.3)) + 40, 0.3) * expdecay(0.3, 14),
            lowpass(noise(0.25, 12), 900) * expdecay(0.25, 18) * 0.7)
    write("fire_kinetic", echo(k, gain=0.18, tail=0.25), 0.85)
    # Pesado: canhão grave com cauda.
    h = mix(boom(0.9, 21, bright=1200, thump_hz=80, k=5.5), highpass(noise(0.04, 22), 2500) * expdecay(0.04, 90))
    write("fire_heavy", echo(h, gain=0.22), 0.95)
    # Morteiro: "tunc" oco.
    m = mix(osc(220 * np.exp(-12 * t_of(0.35)) + 70, 0.35, "tri") * expdecay(0.35, 12),
            bandpass(noise(0.2, 31), 300, 1500) * expdecay(0.2, 25) * 0.6)
    write("fire_mortar", m, 0.8)
    # Foguete: ignição + chiado que sobe e se afasta.
    d = 0.9
    tt = t_of(d)
    hiss = bandpass(noise(d, 41), 400, 2000 + 4000 * tt) * adsr(d, 0.03, 0.1, 0.7, 0.5)
    r = mix(boom(0.25, 42, bright=900, thump_hz=70, k=12) * 0.7, hiss * 0.9)
    write("fire_rocket", r, 0.85)
    # Míssil guiado: chiado + bipe de trava.
    mm = mix(hiss * 0.8, at(osc(1760, 0.05, "square") * 0.25, 0.08), at(osc(1760, 0.05, "square") * 0.25, 0.2))
    write("fire_missile", lowpass(mm, 5000), 0.8)
    # Laser: zap descendente com harmônicos.
    dl = 0.35
    f = 2400 * np.exp(-8 * t_of(dl)) + 300
    z = (osc(f, dl, "saw") * 0.5 + osc(f * 1.5, dl, "sine") * 0.4) * expdecay(dl, 9)
    write("fire_laser", echo(lowpass(z, 6000), gain=0.2, tail=0.25), 0.75)
    # Plasma: zumbido gordo com vibrato.
    dp = 0.55
    tp = t_of(dp)
    f = 300 + 180 * np.sin(2 * np.pi * 18 * tp) * np.exp(-3 * tp) + 400 * np.exp(-6 * tp)
    pz = lowpass(osc(f, dp, "saw") + 0.6 * osc(f * 0.5, dp, "square"), 2200) * adsr(dp, 0.01, 0.1, 0.6, 0.25)
    write("fire_plasma", pz, 0.8)
    # Gravítico: varredura grave que "dobra".
    dg = 1.1
    tg = t_of(dg)
    f = 60 + 90 * np.sin(np.pi * tg / dg)
    g = (osc(f, dg) + 0.5 * osc(f * 2.01, dg) + 0.3 * lowpass(noise(dg, 51), 300)) * adsr(dg, 0.08, 0.2, 0.7, 0.5)
    write("fire_gravitic", g, 0.85)
    # EMP: carga elétrica e estalo.
    de = 0.7
    te = t_of(de)
    crack = highpass(noise(de, 61), 3000) * (np.random.default_rng(62).random(int(de * SR)) > 0.985) * 3
    charge = osc(200 + 1800 * te / de, de, "square") * 0.25 * (te / de)
    write("fire_emp", lowpass(mix(charge, crack * expdecay(de, 3)), 7000), 0.75)


# ---------------------------------------------------------------- Impactos e explosões

def impacts():
    write("hit_small", echo(boom(0.45, 71, bright=2200, thump_hz=70, k=9), gain=0.2, tail=0.3), 0.8)
    write("hit_medium", echo(boom(0.9, 72, bright=1800, thump_hz=55, k=5.5), gain=0.25), 0.9)
    big = mix(boom(2.4, 73, lo=40, bright=1500, thump_hz=45, k=2.2), at(boom(1.6, 74, bright=900, k=3) * 0.5, 0.12))
    write("hit_big", echo(big, gain=0.3, tail=0.9), 0.95)
    # Escudo: ping metálico + brilho.
    ds = 0.8
    ping = bell(1250, ds, 6) * 0.7 + bell(1870, ds, 9) * 0.4
    shimmer = bandpass(noise(ds, 81), 3000, 8000) * expdecay(ds, 7) * 0.3
    write("hit_shield", echo(mix(ping, shimmer), gain=0.3), 0.75)
    # Energia: chiado elétrico.
    dz = 0.6
    sz = bandpass(noise(dz, 91), 1500, 7000) * expdecay(dz, 7) + osc(90, dz, "square") * 0.2 * expdecay(dz, 10)
    write("hit_energy", sz, 0.75)
    write("intercept", mix(highpass(noise(0.12, 95), 1200) * expdecay(0.12, 35), osc(900 * np.exp(-10 * t_of(0.12)), 0.12) * 0.5 * expdecay(0.12, 30)), 0.7)
    dq = 2.0
    tq = t_of(dq)
    quake = lowpass2(noise(dq, 101), 160) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * tq)) * adsr(dq, 0.1, 0.3, 0.8, 1.0) * 2.5
    write("quake", mix(quake, osc(38, dq) * adsr(dq, 0.1, 0.3, 0.6, 1.0) * 0.6), 0.9)
    di = 1.3
    ti = t_of(di)
    imp = bandpass(noise(di, 111), 200, 300 + 5000 * (ti / di) ** 2) * (ti / di) ** 2
    write("implode", mix(imp * 2, at(boom(0.6, 112, bright=1500, k=7), di - 0.05)), 0.9)
    write("emp_burst", mix(bandpass(noise(0.9, 121), 2000, 9000) * expdecay(0.9, 6), osc(55, 0.9, "square") * 0.3 * expdecay(0.9, 5)), 0.75)


# ---------------------------------------------------------------- Eventos

def events():
    clank = mix(bandpass(noise(0.08, 131), 800, 4000) * expdecay(0.08, 50), bell(420, 0.4, 14) * 0.6,
                at(mix(bandpass(noise(0.08, 132), 800, 4000) * expdecay(0.08, 50), bell(380, 0.35, 16) * 0.5), 0.16))
    write("build_start", clank, 0.7)
    write("build_done", echo(mix(bell(note_hz(0), 0.6, 6), at(bell(note_hz(7), 0.8, 5), 0.12)), gain=0.25), 0.65)
    arp = mix(*[at(bell(note_hz(n), 0.9, 5), i * 0.09) for i, n in enumerate([0, 4, 7, 12])])
    write("research_done", echo(arp, gain=0.3), 0.65)
    crunch = mix(boom(0.8, 141, bright=2500, thump_hz=90, k=6),
                 bandpass(noise(0.5, 142), 600, 3000) * expdecay(0.5, 9) * (np.random.default_rng(143).random(int(0.5 * SR)) > 0.6))
    write("structure_destroyed", crunch, 0.85)
    dl = 1.4
    tl = t_of(dl)
    eng = lowpass(osc(70 + 160 * tl / dl, dl, "saw") + 0.4 * noise(dl, 151), 400 + 1600 * tl / dl) * adsr(dl, 0.2, 0.2, 0.8, 0.6)
    write("ship_launch", eng, 0.75)
    beep = mix(osc(880, 0.12, "square") * adsr(0.12, 0.005, 0.02, 0.7, 0.03), at(osc(660, 0.16, "square") * adsr(0.16, 0.005, 0.02, 0.7, 0.05), 0.18))
    write("alert", echo(lowpass(beep, 3000), gain=0.25), 0.55)
    write("coins", mix(*[at(bell(2200 + 300 * i, 0.25, 14) * 0.6, i * 0.05) for i in range(4)]), 0.55)
    dc = 0.6
    write("energy_up", osc(200 + 1200 * (t_of(dc) / dc) ** 2, dc, "tri") * adsr(dc, 0.02, 0.1, 0.8, 0.15) * 0.8, 0.55)
    du = 0.9
    write("shield_up", echo(mix(osc(330 + 330 * t_of(du) / du, du, "sine") * adsr(du, 0.05, 0.1, 0.7, 0.4), bell(990, du, 4) * 0.3), gain=0.25), 0.6)
    # Fúria solar: rugido que cresce.
    df = 4.0
    tf = t_of(df)
    roar = lowpass2(noise(df, 161), 120 + 900 * tf / df) * adsr(df, 1.5, 0.5, 0.9, 1.5) * 2.2
    write("solar_fury", mix(roar, osc(41, df, "saw") * 0.3 * adsr(df, 1.5, 0.5, 0.8, 1.5)), 0.95)
    # Colapso da estrela: descida enorme.
    dk = 5.0
    tk = t_of(dk)
    col = (osc(180 * np.exp(-0.8 * tk) + 20, dk, "saw") * 0.5 + lowpass2(noise(dk, 171), 1500 * np.exp(-0.9 * tk) + 60)) * adsr(dk, 0.05, 0.5, 0.9, 2.0)
    write("star_collapse", mix(col * 1.5, boom(2.5, 172, lo=30, bright=1200, thump_hz=40, k=1.8)), 0.95)
    # Planeta destruído e colisão.
    pb = mix(boom(3.5, 181, lo=30, bright=1600, thump_hz=38, k=1.4) * 1.3, at(boom(2.0, 182, bright=1000, k=2.5), 0.3) * 0.6,
             at(boom(1.5, 183, bright=2500, k=3.5), 0.7) * 0.4)
    write("planet_destroyed", echo(pb, gain=0.25, tail=1.2), 0.98)
    co = mix(lowpass(noise(0.6, 191), 300 + 3000 * t_of(0.6)) * (t_of(0.6) / 0.6) ** 2 * 1.5, at(pb, 0.55))
    write("collision", co, 0.98)
    dr = 2.2
    tr = t_of(dr)
    rift = mix(*[osc(f * (1 + 0.02 * np.sin(2 * np.pi * 0.7 * tr + i)), dr) * 0.25 for i, f in enumerate([220, 277, 330, 415, 554])])
    write("rift_open", echo((rift + bandpass(noise(dr, 201), 3000, 9000) * 0.15) * adsr(dr, 0.6, 0.3, 0.8, 0.9), gain=0.35, tail=1.0), 0.8)
    write("capture", echo(mix(*[at(bell(note_hz(n), 1.0, 4), i * 0.1) for i, n in enumerate([-12, -5, 0, 7])]), gain=0.3), 0.7)
    win = mix(*[at(bell(note_hz(n), 1.6 if i == 4 else 0.7, 3 if i == 4 else 5), i * 0.16) for i, n in enumerate([0, 4, 7, 12, 16])])
    write("victory", echo(win, gain=0.35, tail=1.0), 0.75)
    lose = mix(*[at(bell(note_hz(n), 1.4 if i == 3 else 0.8, 3 if i == 3 else 4.5), i * 0.22) for i, n in enumerate([0, -2, -5, -9])])
    write("defeat", echo(lowpass(lose, 2500), gain=0.35, tail=1.0), 0.7)


# ---------------------------------------------------------------- Trilhas (loops)

def _loopify(x, loop_dur, xfade=2.0):
    """Sobrepõe a cauda (após loop_dur) ao começo: o arquivo emenda sem estalo."""
    n = int(loop_dur * SR)
    nx = int(xfade * SR)
    out = x[:n].copy()
    tail = x[n:n + nx]
    ramp = np.linspace(0, 1, len(tail))
    out[:len(tail)] = out[:len(tail)] * ramp + tail * (1 - ramp)
    return out


def ambient():
    # Pad espacial lento: Lá menor – Fá – Dó – Sol, 8 s cada, com brilhos pentatônicos.
    chord_dur = 8.0
    chords = [[-24, -12, -9, -5, 0], [-28, -16, -12, -9, -4], [-21, -9, -5, -2, 3], [-26, -14, -10, -7, -2]]
    total = chord_dur * len(chords)
    dur = total + 2.5
    out = np.zeros(int(dur * SR))
    rng = np.random.default_rng(301)
    for ci, ch in enumerate(chords):
        seg = chord_dur + 2.5
        e = adsr(seg, 2.0, 1.0, 0.85, 2.5)
        voice = np.zeros(int(seg * SR))
        ts = t_of(seg)
        for vi, n in enumerate(ch):
            f = note_hz(n)
            det = 1 + 0.003 * (vi - 2)
            lfo = 1 + 0.002 * np.sin(2 * np.pi * (0.13 + 0.05 * vi) * ts)
            v = osc(f * det * lfo, seg) + 0.35 * osc(f * 2.0 * det, seg) + 0.12 * osc(f * 3.0, seg, "tri")
            voice += v * (0.55 if vi == 0 else 0.32)
        voice = lowpass(voice, 900 + 500 * np.sin(np.pi * ts / seg)) * e
        start = int(ci * chord_dur * SR)
        out[start:start + len(voice)] += voice[:len(out) - start]
    # Vento cósmico.
    wind = lowpass2(noise(dur, 302), 500) * (0.5 + 0.5 * np.sin(2 * np.pi * t_of(dur) / total)) * 0.35
    out += wind
    # Brilhos.
    penta = [0, 3, 5, 7, 10, 12, 15]
    tt = 0.7
    while tt < total - 0.5:
        n = penta[rng.integers(len(penta))] + 12
        b = bell(note_hz(n), 2.2, 2.2) * (0.08 + 0.06 * rng.random())
        s = int(tt * SR)
        out[s:s + len(b)] += b[:len(out) - s]
        tt += 0.9 + rng.random() * 2.6
    out = echo(out, delays=(0.31, 0.53, 0.79), gain=0.3, tail=0.0)
    write("music_ambient", _loopify(pad(out, dur), total), 0.6)


def battle():
    # Tensão da fúria solar: pulso grave a 96 bpm, baixo ostinato e chiado crescente.
    bpm = 96.0
    beat = 60.0 / bpm
    bars = 8
    total = bars * 4 * beat
    dur = total + 2.0
    out = np.zeros(int(dur * SR))
    bass_line = [-33, -33, -36, -31]
    for b in range(bars * 4):
        tb = b * beat
        kick = osc(110 * np.exp(-25 * t_of(0.35)) + 38, 0.35) * expdecay(0.35, 9)
        s = int(tb * SR)
        out[s:s + len(kick)] += kick * 0.9
        f = note_hz(bass_line[(b // 4) % len(bass_line)])
        for half in (0.0, 0.5):
            nb = lowpass(osc(f, beat * 0.45, "saw"), 500) * adsr(beat * 0.45, 0.005, 0.08, 0.6, 0.08) * 0.35
            s2 = int((tb + half * beat) * SR)
            out[s2:s2 + len(nb)] += nb
        if b % 2 == 1:
            hat = highpass(noise(0.06, 400 + b), 6000) * expdecay(0.06, 60) * 0.25
            s3 = int(tb * SR)
            out[s3:s3 + len(hat)] += hat
    swell = lowpass2(noise(dur, 401), 300 + 900 * (t_of(dur) % (total / 2)) / (total / 2)) * 0.25
    out += swell
    write("music_fury", _loopify(out, total, 1.0), 0.7)


def main():
    os.makedirs(OUT, exist_ok=True)
    ui()
    fire()
    impacts()
    events()
    ambient()
    battle()


if __name__ == "__main__":
    main()
