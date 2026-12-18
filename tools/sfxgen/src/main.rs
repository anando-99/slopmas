//! Generates every sound in Larpmas as 16-bit mono WAV files. Design: design/gdd/funny-sound.md
//! Run: cargo run --manifest-path tools/sfxgen/Cargo.toml -- godot/assets/audio
use std::f32::consts::TAU;
use std::{env, fs, path::Path};

const SR: f32 = 44100.0;
type Buf = Vec<f32>;

struct Rng(u32);
impl Rng {
    fn next(&mut self) -> f32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 17;
        self.0 ^= self.0 << 5;
        self.0 as f32 / u32::MAX as f32 * 2.0 - 1.0
    }
}

#[derive(Clone, Copy)]
enum Wave {
    Sine,
    Saw,
    Square,
    Kazoo,
}

fn wave(w: Wave, ph: f32) -> f32 {
    let p = ph.fract();
    match w {
        Wave::Sine => (p * TAU).sin(),
        Wave::Saw => 2.0 * p - 1.0,
        Wave::Square => (p * TAU).sin().signum() * 0.7,
        // nasal and buzzy: a clipped sine plus a thin saw
        Wave::Kazoo => ((p * TAU).sin() * 4.0).clamp(-0.6, 0.6) + 0.35 * (2.0 * p - 1.0),
    }
}

/// A tone whose pitch and volume are functions of time from 0 to 1.
fn tone(secs: f32, w: Wave, freq: impl Fn(f32) -> f32, amp: impl Fn(f32) -> f32) -> Buf {
    let n = (secs * SR) as usize;
    let mut ph = 0.0;
    (0..n)
        .map(|i| {
            let t = i as f32 / n as f32;
            ph += freq(t) / SR;
            wave(w, ph) * amp(t)
        })
        .collect()
}

fn noise(secs: f32, seed: u32, amp: impl Fn(f32) -> f32) -> Buf {
    let n = (secs * SR) as usize;
    let mut r = Rng(seed);
    (0..n).map(|i| r.next() * amp(i as f32 / n as f32)).collect()
}

/// Band-pass resonator with a moving centre frequency.
fn reson(b: &[f32], centre: impl Fn(f32) -> f32, width: f32) -> Buf {
    let (mut y1, mut y2) = (0.0, 0.0);
    let n = b.len().max(1) as f32;
    let r = (-std::f32::consts::PI * width / SR).exp();
    b.iter()
        .enumerate()
        .map(|(i, x)| {
            let c = 2.0 * r * (TAU * centre(i as f32 / n) / SR).cos();
            let y = (1.0 - r) * x + c * y1 - r * r * y2;
            y2 = y1;
            y1 = y;
            y
        })
        .collect()
}

fn mix(into: &mut Buf, other: &[f32], at: f32, gain: f32) {
    let s = (at * SR) as usize;
    if into.len() < s + other.len() {
        into.resize(s + other.len(), 0.0);
    }
    for (i, x) in other.iter().enumerate() {
        into[s + i] += x * gain;
    }
}

/// Fast attack, then a curved fall to zero.
fn pluck(k: f32) -> impl Fn(f32) -> f32 {
    move |t| (t * 60.0).min(1.0) * (1.0 - t).powf(k)
}
fn swell(t: f32) -> f32 {
    (t * 25.0).min(1.0) * ((1.0 - t) * 12.0).min(1.0)
}
fn vib(t: f32, rate: f32, depth: f32) -> f32 {
    1.0 + depth * (t * TAU * rate).sin()
}
fn note(semi: f32) -> f32 {
    440.0 * 2f32.powf((semi - 69.0) / 12.0)
}

fn fart(secs: f32, base: f32, seed: u32) -> Buf {
    let mut r = Rng(seed);
    let w: Vec<f32> = (0..12).map(|_| 1.0 + 0.25 * r.next()).collect();
    let raw = tone(secs, Wave::Saw, |t| base * w[((t * 12.0) as usize).min(11)] * (1.0 - 0.35 * t), swell);
    let mut out = reson(&raw, |t| 420.0 - 160.0 * t, 260.0);
    mix(&mut out, &reson(&raw, |_| 900.0, 500.0), 0.0, 0.5);
    out
}

