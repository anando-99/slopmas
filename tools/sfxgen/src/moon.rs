//! The moon trip: tape measures, packing tape, a muffled Kevin, a box being thrown at the Moon, and Moon Branch muzak.
use crate::{drive, mix, noise, note, pluck, reson, reverb, swell, tone, vib, Buf, Rng, Wave, SR};
use std::f32::consts::TAU;

/// Many short ticks that speed up or slow down: a tape measure, a ticket printer, a zip.
fn ratchet(n: usize, from: f32, to: f32, centre: f32, seed: u32) -> Buf {
    let mut out = Vec::new();
    let mut at = 0.0;
    for i in 0..n {
        let k = i as f32 / n as f32;
        mix(&mut out, &reson(&noise(0.012, seed + i as u32, |t| (1.0 - t).powi(2)), |_| centre * (1.0 + 0.1 * (i % 3) as f32), 700.0), at, 0.8);
        at += from + (to - from) * k;
    }
    out
}

fn giggle_far(base: f32, n: usize, seed: u32) -> Buf {
    let mut out = Vec::new();
    let mut r = Rng(seed);
    for i in 0..n {
        let f = base * (1.0 + 0.1 * r.next()) * (1.25 - 0.4 * i as f32 / n as f32);
        let raw = tone(0.09, Wave::Saw, |t| f * (1.2 - 0.35 * t), pluck(0.8));
        mix(&mut out, &reson(&raw, |_| 520.0, 160.0), i as f32 * 0.11, 1.0);
    }
    out
}

fn bell(n: f32, secs: f32) -> Buf {
    let f = note(n);
    let mut b = tone(secs, Wave::Sine, |_| f, pluck(2.6));
    mix(&mut b, &tone(secs * 0.5, Wave::Sine, |_| f * 2.0, pluck(3.5)), 0.0, 0.3);
    mix(&mut b, &tone(secs * 0.2, Wave::Sine, |_| f * 5.4, pluck(5.0)), 0.0, 0.1);
    b
}

fn pad(n: f32, secs: f32) -> Buf {
    let f = note(n);
    let mut b = tone(secs, Wave::Sine, |t| f * vib(t, 4.0 * secs, 0.006), |t| swell(t).min(1.0) * 0.8);
    mix(&mut b, &tone(secs, Wave::Sine, |_| f * 2.003, swell), 0.0, 0.18);
    b
}

/// An original waltz for a Moon with a front desk. 3/4, three chords, a tune that never quite resolves.
fn muzak() -> Buf {
    let beat = 60.0 / 104.0;
    let chords: [(f32, [f32; 3]); 8] = [(48., [64., 67., 72.]), (48., [64., 67., 72.]), (45., [64., 69., 72.]), (45., [64., 69., 72.]),
        (41., [65., 69., 72.]), (41., [65., 69., 72.]), (43., [62., 67., 71.]), (43., [62., 67., 71.])];
    let tune: [&[(f32, f32)]; 8] = [&[(76., 1.), (79., 1.), (76., 1.)], &[(74., 2.), (72., 1.)], &[(72., 1.), (76., 1.), (81., 1.)], &[(79., 3.)],
        &[(77., 1.), (76., 1.), (74., 1.)], &[(72., 1.), (74., 1.), (77., 1.)], &[(79., 1.5), (78., 0.5), (79., 1.)], &[(74., 2.), (0., 1.)]];
    let mut out = Vec::new();
    for round in 0..2 {
        for (bar, (root, tones)) in chords.iter().enumerate() {
            let at0 = (round * 8 + bar) as f32 * 3.0 * beat;
            mix(&mut out, &pad(*root, 0.9 * beat), at0, 0.9);
            for (i, t) in tones.iter().enumerate() {
                mix(&mut out, &pad(*t - 12.0, 0.5 * beat), at0 + (1 + i % 2) as f32 * beat, 0.32);
            }
            let mut at = at0;
            for &(n, d) in tune[bar] {
                if n > 0.0 {
                    let shift = if round == 1 && bar % 2 == 1 { 12.0 } else { 0.0 };
                    mix(&mut out, &bell(n + shift * 0.0, d * beat * 1.4), at, 0.55);
                }
                at += d * beat;
            }
            mix(&mut out, &bell(tones[(bar + round) % 3] + 12.0, 0.5), at0 + 2.5 * beat, 0.2);
        }
    }
    out
}

