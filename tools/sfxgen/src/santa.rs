//! Big Santa: snoring from upstairs, a very large footstep, a wall going, a roar, iron bars and charcoal, and a carol for the dungeon.
//! Design: design/gdd/big-santa.md
use crate::{Buf, Rng, Wave, SR, drive, mix, noise, note, pluck, reson, reverb, swell, tone, vib};
use std::f32::consts::TAU;

/// One-pole low-pass: the sound as heard through a floor.
fn soften(b: &[f32], hz: f32) -> Buf {
    let k = 1.0 - (-TAU * hz / SR).exp();
    let mut y = 0.0;
    b.iter().map(|x| { y += (x - y) * k; y }).collect()
}

/// A struck bell with partials that do not agree: iron, glass or a very bad idea.
fn bell(freq: f32, secs: f32, decay: f32, partials: &[f32]) -> Buf {
    let mut out = Vec::new();
    for (k, r) in partials.iter().enumerate() {
        mix(&mut out, &tone(secs, Wave::Sine, |_| freq * r, |t| (-t * (decay + 2.5 * k as f32)).exp() * (t * 300.0).min(1.0)), 0.0, 0.7 / (1.0 + k as f32 * 0.6));
    }
    out
}

const IRON: [f32; 5] = [1.0, 2.32, 4.1, 6.7, 9.9];
const GLASS: [f32; 3] = [1.0, 2.76, 5.4];

/// Seamless loop: the tail is laid over the head.
fn looped(b: Buf, secs: f32) -> Buf {
    let n = (secs * SR) as usize;
    let m = b.len() - n;
    let mut out = b[..n].to_vec();
    for i in 0..m {
        let k = i as f32 / m as f32;
        out[i] = b[i] * k + b[n + i] * (1.0 - k);
    }
    out
}

fn footstep(seed: u32, weight: f32) -> Buf {
    let mut b = tone(0.6, Wave::Sine, |t| (68.0 - 34.0 * t.sqrt()) * weight, pluck(1.7));
    for x in b.iter_mut() {
        *x *= 0.35;
    }
    mix(&mut b, &reson(&noise(0.4, seed, |t| (1.0 - t).powi(2)), |t| 300.0 - 120.0 * t, 380.0), 0.0, 3.0);
    mix(&mut b, &reson(&noise(0.07, seed + 5, |t| (1.0 - t).powi(2)), |_| 950.0, 600.0), 0.0, 1.6);
    mix(&mut b, &tone(0.25, Wave::Sine, |t| 120.0 - 60.0 * t, pluck(2.5)), 0.0, 0.5);
    let mut r = Rng(seed + 9);
    for i in 0..10 {
        let at = 0.12 + 0.8 * (r.next() * 0.5 + 0.5);
        let f = 2200.0 + 1800.0 * (r.next() * 0.5 + 0.5);
        mix(&mut b, &reson(&noise(0.03, seed + 20 + i, |t| (1.0 - t).powi(2)), |_| f, 900.0), at, 0.22);
    }
    reverb(&drive(&b, 2.2), 0.9, 0.22)
}

fn crash() -> Buf {
    let mut b = noise(0.16, 7, |t| (1.0 - t).powi(2));
    mix(&mut b, &tone(1.6, Wave::Sine, |t| 58.0 - 30.0 * t, pluck(1.1)), 0.0, 0.5);
    mix(&mut b, &reson(&noise(1.6, 5, |t| (t * 40.0).min(1.0) * (1.0 - t).powf(1.3)), |t| 800.0 - 450.0 * t, 900.0), 0.0, 3.5);
    mix(&mut b, &reson(&noise(1.0, 6, |t| (t * 40.0).min(1.0) * (1.0 - t).powf(1.0)), |_| 220.0, 260.0), 0.0, 3.0);
    mix(&mut b, &reson(&noise(0.9, 17, |t| (1.0 - t).powi(2) * (0.5 + 0.5 * (t * 90.0).sin().abs())), |t| 2400.0 - 1200.0 * t, 900.0), 0.05, 0.5);
    let mut r = Rng(81);
    for i in 0..90 {
        let k = (r.next() * 0.5 + 0.5).powf(1.8);
        let at = 0.1 + 3.2 * k;
        let f = 700.0 + 4800.0 * (r.next() * 0.5 + 0.5);
        mix(&mut b, &reson(&noise(0.035, 300 + i, |t| (1.0 - t).powi(2)), |_| f, 700.0), at, (0.7 - 0.5 * k) * (0.5 + 0.5 * r.next().abs()));
    }
    reverb(&drive(&b, 1.8), 1.4, 0.3)
}