/// One gibberish syllable: a buzzy throat through two moving mouth shapes.
fn syllable(i: u32) -> Buf {
    let shapes = [(730., 1090.), (270., 2290.), (530., 1840.), (570., 840.), (300., 870.), (660., 1720.), (490., 1350.), (440., 1020.)];
    let a = shapes[i as usize % 8];
    let b = shapes[(i as usize * 3 + 2) % 8];
    let secs = 0.11 + 0.012 * (i % 4) as f32;
    let raw = tone(secs, Wave::Saw, |t| 205.0 * (1.06 - 0.12 * t) * vib(t, 1.5, 0.03), swell);
    let mut out = reson(&raw, |t| a.0 + (b.0 - a.0) * t, 90.0);
    mix(&mut out, &reson(&raw, |t| a.1 + (b.1 - a.1) * t, 130.0), 0.0, 0.7);
    if i % 2 == 0 {
        mix(&mut out, &reson(&noise(0.025, 77 + i, |t| 1.0 - t), |_| 2600.0, 900.0), 0.0, 0.6);
    }
    out
}

/// Chorus of "Jingle Bells" (1857, public domain) on a tired little office synth.
fn music() -> Buf {
    let beat = 0.34;
    let tune: &[(f32, f32)] = &[
        (76., 1.), (76., 1.), (76., 2.), (76., 1.), (76., 1.), (76., 2.), (76., 1.), (79., 1.), (72., 1.5), (74., 0.5), (76., 4.),
        (77., 1.), (77., 1.), (77., 1.5), (77., 0.5), (77., 1.), (76., 1.), (76., 1.), (76., 0.5), (76., 0.5), (76., 1.), (74., 1.), (74., 1.), (76., 1.), (74., 2.), (79., 2.),
        (76., 1.), (76., 1.), (76., 2.), (76., 1.), (76., 1.), (76., 2.), (76., 1.), (79., 1.), (72., 1.5), (74., 0.5), (76., 4.),
        (77., 1.), (77., 1.), (77., 1.5), (77., 0.5), (77., 1.), (76., 1.), (76., 1.), (76., 0.5), (76., 0.5), (79., 1.), (79., 1.), (77., 1.), (74., 1.), (72., 4.),
    ];
    let chords = [48., 48., 48., 48., 53., 48., 50., 55., 48., 48., 48., 48., 53., 48., 55., 48.];
    let mut out = vec![0.0; (64.0 * beat * SR) as usize];
    let len = out.len();
    let mut r = Rng(9);
    let mut at = 0.0;
    for &(p, beats) in tune {
        let f = note(p) * (1.0 + 0.012 * r.next()); // nobody has tuned it since 1994
        mix(&mut out, &tone(beats * beat * 0.95, Wave::Square, |t| f * vib(t, 4.0 * beats, 0.008), pluck(1.2)), at * beat, 0.16);
        at += beats;
    }
    for (bar, &c) in chords.iter().enumerate() {
        for q in 0..4 {
            let when = (bar * 4 + q) as f32 * beat;
            if q % 2 == 0 {
                mix(&mut out, &tone(beat, Wave::Sine, |_| note(c - if q == 2 { 5.0 } else { 0.0 }), pluck(1.5)), when, 0.4);
            } else {
                for k in [12., 16., 19.] {
                    mix(&mut out, &tone(beat * 0.5, Wave::Square, |_| note(c + k), pluck(2.0)), when, 0.05);
                }
            }
            mix(&mut out, &reson(&noise(0.05, 5 + q as u32, |t| (1.0 - t).powi(3)), |_| 7000.0, 2500.0), when, 0.5);
        }
    }
    out.truncate(len); // exact length, so it loops
    out
}

fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));

    add("lift", tone(0.28, Wave::Sine, |t| (330.0 + 420.0 * t) * vib(t, 5.0, 0.06), swell));
    add("drop", tone(0.24, Wave::Sine, |t| (620.0 - 380.0 * t) * vib(t, 4.0, 0.06), swell));
    add("throw", tone(0.6, Wave::Sine, |t| (500.0 + 1500.0 * (t * 3.1).sin().max(0.0)) * vib(t, 7.0, 0.015), swell));
    let mut pop = tone(0.09, Wave::Sine, |t| 260.0 + 1300.0 * t * t, pluck(0.6));
    mix(&mut pop, &noise(0.02, 3, |t| 1.0 - t), 0.0, 0.5);
    add("click", pop);
    let mut sq = reson(&noise(0.34, 11, |t| swell(t) * (0.5 + 0.5 * (t * 46.0).sin())), |t| 500.0 + 900.0 * (t * 9.0).sin().abs(), 220.0);
    mix(&mut sq, &tone(0.3, Wave::Sine, |t| 150.0 + 190.0 * t, swell), 0.02, 0.15);
    add("glue", sq);
    add("glue_empty", reson(&noise(0.3, 21, |t| swell(t) * (1.0 - t)), |t| 1900.0 - 1300.0 * t, 300.0));
    let mut rat = Vec::new();
    for i in 0..9 {
        mix(&mut rat, &reson(&noise(0.03, 31 + i, |t| (1.0 - t).powi(2)), |_| 1500.0 + 110.0 * i as f32, 350.0), i as f32 * 0.052, 1.0);
    }
    add("wind", rat);
    let mut toot = tone(0.16, Wave::Kazoo, |t| 660.0 * vib(t, 3.0, 0.02), swell);
    mix(&mut toot, &tone(0.22, Wave::Kazoo, |t| 660.0 * vib(t, 4.0, 0.03), swell), 0.2, 1.0);
    add("toot", toot);
    for (i, n) in [79., 84., 83., 79., 76., 79.].iter().enumerate() {
        let mut b = tone(0.35, Wave::Sine, |_| note(*n), pluck(3.0));
        mix(&mut b, &tone(0.2, Wave::Sine, |_| note(*n) * 4.02, pluck(4.0)), 0.0, 0.25);
        add(&format!("tick_{i}"), b);
    }
    add("boing", tone(0.95, Wave::Kazoo, |t| 170.0 * (1.0 + 1.1 * (1.0 - t) * (t * TAU * 11.0).sin().abs()) + 90.0 * t, pluck(1.1)));
    add("fart", fart(0.38, 92.0, 41));
    add("scream", {
        let raw = tone(1.1, Wave::Saw, |t| (1250.0 - 780.0 * t) * vib(t, 9.0, 0.05), swell);
        let mut o = reson(&raw, |_| 1150.0, 260.0);
        mix(&mut o, &reson(&raw, |_| 2600.0, 400.0), 0.0, 0.5);
        o
    });
    add("squeak", tone(0.15, Wave::Kazoo, |t| 900.0 + 700.0 * (t * 3.14).sin(), pluck(0.9)));
    let mut cr = Vec::new();
    let mut r = Rng(51);
    for i in 0..26 {
        let at = 0.3 * (r.next() * 0.5 + 0.5);
        mix(&mut cr, &reson(&noise(0.018, 61 + i, |t| 1.0 - t), |_| 2500.0 + 160.0 * i as f32, 1200.0), at, 0.4 + 0.5 * r.next().abs());
    }
    add("paper", cr);
    add("tape", reson(&noise(0.32, 71, |t| swell(t) * (0.35 + 0.65 * (t * 240.0).sin().abs())), |t| 1500.0 + 2600.0 * t, 700.0));
    let mut st = tone(0.2, Wave::Sine, |t| 130.0 - 75.0 * t, pluck(1.6));
    mix(&mut st, &noise(0.04, 81, |t| (1.0 - t).powi(2)), 0.0, 0.5);
    add("stamp", st);
    let mut fan = Vec::new();
    for (i, (n, d)) in [(67., 0.1), (72., 0.1), (76., 0.1), (79., 0.18), (76., 0.1), (79., 0.5)].iter().enumerate() {
        let at = [0.0, 0.11, 0.22, 0.33, 0.53, 0.64][i];
        mix(&mut fan, &tone(*d, Wave::Kazoo, |t| note(*n) * vib(t, 4.0, 0.02), swell), at, 1.0);
    }
    add("accepted", fan);
    let mut tr = Vec::new();
    for (i, n) in [58., 57., 56., 55.].iter().enumerate() {
        let last = i == 3;
        let raw = tone(if last { 0.95 } else { 0.3 }, Wave::Saw, |t| note(*n) * vib(t, if last { 6.0 } else { 1.0 }, if last { 0.04 } else { 0.0 }) * (1.0 - if last { 0.07 * t } else { 0.02 }), swell);
        mix(&mut tr, &reson(&raw, |t| 500.0 + 500.0 * (t * 3.14).sin(), 300.0), i as f32 * 0.32, 1.0);
    }
    add("rejected", tr);
    let mut ch = Vec::new();
    for i in 0..5 {
        mix(&mut ch, &reson(&noise(0.1, 91 + i, |t| swell(t)), |t| 900.0 - 500.0 * t, 320.0), i as f32 * 0.15, 1.0);
        mix(&mut ch, &tone(0.07, Wave::Sine, |_| 95.0, pluck(1.0)), i as f32 * 0.15, 0.15);
    }
    add("chew", ch);
    add("burp", {
        let raw = tone(0.55, Wave::Saw, |t| 78.0 * (1.0 + 0.35 * (t * 3.14).sin()) * vib(t, 13.0, 0.12), swell);
        let mut o = reson(&raw, |t| 520.0 + 260.0 * (t * 3.14).sin(), 160.0);
        mix(&mut o, &reson(&raw, |_| 1100.0, 260.0), 0.0, 0.4);
        o
    });
    add("memo", tone(1.5, Wave::Kazoo, |t| if (t * 6.0).fract() < 0.5 { 620.0 } else { 465.0 }, swell));
    add("alarm", tone(0.9, Wave::Square, |t| 1150.0 + 60.0 * (t * TAU * 22.0).sin().signum(), |t| swell(t) * (0.4 + 0.6 * (t * TAU * 11.0).sin().abs())));
    let mut pu = tone(0.5, Wave::Sine, |_| 1320.0, pluck(2.2));
    mix(&mut pu, &noise(0.05, 99, |t| 1.0 - t), 0.0, 0.8);
    add("punch", pu);
    let mut step = tone(0.07, Wave::Sine, |t| 110.0 - 40.0 * t, pluck(2.0));
    for k in [4200., 5600., 6900.] {
        mix(&mut step, &tone(0.12, Wave::Sine, |_| k, pluck(4.0)), 0.01, 0.06);
    }
    add("step", step);
    add("slip", tone(0.45, Wave::Sine, |t| (900.0 - 650.0 * t) * vib(t, 6.0, 0.1), swell));
    for i in 0..8 {
        add(&format!("gib_{i}"), syllable(i));
    }
    add("music", music());
    v
}