pub fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));

    let mut tm = ratchet(34, 0.05, 0.012, 2300.0, 801);
    mix(&mut tm, &reson(&noise(0.07, 9, |t| (1.0 - t).powi(2)), |_| 320.0, 200.0), 0.86, 1.2);
    add("m_tape_measure", tm);

    let rip = noise(0.75, 5, |t| (t * 12.0).min(1.0) * (1.0 - t).powf(0.6) * (0.55 + 0.45 * (t * 95.0).sin().abs()));
    let mut rip = reson(&rip, |t| 3600.0 - 1700.0 * t, 1600.0);
    mix(&mut rip, &reson(&noise(0.05, 4, |t| 1.0 - t), |_| 900.0, 500.0), 0.0, 0.8);
    add("m_tape_rip", rip);

    let mut label = tone(0.18, Wave::Sine, |t| 190.0 - 100.0 * t, pluck(2.2));
    mix(&mut label, &reson(&noise(0.1, 17, |t| (1.0 - t).powi(3)), |_| 1800.0, 1200.0), 0.0, 0.9);
    add("m_label", label);

    let mut bump = tone(0.3, Wave::Sine, |t| 78.0 - 36.0 * t, pluck(2.6));
    mix(&mut bump, &reson(&noise(0.1, 23, |t| (1.0 - t).powi(3)), |_| 260.0, 220.0), 0.0, 0.7);
    add("m_bump", bump);

    add("m_giggle_muffled", giggle_far(300.0, 8, 61));

    let mut r = Rng(71);
    let wobble: Vec<f32> = (0..16).map(|_| 1.0 + 0.2 * r.next()).collect();
    let creak = tone(0.8, Wave::Saw, |t| 120.0 * wobble[((t * 15.0) as usize).min(15)] * (1.0 + 0.5 * t), |t| swell(t) * 0.8);
    add("m_creak", reson(&creak, |t| 700.0 + 900.0 * (t * 2.5).sin().abs(), 140.0));

    let mut slam = tone(0.4, Wave::Sine, |t| 130.0 - 90.0 * t, pluck(2.2));
    mix(&mut slam, &reson(&noise(0.2, 31, |t| (1.0 - t).powi(3)), |_| 1400.0, 1000.0), 0.0, 1.1);
    add("m_slam", slam);

    let mut launch = reson(&noise(1.9, 41, |t| swell(t) * (0.3 + t)), |t| 160.0 + 2800.0 * t * t, 400.0);
    mix(&mut launch, &tone(1.6, Wave::Sine, |t| 42.0 + 40.0 * (-t * 5.0).exp(), |t| (t * 50.0).min(1.0) * (1.0 - t).powf(0.8)), 0.0, 1.6);
    add("m_launch", reverb(&drive(&launch, 3.0), 0.6, 0.2));

    let mut thud = tone(0.6, Wave::Sine, |t| 90.0 - 55.0 * t, pluck(1.8));
    mix(&mut thud, &reson(&noise(0.5, 51, |t| (1.0 - t).powi(2)), |_| 240.0, 300.0), 0.0, 0.8);
    add("m_thud", thud);

    let mut gulp = tone(0.55, Wave::Saw, |t| 260.0 * (1.0 - 0.75 * (t * 3.2).min(1.0)) + 140.0 * t * t, swell);
    gulp = reson(&gulp, |t| 450.0 + 900.0 * (1.0 - t), 200.0);
    add("m_gulp", gulp);

    add("m_ticket", ratchet(22, 0.022, 0.016, 3000.0, 901));

    let mut cat = tone(0.5, Wave::Square, |t| 520.0 * (-t * 3.0).exp() + 90.0, pluck(2.4));
    mix(&mut cat, &reson(&noise(0.6, 81, |t| swell(t) * (1.0 - t)), |t| 600.0 + 2400.0 * t, 500.0), 0.12, 0.8);
    add("m_catapult", cat);

    let mut ding = bell(100.0, 1.2);
    mix(&mut ding, &bell(88.0, 1.0), 0.0, 0.5);
    add("m_ding", ding);

    let mut space = Vec::new();
    for (i, f) in [110.0f32, 111.6, 164.4].iter().enumerate() {
        mix(&mut space, &tone(3.4, Wave::Sine, |t| f * vib(t, 2.0, 0.004), |t| (t * 3.0).min(1.0) * ((1.0 - t) * 3.0).min(1.0) * 0.5), 0.0, 0.5 - 0.1 * i as f32);
    }
    mix(&mut space, &reson(&noise(3.4, 91, |t| (t * 3.0).min(1.0) * ((1.0 - t) * 3.0).min(1.0)), |t| 500.0 + 700.0 * (t * 3.0).sin(), 600.0), 0.0, 0.18);
    add("m_space", space);

    let mut fine = Vec::new();
    for (i, n) in [67.0f32, 65.0, 63.0, 60.0].iter().enumerate() {
        mix(&mut fine, &tone(0.3, Wave::Saw, |t| note(*n) * (1.0 - 0.05 * t) * vib(t, 6.0, 0.02), swell), i as f32 * 0.24, 0.6);
    }
    add("m_fine", reson(&fine, |_| 900.0, 700.0));

    add("music_moon", muzak());
    let _ = (TAU, SR);
    v
}