fn roar() -> Buf {
    let secs = 2.5;
    let raw = tone(secs, Wave::Saw, |t| (66.0 + 58.0 * (t * 3.14).sin() - 10.0 * t) * vib(t, 9.0, 0.03), |t| swell(t) * (0.62 + 0.38 * (t * secs * TAU * 27.0).sin()));
    let mut o = reson(&raw, |t| 480.0 + 420.0 * (t * 3.14).sin(), 200.0);
    mix(&mut o, &reson(&raw, |_| 1150.0, 320.0), 0.0, 0.6);
    mix(&mut o, &reson(&noise(secs, 3, swell), |_| 900.0, 800.0), 0.0, 0.5);
    reverb(&drive(&o, 4.0), 0.8, 0.25)
}

/// "Ho", from the bottom of a well. `drop` lowers it.
fn ho(drop: f32, secs: f32) -> Buf {
    let raw = tone(secs, Wave::Saw, |t| (88.0 - 14.0 * t) * drop * vib(t, 5.0, 0.02), |t| (t * 30.0).min(1.0) * (1.0 - t).powf(0.7));
    let mut o = reson(&raw, |t| 430.0 + 60.0 * t, 130.0);
    mix(&mut o, &reson(&raw, |_| 820.0, 200.0), 0.0, 0.5);
    mix(&mut o, &reson(&noise(0.09, 11, |t| 1.0 - t), |_| 1600.0, 900.0), 0.0, 0.4);
    drive(&o, 2.0)
}

fn bars() -> Buf {
    let mut b = bell(310.0, 2.2, 3.0, &IRON);
    mix(&mut b, &bell(245.0, 1.6, 4.0, &IRON), 0.015, 0.7);
    mix(&mut b, &noise(0.04, 31, |t| (1.0 - t).powi(2)), 0.0, 1.0);
    mix(&mut b, &tone(0.4, Wave::Sine, |t| 95.0 - 40.0 * t, pluck(1.5)), 0.0, 0.8);
    reverb(&drive(&b, 1.8), 1.5, 0.35)
}

fn keys() -> Buf {
    let mut b = Vec::new();
    let mut r = Rng(5);
    let mut at = 0.0;
    let mut i = 0;
    while at < 3.2 {
        let k = at / 3.2;
        let f = 2400.0 + 2800.0 * (r.next() * 0.5 + 0.5) - 800.0 * k;
        let mut c = tone(0.14, Wave::Sine, |_| f, pluck(4.0));
        mix(&mut c, &tone(0.09, Wave::Sine, |_| f * 2.71, pluck(5.0)), 0.0, 0.5);
        mix(&mut b, &soften(&c, 9000.0 - 7000.0 * k), at, (1.0 - k).powf(1.6));
        at += 0.05 + 0.08 * (r.next() * 0.5 + 0.5) + 0.12 * k;
        i += 1;
    }
    let _ = i;
    b
}

fn chains() -> Buf {
    let mut b = Vec::new();
    let mut r = Rng(13);
    for c in 0..5 {
        let at = c as f32 * 0.3 + 0.1 * r.next().abs();
        for i in 0..6 {
            let f = 2800.0 + 1600.0 * r.next();
            mix(&mut b, &reson(&noise(0.014, 400 + c * 10 + i, |t| (1.0 - t).powi(2)), |_| f, 700.0), at + i as f32 * 0.034, 0.7);
        }
        mix(&mut b, &bell(1500.0 + 300.0 * r.next(), 0.3, 9.0, &GLASS), at, 0.18);
    }
    reverb(&b, 0.9, 0.3)
}

fn drip() -> Buf {
    let mut b = tone(0.2, Wave::Sine, |t| 1500.0 - 700.0 * t, pluck(3.0));
    mix(&mut b, &noise(0.01, 2, |t| 1.0 - t), 0.0, 0.3);
    reverb(&b, 1.4, 0.45)
}

