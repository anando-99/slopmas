//! The loud and stupid sounds: booms, airhorns, pipes, tiny violins and Kevin.
use crate::{Buf, Rng, Wave, drive, fart, mix, noise, note, pluck, reson, reverb, swell, tone, vib};
use std::f32::consts::{PI, TAU};

fn horn(secs: f32) -> Buf {
    let mut out = Vec::new();
    for (k, f) in [466.0, 471.0, 587.0, 702.0].iter().enumerate() {
        mix(&mut out, &tone(secs, Wave::Saw, |t| f * (1.0 - 0.06 * (-t * 30.0).exp()) * (1.0 - 0.03 * t * t), swell), 0.0, 0.4 - 0.05 * k as f32);
    }
    drive(&out, 4.0)
}

/// Struck metal: partials that don't agree with each other.
fn clang(secs: f32, base: f32, hard: f32) -> Buf {
    let mut out = noise(0.02, 7, |t| 1.0 - t);
    for (k, r) in [1.0, 1.51, 2.09, 2.76, 3.57, 5.4, 6.8, 8.93, 11.3].iter().enumerate() {
        let fall = 2.0 + k as f32 * hard;
        mix(&mut out, &tone(secs, Wave::Sine, |_| base * r, |t| (-t * fall).exp() * (1.0 - t) * (1.0 + 0.3 * (t * TAU * (5.0 + k as f32)).sin())), 0.0, 0.5 / (1.0 + 0.25 * k as f32));
    }
    out
}

/// Many silly people at once.
fn crowd(n: u32, secs: f32, seed: u32, freq: impl Fn(f32, f32) -> f32, mouth: f32, amp: impl Fn(f32, f32) -> f32) -> Buf {
    let mut out = Vec::new();
    let mut r = Rng(seed);
    for _ in 0..n {
        let (base, shift, late) = (1.0 + 0.45 * r.next(), r.next(), 0.1 * r.next().abs());
        let raw = tone(secs, Wave::Saw, |t| freq(t, base) * vib(t, 6.0 * secs, 0.02), |t| amp(t, shift) * swell(t));
        mix(&mut out, &reson(&raw, |_| mouth * (1.0 + 0.2 * shift), 170.0), late, 0.5);
        mix(&mut out, &reson(&raw, |_| mouth * 2.1, 300.0), late, 0.2);
    }
    reverb(&out, 0.8, 0.3)
}

fn giggle(base: f32, n: usize, seed: u32) -> Buf {
    let mut out = Vec::new();
    let mut r = Rng(seed);
    for i in 0..n {
        let f = base * (1.0 + 0.12 * r.next()) * (1.25 - 0.4 * i as f32 / n as f32);
        let raw = tone(0.085, Wave::Saw, |t| f * (1.2 - 0.35 * t), pluck(0.8));
        mix(&mut out, &reson(&raw, |_| 1050.0, 200.0), i as f32 * 0.105, 1.0);
        mix(&mut out, &reson(&raw, |_| 2700.0, 320.0), i as f32 * 0.105, 0.5);
    }
    out
}

fn phrase(notes: &[(f32, f32)], gap: f32, voice: impl Fn(f32, f32) -> Buf) -> Buf {
    let (mut out, mut at) = (Vec::new(), 0.0);
    for &(n, d) in notes {
        mix(&mut out, &voice(note(n), d), at, 1.0);
        at += d * gap;
    }
    out
}

fn honk(f: f32, secs: f32) -> Buf {
    let raw = tone(secs, Wave::Saw, |t| f * (1.0 + 0.18 * (t * PI).sin()) * vib(t, 2.0, 0.02), swell);
    let mut o = reson(&raw, |t| 900.0 + 250.0 * (t * PI).sin(), 130.0);
    mix(&mut o, &reson(&raw, |_| 1900.0, 250.0), 0.0, 0.7);
    drive(&o, 3.0)
}

