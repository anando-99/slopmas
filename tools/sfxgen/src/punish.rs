//! Sounds for the wheel, the gacha, achievements and HR's extra initiatives.
use crate::{Buf, Rng, Wave, drive, mix, noise, note, pluck, reson, reverb, swell, tone, vib};
use std::f32::consts::TAU;

/// A struck bell: partials that do not quite agree, dying away.
fn bell(freq: f32, secs: f32, decay: f32) -> Buf {
    let mut out = Vec::new();
    for (k, r) in [1.0, 2.76, 5.4, 8.9].iter().enumerate() {
        mix(&mut out, &tone(secs, Wave::Sine, |_| freq * r, |t| (-t * (decay + 3.0 * k as f32)).exp() * (t * 200.0).min(1.0)), 0.0, 0.6 / (1.0 + k as f32));
    }
    out
}

fn tick(freq: f32) -> Buf {
    let mut b = tone(0.06, Wave::Sine, |t| freq * (1.0 - 0.2 * t), pluck(3.0));
    mix(&mut b, &noise(0.012, 5, |t| 1.0 - t), 0.0, 0.6);
    b
}

fn horn(f: f32, secs: f32) -> Buf {
    let raw = tone(secs, Wave::Saw, |t| f * (1.0 + 0.12 * (1.0 - t)), swell);
    let mut o = reson(&raw, |_| 1000.0, 260.0);
    mix(&mut o, &reson(&raw, |_| 2300.0, 400.0), 0.0, 0.6);
    drive(&o, 3.0)
}