fn crunch(seed: u32) -> Buf {
    let mut b = reson(&noise(0.04, seed, |t| (1.0 - t).powi(2)), |_| 700.0, 600.0);
    mix(&mut b, &tone(0.12, Wave::Sine, |t| 110.0 - 50.0 * t, pluck(2.0)), 0.0, 0.5);
    let mut r = Rng(seed * 7 + 1);
    for i in 0..34 {
        let at = 0.01 + 0.2 * (r.next() * 0.5 + 0.5).powf(1.4);
        let f = 1400.0 + 3600.0 * (r.next() * 0.5 + 0.5);
        mix(&mut b, &reson(&noise(0.008, seed * 100 + i, |t| (1.0 - t).powi(2)), |_| f, 1100.0), at, 0.6 * (0.5 + 0.5 * r.next().abs()));
    }
    for i in 0..22 {
        let at = 0.26 + 0.26 * (r.next() * 0.5 + 0.5);
        let f = 900.0 + 2400.0 * (r.next() * 0.5 + 0.5);
        mix(&mut b, &reson(&noise(0.01, seed * 200 + i, |t| (1.0 - t).powi(2)), |_| f, 900.0), at, 0.38);
    }
    drive(&b, 1.5)
}

fn slot() -> Buf {
    let mut b = reson(&noise(0.7, 23, |t| swell(t) * (0.55 + 0.45 * (t * 60.0).sin().abs())), |t| 1900.0 - 1000.0 * t, 550.0);
    mix(&mut b, &bell(520.0, 0.6, 5.0, &IRON), 0.68, 0.7);
    mix(&mut b, &tone(0.2, Wave::Sine, |t| 100.0 - 40.0 * t, pluck(1.6)), 0.68, 0.8);
    reverb(&b, 0.7, 0.25)
}

fn thud() -> Buf {
    let mut b = tone(0.5, Wave::Sine, |t| 82.0 - 40.0 * t, pluck(1.4));
    for x in b.iter_mut() {
        *x *= 0.3;
    }
    mix(&mut b, &reson(&noise(0.3, 9, |t| (1.0 - t).powi(2)), |_| 380.0, 500.0), 0.0, 3.0);
    let mut r = Rng(44);
    for i in 0..26 {
        let at = 0.03 + 0.45 * (r.next() * 0.5 + 0.5);
        let f = 3200.0 + 2800.0 * r.next().abs();
        mix(&mut b, &reson(&noise(0.012, 70 + i, |t| (1.0 - t).powi(2)), |_| f, 1500.0), at, 0.14);
    }
    b
}

fn dust() -> Buf {
    let mut b = Vec::new();
    let mut r = Rng(61);
    for i in 0..40 {
        let at = 1.4 * (r.next() * 0.5 + 0.5).powf(1.3);
        let f = 3500.0 + 3000.0 * r.next().abs();
        mix(&mut b, &reson(&noise(0.02, 90 + i, |t| (1.0 - t).powi(2)), |_| f, 2000.0), at, 0.2 * (1.0 - at / 1.6));
    }
    b
}

fn lift() -> Buf {
    let mut b = reson(&noise(1.2, 15, |t| swell(t) * (0.35 + 0.65 * (t * 38.0).sin().abs())), |t| 650.0 + 400.0 * t, 260.0);
    mix(&mut b, &bell(2300.0, 0.4, 8.0, &GLASS), 0.1, 0.5);
    mix(&mut b, &bell(1900.0, 0.4, 8.0, &GLASS), 0.52, 0.4);
    mix(&mut b, &reson(&noise(1.0, 16, swell), |t| 300.0 + 1100.0 * t, 500.0), 0.2, 0.7);
    b
}

fn whoosh() -> Buf {
    reson(&noise(1.4, 27, swell), |t| 350.0 + 1100.0 * (t * 3.14).sin(), 450.0)
}