pub fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));

    let mut boom = tone(1.5, Wave::Sine, |t| 48.0 + 75.0 * (-t * 22.0).exp(), |t| (t * 400.0).min(1.0) * (-t * 4.0).exp());
    mix(&mut boom, &reson(&noise(0.25, 5, |t| (1.0 - t).powi(3)), |_| 170.0, 160.0), 0.0, 2.0);
    add("boom", reverb(&drive(&boom, 5.0), 1.4, 0.35));

    let mut air = horn(0.13);
    mix(&mut air, &horn(0.13), 0.17, 1.0);
    mix(&mut air, &horn(0.13), 0.34, 1.0);
    mix(&mut air, &horn(0.85), 0.51, 1.0);
    add("airhorn", reverb(&air, 0.5, 0.15));

    let mut pipe = clang(2.4, 415.0, 0.9);
    mix(&mut pipe, &clang(1.4, 432.0, 1.4), 0.19, 0.55);
    mix(&mut pipe, &clang(0.9, 423.0, 2.0), 0.31, 0.35);
    mix(&mut pipe, &clang(0.6, 428.0, 2.5), 0.39, 0.2);
    add("pipe", reverb(&drive(&pipe, 1.6), 1.6, 0.35));

    add("violin", {
        let sad = [(76., 0.5), (75., 0.3), (76., 0.3), (72., 0.6), (71., 0.3), (69., 1.3)];
        let raw = phrase(&sad, 0.95, |f, d| tone(d, Wave::Saw, |t| f * (1.0 - 0.05 * (-t * 18.0).exp()) * vib(t, d * 6.5, 0.02), |t| (t * 6.0).min(1.0) * ((1.0 - t) * 6.0).min(1.0)));
        let mut o = reson(&raw, |_| 1100.0, 500.0);
        mix(&mut o, &reson(&raw, |_| 3000.0, 900.0), 0.0, 0.6);
        reverb(&o, 1.2, 0.35)
    });
    add("scratch", {
        let raw = noise(0.55, 33, |t| swell(t) * (t * PI * 3.0).sin().abs().sqrt());
        let mut o = reson(&raw, |t| 700.0 + 2600.0 * (t * PI * 3.0).sin().abs(), 300.0);
        mix(&mut o, &tone(0.55, Wave::Saw, |t| 90.0 + 700.0 * (t * PI * 3.0).sin().abs(), |t| swell(t) * 0.3), 0.0, 0.25);
        drive(&o, 4.0)
    });
    add("giggle", giggle(520.0, 9, 61));
    add("evil_giggle", reverb(&giggle(390.0, 15, 62), 0.9, 0.3));
    add("cry", {
        let raw = tone(1.5, Wave::Saw, |t| (620.0 - 190.0 * ((t * 4.0).fract())) * vib(t, 11.0, 0.05), |t| swell((t * 4.0).fract()) * (1.0 - 0.4 * t));
        let mut o = reson(&raw, |t| 800.0 + 350.0 * ((t * 4.0).fract() * PI).sin(), 180.0);
        mix(&mut o, &reson(&raw, |_| 2500.0, 350.0), 0.0, 0.4);
        o
    });
    add("honk", {
        let mut h = honk(340.0, 0.17);
        mix(&mut h, &honk(325.0, 0.26), 0.22, 1.0);
        h
    });
    add("laugh", crowd(16, 1.9, 71, |t, b| 210.0 * b * (1.15 - 0.3 * t) * (1.0 + 0.1 * (t * TAU * 9.0).sin()), 760.0, |t, s| (0.5 + 0.5 * (t * TAU * (8.5 + s) + s * 3.0).sin()).powi(2) * (1.0 - t).sqrt()));
    add("yay", crowd(18, 1.5, 72, |t, b| 330.0 * b * (1.0 + 0.5 * (t * PI).sin()), 640.0, |t, _| (1.0 - t).sqrt()));
    add("aww", crowd(14, 1.5, 73, |t, b| 290.0 * b * (1.1 - 0.35 * t), 620.0, |t, _| (t * PI).sin()));
    add("boo", crowd(16, 1.8, 74, |t, b| 170.0 * b * (1.0 - 0.2 * t), 330.0, |t, _| (t * PI).sin().sqrt()));
    add("gasp", reson(&noise(0.5, 75, |t| (t * 1.2).min(1.0) * ((1.0 - t) * 14.0).min(1.0)), |t| 900.0 + 1500.0 * t, 500.0));

    let mut bonk = tone(0.22, Wave::Sine, |t| 640.0 - 250.0 * t, pluck(3.0));
    mix(&mut bonk, &tone(0.12, Wave::Sine, |_| 1710.0, pluck(5.0)), 0.0, 0.6);
    mix(&mut bonk, &tone(0.5, Wave::Kazoo, |t| 210.0 * (1.0 + 0.5 * (1.0 - t) * (t * TAU * 9.0).sin()), pluck(1.6)), 0.07, 0.5);
    add("bonk", bonk);
    add("bananaslip", {
        let mut s = tone(0.55, Wave::Sine, |t| 450.0 + 1500.0 * t * t, swell);
        mix(&mut s, &tone(0.4, Wave::Sine, |t| 1900.0 - 1650.0 * t, swell), 0.5, 1.0);
        mix(&mut s, &tone(0.4, Wave::Sine, |t| 120.0 - 70.0 * t, pluck(1.2)), 0.9, 1.4);
        mix(&mut s, &fart(0.5, 70.0, 88), 1.05, 0.9);
        s
    });
    let mut cash = Vec::new();
    for (i, f) in [2100.0, 2640.0].iter().enumerate() {
        mix(&mut cash, &clang(0.6, *f, 2.0), 0.09 * i as f32, 0.6);
    }
    add("cash", cash);
    add("error", phrase(&[(64., 0.16), (57., 0.34)], 1.0, |f, d| tone(d, Wave::Square, |_| f, pluck(0.9))));
    add("nope", phrase(&[(51., 0.22), (45., 0.5)], 1.0, |f, d| tone(d, Wave::Kazoo, |t| f * vib(t, 3.0, 0.02), swell)));
    add("glitch", {
        let mut r = Rng(91);
        let steps: Vec<f32> = (0..24).map(|_| 200.0 + 2200.0 * r.next().abs()).collect();
        tone(0.7, Wave::Square, |t| steps[((t * 24.0) as usize).min(23)], |t| if (t * 37.0).fract() < 0.7 { swell(t) } else { 0.0 })
    });
    add("ui_tick", tone(0.04, Wave::Sine, |_| 1500.0, pluck(2.0)));
    add("ui_click", {
        let mut b = tone(0.09, Wave::Kazoo, |t| 500.0 + 500.0 * t, pluck(1.0));
        mix(&mut b, &noise(0.015, 3, |t| 1.0 - t), 0.0, 0.5);
        b
    });
    add("type", reson(&noise(0.03, 13, |t| (1.0 - t).powi(2)), |_| 2300.0, 900.0));
    for i in 0..8 {
        let n = [72., 74., 76., 79., 81., 84., 88., 91.][i];
        let mut b = tone(0.4, Wave::Sine, |_| note(n), pluck(2.5));
        mix(&mut b, &tone(0.3, Wave::Square, |_| note(n + 12.0), pluck(4.0)), 0.0, 0.18);
        add(&format!("combo_{i}"), reverb(&b, 0.5, 0.2));
    }
    let choir = |chord: &[f32], bend: f32| {
        let mut o = Vec::new();
        for (k, n) in chord.iter().enumerate() {
            let raw = tone(1.6, Wave::Saw, |t| note(*n) * (1.0 + bend * t) * vib(t, 8.0 + k as f32, 0.008), |t| (t * 8.0).min(1.0) * (1.0 - t));
            mix(&mut o, &reson(&raw, |_| 730.0, 120.0), 0.0, 0.5);
            mix(&mut o, &reson(&raw, |_| 1150.0, 160.0), 0.0, 0.4);
        }
        reverb(&o, 2.0, 0.5)
    };
    add("aura_up", choir(&[60., 64., 67., 72., 76.], 0.0));
    add("aura_down", choir(&[48., 51., 54., 57., 60.], -0.12));
    add("dun", {
        let hit = |n: f32, d: f32| {
            let mut o = Vec::new();
            for k in [0., 3., 6., -12.] {
                let raw = tone(d, Wave::Saw, |_| note(n + k), pluck(0.7));
                mix(&mut o, &reson(&raw, |_| 600.0, 500.0), 0.0, 0.7);
            }
            o
        };
        let mut o = hit(57., 0.3);
        mix(&mut o, &hit(54., 0.3), 0.32, 1.0);
        mix(&mut o, &hit(51., 1.5), 0.64, 1.3);
        reverb(&drive(&o, 2.5), 1.4, 0.35)
    });
    add("rimshot", {
        let drum = |f: f32, s: u32| {
            let mut d = tone(0.16, Wave::Sine, |t| f * (1.0 - 0.3 * t), pluck(1.8));
            mix(&mut d, &noise(0.06, s, |t| (1.0 - t).powi(2)), 0.0, 0.35);
            d
        };
        let mut o = drum(210.0, 1);
        mix(&mut o, &drum(140.0, 2), 0.18, 1.0);
        mix(&mut o, &reson(&noise(0.9, 3, |t| (1.0 - t).powi(3)), |_| 7500.0, 4000.0), 0.45, 1.6);
        o
    });
    add("flush", {
        let mut o = reson(&noise(1.6, 44, |t| swell(t) * (1.0 - 0.5 * t)), |t| 500.0 + 900.0 * (t * PI).sin() - 250.0 * t, 450.0);
        mix(&mut o, &tone(0.7, Wave::Sine, |t| 260.0 * vib(t, 9.0, 0.3) - 120.0 * t, swell), 1.0, 0.12);
        o
    });
    add("rocket", {
        let mut o = reson(&noise(1.5, 45, |t| (t * 12.0).min(1.0) * (1.0 - t)), |t| 300.0 + 900.0 * t, 500.0);
        mix(&mut o, &tone(1.4, Wave::Sine, |t| 500.0 + 1900.0 * t, |t| swell(t) * 0.4), 0.0, 0.25);
        drive(&o, 4.0)
    });
    add("explosion", {
        let mut o = reson(&noise(1.4, 46, |t| (-t * 5.0).exp()), |t| 220.0 - 130.0 * t, 260.0);
        mix(&mut o, &tone(1.0, Wave::Sine, |t| 90.0 * (1.0 - 0.6 * t), |t| (-t * 4.0).exp()), 0.0, 0.5);
        reverb(&drive(&o, 8.0), 1.2, 0.3)
    });
    add("bell", reverb(&clang(1.6, 880.0, 0.8), 0.8, 0.2));
    add("whale", reverb(&tone(2.6, Wave::Sine, |t| 190.0 + 130.0 * (t * 7.0).sin() * (1.0 - t) + 60.0 * t, swell), 2.4, 0.6));
    add("quack", {
        let raw = tone(0.2, Wave::Saw, |t| 290.0 * (1.15 - 0.35 * t), swell);
        drive(&reson(&raw, |t| 1500.0 - 600.0 * t, 200.0), 3.0)
    });
    add("chicken", {
        let raw = tone(0.75, Wave::Saw, |t| 520.0 + 620.0 * (t * PI).sin() + 60.0 * (t * 90.0).sin(), swell);
        let mut o = reson(&raw, |_| 1400.0, 260.0);
        mix(&mut o, &reson(&raw, |_| 3100.0, 500.0), 0.0, 0.6);
        o
    });
    add("slurp", reson(&noise(0.8, 47, |t| swell(t) * (0.4 + 0.6 * (t * 190.0).sin().abs())), |t| 600.0 + 2400.0 * t, 260.0));
    add("power_down", tone(1.2, Wave::Saw, |t| 420.0 * (1.0 - t).powi(2) + 25.0, |t| swell(t) * (1.0 - 0.6 * t)));
    add("gravity", reverb(&tone(1.1, Wave::Sine, |t| 220.0 + 700.0 * t * t * vib(t, 14.0, 0.25), swell), 1.0, 0.3));
    add("fish_song", phrase(&[(64., 0.22), (64., 0.22), (64., 0.44), (64., 0.22), (64., 0.22), (64., 0.44), (64., 0.22), (67., 0.22), (60., 0.33), (62., 0.11), (64., 0.7)], 1.0, |f, d| fart(d * 0.95, f * 0.33, 48)));
    add("sad_fart", fart(1.3, 120.0, 49));
    add("pickaxe", clang(0.35, 1250.0, 3.0));
    v
}