/// Scale to a fixed peak so no file is louder than it should be, and fade the last few samples.
fn finish(mut b: Buf, peak: f32, looped: bool) -> Vec<i16> {
    let m = b.iter().fold(1e-6f32, |a, x| a.max(x.abs()));
    let n = b.len();
    for (i, x) in b.iter_mut().enumerate() {
        let fade = if looped { 1.0 } else { ((n - i) as f32 / 200.0).min(1.0) };
        *x = *x / m * peak * fade;
    }
    b.iter().map(|x| (x * 32767.0) as i16).collect()
}

fn wav(s: &[i16]) -> Vec<u8> {
    let data = (s.len() * 2) as u32;
    let mut o = Vec::with_capacity(44 + data as usize);
    o.extend(b"RIFF");
    o.extend((36 + data).to_le_bytes());
    o.extend(b"WAVEfmt ");
    o.extend(16u32.to_le_bytes());
    o.extend(1u16.to_le_bytes());
    o.extend(1u16.to_le_bytes());
    o.extend((SR as u32).to_le_bytes());
    o.extend((SR as u32 * 2).to_le_bytes());
    o.extend(2u16.to_le_bytes());
    o.extend(16u16.to_le_bytes());
    o.extend(b"data");
    o.extend(data.to_le_bytes());
    for x in s {
        o.extend(x.to_le_bytes());
    }
    o
}

fn main() -> std::io::Result<()> {
    let out = env::args().nth(1).unwrap_or_else(|| "godot/assets/audio".into());
    fs::create_dir_all(&out)?;
    for (name, buf) in all() {
        let s = finish(buf, if name == "music" { 0.5 } else { 0.8 }, name == "music");
        fs::write(Path::new(&out).join(format!("{name}.wav")), wav(&s))?;
        println!("{name}.wav {:.2}s", s.len() as f32 / SR);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_sound_is_audible_and_finite() {
        for (name, b) in all() {
            assert!(b.iter().all(|x| x.is_finite()), "{name} has bad samples");
            let rms = (b.iter().map(|x| x * x).sum::<f32>() / b.len() as f32).sqrt();
            let peak = b.iter().fold(0.0f32, |a, x| a.max(x.abs()));
            assert!(peak > 1e-4 && rms / peak > 0.02, "{name} is silent or just a click");
        }
    }
}