fn creak() -> Buf {
    let secs = 2.8;
    let mut r = Rng(3);
    let jitter: Vec<f32> = (0..64).map(|_| 0.5 + 0.5 * r.next().abs()).collect();
    let raw = tone(secs, Wave::Saw, |t| 78.0 + 70.0 * (t * 2.6).sin().abs() + 18.0 * t, |t| swell(t) * jitter[((t * 63.0) as usize).min(63)]);
    let mut o = reson(&raw, |t| 650.0 - 260.0 * t, 160.0);
    mix(&mut o, &reson(&raw, |_| 1500.0, 260.0), 0.0, 0.35);
    reverb(&drive(&o, 2.0), 1.2, 0.3)
}

fn snore() -> Buf {
    let breath = |secs: f32, seed: u32, f0: f32, rise: bool| {
        let n = noise(secs, seed, move |t| {
            let env = if rise { (t * 1.5).min(1.0) * (1.0 - t).powf(0.5) } else { (t * 8.0).min(1.0) * (1.0 - t).powf(0.9) };
            env * (0.5 + 0.5 * (t * secs * TAU * 24.0).sin())
        });
        let mut o = reson(&n, move |t| f0 + 60.0 * t, 150.0);
        mix(&mut o, &tone(secs, Wave::Saw, move |t| f0 * 0.22 * (1.0 - 0.1 * t), move |t| 0.25 * (t * 6.0).min(1.0) * (1.0 - t) * (0.6 + 0.4 * (t * secs * TAU * 22.0).sin())), 0.0, 1.0);
        o
    };
    let mut b = breath(1.35, 3, 240.0, true);
    mix(&mut b, &breath(1.5, 4, 180.0, false), 1.4, 1.0);
    mix(&mut b, &reson(&noise(0.12, 5, |t| (1.0 - t).powi(2)), |_| 900.0, 500.0), 2.7, 0.5);
    reverb(&soften(&b, 700.0), 0.7, 0.2)
}

fn wind() -> Buf {
    let secs = 8.0;
    let tail = 1.0;
    let total = secs + tail;
    let f = |t: f32| t * total / secs;            // position in the loop, 0 to 1
    let n = noise(total, 71, |_| 1.0);
    let mut b = reson(&n, |t| 380.0 + 260.0 * (f(t) * TAU * 2.0).sin(), 420.0);
    for (i, v) in b.iter_mut().enumerate() {
        *v *= 0.65 + 0.35 * ((i as f32 / SR / secs) * TAU * 3.0).sin();
    }
    mix(&mut b, &reson(&noise(total, 72, |_| 1.0), |t| 1900.0 + 500.0 * (f(t) * TAU).sin(), 160.0), 0.0, 0.18);
    looped(b, secs)
}

fn cell() -> Buf {
    let secs = 10.0;
    let tail = 1.0;
    let total = secs + tail;
    let mut b = tone(total, Wave::Sine, |_| 55.0, |_| 0.5);
    mix(&mut b, &tone(total, Wave::Sine, |_| 82.6, |_| 0.3), 0.0, 1.0);
    mix(&mut b, &tone(total, Wave::Sine, |_| 55.4, |_| 0.35), 0.0, 1.0);
    mix(&mut b, &reson(&noise(total, 91, |_| 1.0), |_| 260.0, 380.0), 0.0, 0.3);
    mix(&mut b, &drip(), 2.0, 0.5);
    mix(&mut b, &drip(), 6.4, 0.4);
    mix(&mut b, &chains(), 8.2, 0.2);
    looped(b, secs)
}