pub fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));

    add("wheel_tick", tick(1900.0));
    let mut roll = reson(&noise(1.1, 3, |t| swell(t) * (0.6 + 0.4 * (t * 40.0).sin())), |_| 160.0, 110.0);
    mix(&mut roll, &reson(&noise(1.1, 9, |t| swell(t) * (0.5 + 0.5 * (t * 23.0).sin().abs())), |_| 700.0, 300.0), 0.0, 0.4);
    add("wheel_roll", roll);
    add("wheel_whoosh", reson(&noise(0.8, 13, swell), |t| 300.0 + 2600.0 * t * t, 400.0));
    let mut land = tone(0.3, Wave::Sine, |t| 140.0 - 70.0 * t, pluck(1.5));
    mix(&mut land, &bell(880.0, 1.0, 4.0), 0.02, 0.7);
    mix(&mut land, &noise(0.04, 21, |t| 1.0 - t), 0.0, 0.5);
    add("wheel_land", land);
    let mut ch = horn(520.0, 0.14);
    mix(&mut ch, &horn(620.0, 0.22), 0.16, 1.0);
    add("clown_honk", ch);
    let mut sp = Vec::new();
    for (i, n) in [84.0, 88.0, 91.0, 96.0, 100.0, 103.0].iter().enumerate() {
        mix(&mut sp, &bell(note(*n), 0.5, 5.0), i as f32 * 0.06, 0.5);
    }
    add("sparkle", sp);
    let mut coin = bell(2200.0, 0.35, 9.0);
    mix(&mut coin, &bell(3300.0, 0.4, 8.0), 0.07, 0.8);
    add("gacha_coin", coin);
    let mut drop = tone(0.25, Wave::Sine, |t| 110.0 - 50.0 * t, pluck(1.2));
    for (i, at) in [0.28f32, 0.5, 0.65, 0.76, 0.84].iter().enumerate() {
        mix(&mut drop, &tick(900.0 - 90.0 * i as f32), *at, 0.8 - 0.12 * i as f32);
    }
    add("gacha_drop", drop);
    let mut r = Rng(77);
    let mut roll_d = Vec::new();
    let mut at = 0.0f32;
    while at < 1.85 {
        let k = at / 1.85;
        mix(&mut roll_d, &reson(&noise(0.05, (at * 1000.0) as u32 + 3, |t| (1.0 - t).powi(2)), |_| 1800.0, 900.0), at, (0.25 + 0.75 * k) * (0.8 + 0.2 * r.next()));
        mix(&mut roll_d, &tone(0.04, Wave::Sine, |_| 180.0, pluck(2.0)), at, 0.25 * k);
        at += 0.045 - 0.025 * k;
    }
    let mut hit = reson(&noise(0.35, 99, |t| (1.0 - t).powi(2)), |_| 1500.0, 1200.0);
    mix(&mut hit, &tone(0.3, Wave::Sine, |t| 160.0 - 90.0 * t, pluck(1.0)), 0.0, 0.8);
    mix(&mut roll_d, &hit, 1.88, 1.2);
    add("drumroll", roll_d);
    let mut pop = tone(0.14, Wave::Sine, |t| 300.0 + 1400.0 * t, pluck(0.8));
    mix(&mut pop, &noise(0.03, 31, |t| 1.0 - t), 0.0, 0.7);
    add("gacha_pop", pop);

    // the fanfares: rarer is longer and happier
    let mut f0 = tone(0.3, Wave::Kazoo, |t| note(62.0) * (1.0 - 0.1 * t) * vib(t, 6.0, 0.02), swell);
    mix(&mut f0, &tone(0.5, Wave::Kazoo, |t| note(58.0) * (1.0 - 0.12 * t) * vib(t, 6.0, 0.04), swell), 0.32, 1.0);
    add("fanfare_0", f0);
    let mut f1 = Vec::new();
    for (i, n) in [67.0, 71.0, 74.0].iter().enumerate() {
        mix(&mut f1, &tone(0.18, Wave::Kazoo, |t| note(*n) * vib(t, 4.0, 0.02), swell), i as f32 * 0.13, 1.0);
    }
    add("fanfare_1", f1);
    let mut f2 = Vec::new();
    for (i, n) in [67.0, 72.0, 76.0, 79.0, 84.0].iter().enumerate() {
        mix(&mut f2, &tone(0.22, Wave::Kazoo, |t| note(*n) * vib(t, 4.0, 0.02), swell), i as f32 * 0.1, 1.0);
        mix(&mut f2, &bell(note(*n + 12.0), 0.5, 6.0), i as f32 * 0.1, 0.3);
    }
    add("fanfare_2", f2);
    let mut f3 = Vec::new();
    for (i, n) in [60.0, 64.0, 67.0, 72.0, 76.0, 79.0, 84.0].iter().enumerate() {
        mix(&mut f3, &tone(0.3, Wave::Saw, |t| note(*n) * vib(t, 5.0, 0.01), |t| swell(t) * 0.5), i as f32 * 0.085, 1.0);
        mix(&mut f3, &bell(note(*n + 12.0), 0.7, 5.0), i as f32 * 0.085, 0.35);
    }
    let chord = |n: f32| tone(0.9, Wave::Saw, |t| note(n) * vib(t, 5.0, 0.01), swell);
    for n in [72.0, 76.0, 79.0, 84.0] {
        mix(&mut f3, &chord(n), 0.62, 0.35);
    }
    add("fanfare_3", reverb(&f3, 0.6, 0.2));
    let mut f4 = Vec::new();
    for (i, n) in [60.0, 64.0, 67.0, 72.0, 76.0, 79.0, 84.0, 88.0].iter().enumerate() {
        mix(&mut f4, &tone(0.35, Wave::Saw, |t| note(*n) * vib(t, 5.0, 0.012), |t| swell(t) * 0.5), i as f32 * 0.075, 1.0);
        mix(&mut f4, &bell(note(*n + 12.0), 0.9, 4.0), i as f32 * 0.075, 0.4);
    }
    for n in [67.0, 72.0, 76.0, 79.0, 84.0] {
        mix(&mut f4, &tone(1.5, Wave::Saw, |t| note(n) * vib(t, 5.5, 0.012), swell), 0.66, 0.3);
        mix(&mut f4, &bell(note(n + 12.0), 1.5, 2.5), 0.66, 0.3);
    }
    mix(&mut f4, &reson(&noise(1.6, 55, |t| (1.0 - t).powi(2)), |_| 6500.0, 2500.0), 0.66, 0.6);
    add("fanfare_4", reverb(&f4, 1.0, 0.25));

    let mut ach = Vec::new();
    for (i, n) in [72.0, 76.0, 79.0, 84.0, 88.0].iter().enumerate() {
        mix(&mut ach, &bell(note(*n), 0.7, 5.0), i as f32 * 0.09, 0.6);
    }
    mix(&mut ach, &tone(0.4, Wave::Kazoo, |_| note(79.0), swell), 0.45, 0.3);
    add("ach_jingle", ach);
    let mut slap = reson(&noise(0.1, 41, |t| (1.0 - t).powi(3)), |_| 2200.0, 1800.0);
    mix(&mut slap, &tone(0.12, Wave::Sine, |t| 200.0 - 90.0 * t, pluck(2.0)), 0.0, 0.7);
    add("slap", slap);
    add("peel", reson(&noise(0.3, 61, |t| swell(t) * (0.4 + 0.6 * (t * 150.0).sin().abs())), |t| 2400.0 + 1400.0 * t, 900.0));
    let mut jar = bell(3100.0, 0.4, 8.0);
    mix(&mut jar, &bell(4200.0, 0.4, 8.0), 0.06, 0.7);
    mix(&mut jar, &tone(0.1, Wave::Sine, |_| 240.0, pluck(2.0)), 0.0, 0.5);
    add("coin_jar", jar);
    let wah = |n: f32, secs: f32, centre: f32| {
        let raw = tone(secs, Wave::Saw, |t| note(n) * (1.0 - 0.04 * t) * vib(t, 6.0, 0.03), swell);
        reson(&raw, |t| centre * (0.6 + 0.8 * (t * 3.14).sin()), 250.0)
    };
    let mut womp = wah(50.0, 0.32, 600.0);
    mix(&mut womp, &wah(47.0, 0.9, 500.0), 0.38, 1.0);
    add("womp", womp);
    let mut bs = Vec::new();
    for (i, f) in [800.0f32, 640.0, 520.0, 420.0, 300.0].iter().enumerate() {
        mix(&mut bs, &tone(0.08, Wave::Square, |_| *f, pluck(0.6)), i as f32 * 0.1, 1.0);
    }
    mix(&mut bs, &tone(0.4, Wave::Square, |t| 150.0 - 40.0 * t, swell), 0.55, 0.7);
    add("bsod_beep", bs);
    let whistle = tone(0.7, Wave::Sine, |t| 2800.0 + 140.0 * (t * TAU * 24.0).sin(), |t| swell(t) * (0.6 + 0.4 * (t * TAU * 24.0).sin().abs()));
    add("whistle", whistle);
    let mut fz = bell(1760.0, 1.0, 3.0);
    mix(&mut fz, &bell(2637.0, 1.0, 3.5), 0.12, 0.8);
    add("freeze_chime", fz);
    let blow = tone(0.45, Wave::Saw, |t| 380.0 + 360.0 * t, swell);
    let mut fake = reson(&blow, |_| 1100.0, 300.0);
    let down = tone(0.9, Wave::Saw, |t| 720.0 * (1.0 - t).powf(1.6) + 70.0, |t| swell(t) * (1.0 - t));
    mix(&mut fake, &reson(&down, |_| 900.0, 300.0), 0.5, 1.0);
    add("fake_horn", fake);
    let mut rumble = reson(&noise(1.5, 17, |t| swell(t) * (0.6 + 0.4 * (t * 50.0).sin())), |_| 70.0, 50.0);
    mix(&mut rumble, &reson(&noise(1.5, 19, |t| swell(t) * (t * 9.0).sin().abs()), |t| 400.0 + 300.0 * t, 120.0), 0.0, 0.3);
    add("ceiling_rumble", rumble);
    let mut mail = bell(1318.0, 0.35, 7.0);
    mix(&mut mail, &bell(1760.0, 0.5, 6.0), 0.12, 1.0);
    add("mail_ding", mail);
    v
}
