//! The guns that should never have been on the belt, and the thing upstairs that is asleep.
use crate::{Buf, Rng, Wave, drive, mix, noise, reson, reverb, swell, tone};

pub fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));

    for (i, pitch) in [1.0f32, 0.9, 1.12].iter().enumerate() {
        let mut bang = noise(0.5, 900 + i as u32, |t| (-t * 18.0).exp());
        bang = reson(&bang, |t| 2400.0 * pitch * (1.0 - 0.7 * t), 3000.0);
        mix(&mut bang, &tone(0.35, Wave::Sine, |t| 140.0 * pitch * (1.0 - 0.6 * t), |t| (-t * 10.0).exp()), 0.0, 1.2);
        add(&format!("gun_bang_{i}"), reverb(&drive(&bang, 6.0), 0.9, 0.3));
    }
    add("gun_click", reson(&noise(0.05, 911, |t| (1.0 - t).powi(4)), |_| 3200.0, 900.0));
    let mut shell = Vec::new();
    for (k, at) in [0.0f32, 0.11, 0.19].iter().enumerate() {
        mix(&mut shell, &tone(0.12, Wave::Sine, |_| 4200.0 + 300.0 * k as f32, |t| (-t * 30.0).exp()), *at, 0.5);
    }
    add("gun_shell", shell);
    add("ricochet", tone(0.55, Wave::Sine, |t| 3600.0 - 2400.0 * t, |t| swell(t) * (1.0 - t)));
    // a very large man, asleep, one floor up
    let mut snore = Vec::new();
    let mut r = Rng(913);
    for k in 0..2 {
        let at = k as f32 * 1.9;
        let wobble = 2.0 * r.next();
        let raw = tone(1.2, Wave::Saw, |t| 38.0 + 8.0 * (t * 3.14).sin() + wobble, |t| swell(t) * (0.5 + 0.5 * (t * 3.14).sin()));
        mix(&mut snore, &drive(&reson(&raw, |t| 260.0 + 140.0 * t, 160.0), 2.5), at, 1.0);
        mix(&mut snore, &reson(&noise(0.7, 914 + k, |t| swell(t) * 0.6), |_| 900.0, 600.0), at + 1.2, 0.35);
    }
    add("big_snore", reverb(&snore, 1.6, 0.4));
    let mut rumble = reson(&noise(2.0, 915, |t| swell(t) * (1.0 - 0.5 * t)), |_| 70.0, 60.0);
    mix(&mut rumble, &tone(2.0, Wave::Sine, |t| 32.0 + 6.0 * t, swell), 0.0, 0.7);
    add("upstairs_rumble", drive(&rumble, 2.0));
    v
}