/// Silent Night, in the minor, for a cell. 6/8, slow.
fn carol() -> Buf {
    const TUNE: &[(f32, f32)] = &[
        (67., 1.5), (69., 0.5), (67., 1.), (64., 3.), (67., 1.5), (69., 0.5), (67., 1.), (64., 3.), (74., 2.), (74., 1.), (71., 3.), (72., 2.), (72., 1.), (67., 3.),
        (69., 2.), (69., 1.), (72., 1.5), (71., 0.5), (69., 1.), (67., 1.5), (69., 0.5), (67., 1.), (64., 3.), (74., 2.), (74., 1.), (77., 1.5), (74., 0.5), (71., 1.), (72., 3.), (76., 3.),
        (72., 1.), (67., 1.), (64., 1.), (67., 1.5), (65., 0.5), (62., 1.), (60., 6.),
    ];
    let minor = |n: f32| match (n as i32).rem_euclid(12) { 4 => n - 1.0, 9 => n - 1.0, 11 => n - 1.0, _ => n };
    let bpm = 62.0;
    let beat = 60.0 / bpm;
    let total_beats: f32 = TUNE.iter().map(|t| t.1).sum();
    let len = total_beats * beat;
    let mut out: Buf = vec![0.0; (len * SR) as usize];
    let mut at = 0.0;
    for &(n, d) in TUNE {
        let nn = minor(n);
        let secs = d * beat * 1.1;
        let mut r = Rng((n * 13.0 + at * 7.0) as u32 + 1);
        let sour = 0.18 * r.next();
        let mut b = bell(note(nn + sour), secs.max(1.4), 2.4, &GLASS);
        mix(&mut b, &tone(secs, Wave::Sine, |t| note(nn - 12.0 + sour) * vib(t, 4.0 * secs, 0.012), swell), 0.0, 0.7);
        mix(&mut out, &b, at * beat, 0.5);
        at += d;
    }
    // the chords underneath: C minor, F minor, G, round and round
    let chords: [[f32; 3]; 5] = [[48., 51., 55.], [48., 51., 55.], [53., 56., 60.], [55., 59., 62.], [48., 51., 55.]];
    let phrases = (total_beats / 6.0).ceil() as usize;
    for p in 0..phrases {
        let c = chords[[0, 0, 4, 3, 2, 0, 2, 0, 3, 1, 0, 0][p % 12].min(4)];
        let at = p as f32 * 6.0 * beat;
        for n in c {
            mix(&mut out, &tone(6.0 * beat, Wave::Sine, |t| note(n - 12.0) * vib(t, 3.0, 0.006), |t| (t * 8.0).min(1.0) * ((1.0 - t) * 4.0).min(1.0) * 0.4), at, 0.55);
            mix(&mut out, &tone(6.0 * beat, Wave::Sine, |_| note(n - 12.0) * 2.004, |t| swell(t) * 0.18), at, 0.5);
        }
        mix(&mut out, &tone(6.0 * beat, Wave::Saw, |_| note(c[0] - 24.0), |t| swell(t) * 0.22), at, 0.6);
        mix(&mut out, &soften(&bell(note(c[0] - 12.0), 3.2, 1.2, &IRON), 900.0), at, 0.5);
        if p % 2 == 1 {
            mix(&mut out, &drive(&tone(0.9, Wave::Sine, |t| 52.0 - 14.0 * t, pluck(1.2)), 3.0), at, 0.8);
        }
        if p % 2 == 0 {
            mix(&mut out, &reson(&noise(4.0 * beat, 500 + p as u32, |t| swell(t) * 0.4), |t| 2600.0 + 800.0 * t, 700.0), at + beat, 0.12);
        }
    }
    let long = reverb(&out, 3.5, 0.55);
    let n = out.len();
    let mut res = long[..n].to_vec();
    for (i, x) in long[n..].iter().enumerate() {
        res[i % n] += x;
    }
    res
}

pub fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));
    add("santa_snore", snore());
    add("santa_creak", creak());
    add("santa_step", footstep(21, 1.0));
    add("santa_step_2", footstep(33, 0.9));
    add("santa_crash", crash());
    add("santa_roar", roar());
    let mut hh = ho(0.9, 0.8);
    mix(&mut hh, &ho(0.82, 0.8), 0.95, 1.0);
    mix(&mut hh, &ho(0.7, 1.2), 1.9, 1.0);
    add("santa_hohoho", hh);
    add("santa_grunt", drive(&reson(&tone(0.45, Wave::Saw, |t| 98.0 - 26.0 * t, pluck(0.9)), |_| 560.0, 220.0), 2.5));
    add("santa_lift", lift());
    add("santa_whoosh", whoosh());
    add("santa_bars", bars());
    add("santa_keys", keys());
    add("santa_chains", chains());
    add("santa_drip", drip());
    for i in 0..3 {
        add(&format!("santa_crunch_{i}"), crunch(3 + i));
    }
    add("santa_slot", slot());
    add("santa_thud", thud());
    add("santa_dust", dust());
    add("music_santa_wind", wind());
    add("music_santa_cell", cell());
    add("music_dungeon", carol());
    v
}
