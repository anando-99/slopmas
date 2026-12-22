//! Living gifts: four squeaky voices for presents, plus the cymbal, drone, nutcracker, vacuum and the fights.
use crate::{Buf, Rng, Wave, drive, mix, noise, note, pluck, reson, reverb, swell, tone, vib};

/// One gibberish syllable in a voice: base pitch, two mouth shapes, a buzz wave and a wobble.
fn syl(voice: usize, i: usize) -> Buf {
    let shapes = [(730., 1090.), (270., 2290.), (530., 1840.), (570., 840.), (300., 870.), (660., 1720.), (490., 1350.), (440., 1020.)];
    let a = shapes[(i * 3 + voice) % 8];
    let b = shapes[(i * 5 + 2 * voice + 1) % 8];
    let (hz, w, wob, secs) = match voice {
        0 => (420.0, Wave::Kazoo, 0.02, 0.09),   // squeaky
        1 => (95.0, Wave::Saw, 0.01, 0.14),      // gruff
        2 => (170.0, Wave::Square, 0.0, 0.1),    // flat office robot
        _ => (250.0, Wave::Saw, 0.07, 0.13),     // wobbly
    };
    let raw = tone(secs, w, |t| hz * (1.08 - 0.2 * t + 0.1 * i as f32 / 4.0) * vib(t, 9.0, wob), swell);
    let mut out = reson(&raw, |t| a.0 + (b.0 - a.0) * t, 100.0);
    mix(&mut out, &reson(&raw, |t| a.1 + (b.1 - a.1) * t, 150.0), 0.0, 0.7);
    if voice == 2 {
        out = drive(&out, 2.5);
    }
    out
}

fn crash(secs: f32, base: f32) -> Buf {
    let mut out = noise(0.02, 7, |t| 1.0 - t);
    for (k, r) in [1.0f32, 1.51, 2.09, 2.76, 3.57, 5.4, 6.8, 8.93].iter().enumerate() {
        mix(&mut out, &tone(secs, Wave::Sine, |_| base * r, |t| (-t * (3.0 + k as f32 * 0.8)).exp() * (1.0 - t) * (1.0 + 0.2 * (t * 60.0 + k as f32).sin())), 0.0, 0.5 / (1.0 + 0.2 * k as f32));
    }
    mix(&mut out, &reson(&noise(secs, 9, |t| (1.0 - t).powi(3)), |_| 6000.0, 3000.0), 0.0, 0.4);
    out
}

pub fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    for (vi, l) in ["a", "b", "c", "d"].iter().enumerate() {
        for i in 0..4 {
            v.push((format!("gift_gv_{l}_{i}"), syl(vi, i)));
        }
    }
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));
    add("gift_clack", crash(0.12, 1900.0));
    add("gift_clang", crash(0.5, 900.0));
    add("gift_cymbal", reverb(&drive(&crash(1.1, 700.0), 2.0), 0.6, 0.2));
    let mut low = Vec::new();
    for k in 0..3 {
        mix(&mut low, &tone(0.12, Wave::Square, |_| 880.0, pluck(0.8)), k as f32 * 0.22, 1.0);
    }
    add("gift_lowbat", low);
    add("gift_whistle", tone(0.9, Wave::Sine, |t| 1900.0 - 1500.0 * t, |t| swell(t) * (1.0 - t * 0.5)));
    let mut nut = noise(0.03, 11, |t| 1.0 - t);
    mix(&mut nut, &tone(0.12, Wave::Saw, |t| 160.0 - 70.0 * t, pluck(2.0)), 0.0, 0.8);
    mix(&mut nut, &reson(&noise(0.06, 13, |t| (1.0 - t).powi(2)), |_| 2300.0, 900.0), 0.0, 0.7);
    add("gift_nutcrack", drive(&nut, 3.0));
    add("gift_clomp", drive(&tone(0.1, Wave::Sine, |t| 120.0 - 60.0 * t, pluck(2.5)), 2.0));
    add("gift_suck", reson(&noise(0.45, 17, |t| swell(t) * (0.5 + 0.5 * t)), |t| 300.0 + 1500.0 * t, 250.0));
    add("gift_thwack", drive(&tone(0.16, Wave::Sine, |t| 220.0 - 150.0 * t, pluck(1.5)), 3.0));
    add("gift_hop", tone(0.18, Wave::Kazoo, |t| 300.0 + 400.0 * (t * 3.1).sin().max(0.0), pluck(1.0)));
    let mut chomp = tone(0.07, Wave::Saw, |t| 150.0 - 50.0 * t, pluck(1.5));
    mix(&mut chomp, &noise(0.05, 19, |t| 1.0 - t), 0.0, 0.6);
    let again = chomp.clone();
    mix(&mut chomp, &again, 0.12, 0.9);
    add("gift_chomp", chomp);
    add("gift_pop", tone(0.14, Wave::Sine, |t| 300.0 + 1100.0 * t, pluck(1.2)));
    add("gift_hiss", reson(&noise(0.8, 23, |t| swell(t) * 0.8), |_| 5200.0, 2500.0));
    let mut pile = Vec::new();
    let mut r = Rng(29);
    for k in 0..6 {
        mix(&mut pile, &drive(&tone(0.14, Wave::Sine, |t| 140.0 - 80.0 * t, pluck(2.0)), 2.0), k as f32 * 0.07 * (1.0 + r.next().abs()), 0.7);
    }
    add("gift_pile", pile);
    add("gift_rip", reson(&noise(0.55, 31, |t| swell(t) * (0.6 + 0.4 * (t * 90.0).sin())), |t| 1800.0 - 900.0 * t, 700.0));
    let grumble = tone(0.5, Wave::Saw, |t| note(40.0) * vib(t, 11.0, 0.08) * (1.0 - 0.2 * t), swell);
    add("gift_mutter", reson(&grumble, |_| 350.0, 150.0));
    v
}
