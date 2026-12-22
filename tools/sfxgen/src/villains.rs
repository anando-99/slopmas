//! The visitors: Krampus, Humbug, the Yule Cat and Mari Lwyd. Stomps, bells, meows, clacking jaws and four small themes of our own.
use crate::voice::say;
use crate::{Buf, Rng, Wave, drive, mix, noise, note, pluck, reson, reverb, swell, tone, vib};
use std::f32::consts::{PI, TAU};

/// A struck bell: partials that disagree.
fn bell(f: f32, secs: f32) -> Buf {
    let mut b = tone(secs, Wave::Sine, |_| f, pluck(2.5));
    mix(&mut b, &tone(secs * 0.6, Wave::Sine, |_| f * 2.76, pluck(4.0)), 0.0, 0.4);
    mix(&mut b, &tone(secs * 0.3, Wave::Sine, |_| f * 5.4, pluck(6.0)), 0.0, 0.2);
    b
}

fn thud(f: f32, secs: f32) -> Buf {
    let mut b = tone(secs, Wave::Sine, |t| f * (1.0 + 1.2 * (-t * 14.0).exp()), |t| (t * 300.0).min(1.0) * (-t * 5.0).exp());
    mix(&mut b, &reson(&noise(0.06, 9, |t| (1.0 - t).powi(2)), |_| f * 3.0, 200.0), 0.0, 0.5);
    b
}

/// A cat: a throat note that bends up through two mouth shapes and drops away.
fn meow(base: f32, secs: f32, seed: u32) -> Buf {
    let raw = tone(secs, Wave::Saw, |t| base * (0.8 + 0.5 * (t * PI).sin()) * vib(t, 7.0, 0.015), swell);
    let mut o = reson(&raw, |t| 600.0 + 700.0 * (t * PI).sin(), 130.0);
    mix(&mut o, &reson(&raw, |t| 1800.0 + 600.0 * t, 250.0), 0.0, 0.6);
    mix(&mut o, &reson(&noise(secs, seed, |t| swell(t) * 0.3), |_| 3000.0, 1200.0), 0.0, 0.2);
    o
}

/// A horse: a long squeal with a wobble, then a snort.
fn neigh(secs: f32) -> Buf {
    let raw = tone(secs, Wave::Saw, |t| (520.0 + 700.0 * (t * 3.0).min(1.0) - 380.0 * t) * (1.0 + 0.08 * (t * TAU * 14.0).sin()), swell);
    let mut o = reson(&raw, |t| 900.0 + 700.0 * t, 200.0);
    mix(&mut o, &reson(&raw, |_| 2600.0, 400.0), 0.0, 0.5);
    drive(&o, 2.5)
}

fn clack() -> Buf {
    let mut b = reson(&noise(0.05, 5, |t| (1.0 - t).powi(3)), |_| 1700.0, 500.0);
    mix(&mut b, &tone(0.04, Wave::Sine, |_| 820.0, pluck(4.0)), 0.0, 0.7);
    b
}

fn jig(notes: &[(f32, f32)], gap: f32) -> Buf {
    let mut out = Vec::new();
    let mut at = 0.0;
    for &(n, d) in notes {
        mix(&mut out, &tone(d * 1.4, Wave::Kazoo, |t| note(n) * vib(t, 5.0, 0.012), swell), at, 0.8);
        mix(&mut out, &bell(note(n + 12.0), d * 2.0), at, 0.25);
        at += d * gap;
    }
    out
}

pub fn all() -> Vec<(String, Buf)> {
    let mut v: Vec<(String, Buf)> = Vec::new();
    let mut add = |n: &str, b: Buf| v.push((n.to_string(), b));

    // ---- krampus
    let mut theme = tone(1.5, Wave::Saw, |t| 55.0 * (1.0 - 0.1 * t), |t| swell(t) * 0.9);
    mix(&mut theme, &tone(1.5, Wave::Saw, |t| 58.3 * (1.0 - 0.1 * t), |t| swell(t) * 0.8), 0.0, 1.0);
    let mut theme = reson(&theme, |t| 220.0 + 400.0 * (t * 2.0).min(1.0), 400.0);
    for (i, f) in [880.0, 1175.0, 1397.0].iter().enumerate() {
        mix(&mut theme, &bell(*f, 0.9), 0.3 + i as f32 * 0.17, 0.35);
    }
    let mut r = Rng(11);
    for i in 0..10 {
        mix(&mut theme, &reson(&noise(0.03, 20 + i, |t| 1.0 - t), |_| 3800.0, 1500.0), 0.1 * i as f32 + 0.05 * r.next().abs(), 0.35);
    }
    add("vil_k_theme", reverb(&drive(&theme, 2.0), 0.8, 0.25));
    let mut stomp = thud(52.0, 0.5);
    mix(&mut stomp, &reson(&noise(0.3, 3, |t| (1.0 - t).powi(2)), |_| 150.0, 120.0), 0.0, 1.5);
    add("vil_k_stomp", reverb(&drive(&stomp, 3.0), 0.5, 0.2));
    let mut bells = Vec::new();
    let mut r = Rng(31);
    for i in 0..7 {
        mix(&mut bells, &bell(1500.0 + 900.0 * r.next().abs(), 0.35), i as f32 * 0.09 + 0.03 * r.next().abs(), 0.5);
    }
    add("vil_k_bells", bells);
    add("vil_k_sack", reson(&noise(1.1, 41, |t| swell(t) * (0.5 + 0.5 * (t * 60.0).sin().abs())), |t| 500.0 + 500.0 * (t * 9.0).sin().abs(), 400.0));
    let mut dump = thud(70.0, 0.6);
    mix(&mut dump, &say("UH*2 F", 0.9, |t| 190.0 - 70.0 * t, 52), 0.1, 0.8);
    add("vil_k_dump", dump);
    add("vil_k_flop", thud(110.0, 0.3));
    let mut fl = tone(0.3, Wave::Sine, |t| 700.0 - 380.0 * t, pluck(2.5));
    mix(&mut fl, &say("OW*2", 0.9, |t| 130.0 - 25.0 * t, 53), 0.0, 1.0);
    add("vil_k_flinch", fl);
    let mut happy = say("OO*2 HH OO*3 HH OO*2", 0.9, |t| 90.0 + 50.0 * (t * 18.0).sin().abs(), 54);
    mix(&mut happy, &bell(1320.0, 0.6), 0.2, 0.3);
    add("vil_k_happy", reverb(&happy, 0.5, 0.2));
    let kv = ["N AO*2 T IY", "HH AA*2 HH AA*2 HH AA*2", "G R AA*3 UH*3 R", "K R AE M P UH*2 S"];
    for (i, t) in kv.iter().enumerate() {
        add(&format!("vil_k_{i}"), reverb(&drive(&say(t, 0.8, |x| 72.0 - 14.0 * x, 60 + i as u32), 3.0), 0.5, 0.2));
    }

    // ---- humbug
    let mut h = Vec::new();
    for (i, (n, d)) in [(63., 0.28), (62., 0.28), (61., 0.28), (58., 0.9)].iter().enumerate() {
        let last = i == 3;
        let raw = tone(*d, Wave::Saw, |t| note(*n) * if last { vib(t, 5.0, 0.05) * (1.0 - 0.1 * t) } else { 1.0 }, swell);
        mix(&mut h, &reson(&raw, |t| 450.0 + 500.0 * (t * 3.14).sin(), 300.0), i as f32 * 0.3, 1.0);
    }
    mix(&mut h, &tone(0.2, Wave::Sine, |_| 2000.0, pluck(5.0)), 1.3, 0.2);
    add("vil_h_theme", reverb(&h, 0.6, 0.2));
    let mut pop = tone(0.12, Wave::Sine, |t| 260.0 + 1200.0 * t, pluck(0.8));
    mix(&mut pop, &noise(0.03, 8, |t| 1.0 - t), 0.0, 0.5);
    add("vil_h_pop", pop);
    let mut rip = Vec::new();
    for i in 0..6 {
        mix(&mut rip, &reson(&noise(0.09, 70 + i, |t| swell(t)), |t| 2400.0 + 300.0 * i as f32 + 800.0 * t, 900.0), i as f32 * 0.06, 0.9);
    }
    add("vil_h_rip", rip);
    let mut land = thud(80.0, 0.3);
    mix(&mut land, &tone(0.2, Wave::Kazoo, |t| 900.0 - 300.0 * t, pluck(1.5)), 0.12, 0.5);
    add("vil_h_land", land);
    add("vil_h_hatch", reverb(&reson(&noise(0.5, 81, |t| (1.0 - t).powi(2) * (t * 30.0).min(1.0)), |_| 700.0, 300.0), 0.4, 0.2));
    let mut un = tone(0.35, Wave::Square, |t| 1400.0 - 1200.0 * t, |t| (1.0 - t) * 0.6);
    mix(&mut un, &noise(0.3, 82, |t| (1.0 - t) * (t * 80.0).sin().abs()), 0.0, 0.7);
    mix(&mut un, &tone(0.1, Wave::Sine, |_| 400.0, pluck(2.0)), 0.36, 0.7);
    add("vil_h_unplug", un);
    let wail = tone(1.1, Wave::Saw, |t| (520.0 - 160.0 * t) * vib(t, 9.0, 0.09), swell);
    let mut wail = reson(&wail, |t| 900.0 - 300.0 * t, 200.0);
    mix(&mut wail, &say("AA*5", 0.8, |t| 300.0 - 60.0 * t, 83), 0.0, 0.5);
    add("vil_h_wail", reverb(&drive(&wail, 2.0), 0.4, 0.15));
    add("vil_h_ow", say("AA*2 UW*2", 0.9, |t| 260.0 - 80.0 * t, 84));
    let hv = ["HH AH*2 M B AH*2 G", "B AA*4", "N AO*3 UW", "UH*3 HH . UH*3"];
    for (i, t) in hv.iter().enumerate() {
        add(&format!("vil_h_{i}"), say(t, 0.75, |x| 150.0 - 30.0 * x, 90 + i as u32));
    }

    // ---- the yule cat
    let mut ct = Vec::new();
    for (i, n) in [45.0f32, 48.0, 52.0].iter().enumerate() {
        mix(&mut ct, &tone(0.5, Wave::Sine, |t| note(*n) * vib(t, 4.0, 0.01), swell), i as f32 * 0.4, 1.0);
        mix(&mut ct, &tone(0.5, Wave::Sine, |_| note(*n + 12.0), |t| swell(t) * 0.4), i as f32 * 0.4, 1.0);
    }
    mix(&mut ct, &meow(330.0, 0.6, 5), 1.15, 0.8);
    add("vil_c_theme", reverb(&ct, 0.7, 0.2));
    add("vil_c_creak", reverb(&reson(&tone(1.3, Wave::Saw, |t| 95.0 - 30.0 * t * t + 6.0 * (t * 40.0).sin(), |t| swell(t) * (0.6 + 0.4 * (t * 17.0).sin().abs())), |t| 500.0 + 600.0 * t, 90.0), 0.5, 0.2));
    add("vil_c_thump", thud(60.0, 0.5));
    let mut paw = reson(&noise(0.12, 100, |t| (1.0 - t).powi(2)), |_| 700.0, 400.0);
    mix(&mut paw, &thud(180.0, 0.1), 0.0, 0.5);
    add("vil_c_paw", paw);
    let mut push = reson(&noise(0.35, 101, |t| swell(t)), |t| 900.0 - 500.0 * t, 400.0);
    mix(&mut push, &thud(95.0, 0.3), 0.3, 1.0);
    mix(&mut push, &meow(420.0, 0.2, 7), 0.0, 0.6);
    add("vil_c_push", push);
    let mut ch = Vec::new();
    for i in 0..4 {
        mix(&mut ch, &reson(&noise(0.07, 110 + i, |t| (1.0 - t).powi(2)), |_| 1200.0 + 150.0 * i as f32, 500.0), i as f32 * 0.13, 1.0);
        mix(&mut ch, &thud(120.0, 0.08), i as f32 * 0.13, 0.4);
    }
    add("vil_c_chomp", ch);
    let am = noise(2.8, 120, |t| swell(t) * (0.5 + 0.5 * (t * 2.8 * TAU * 22.0).sin()));
    add("vil_c_purr", reverb(&reson(&am, |_| 180.0, 120.0), 0.3, 0.1));
    let mut chute = tone(0.8, Wave::Sine, |t| 1200.0 - 900.0 * t, swell);
    mix(&mut chute, &meow(300.0, 0.5, 8), 0.7, 0.7);
    add("vil_c_chute", chute);
    add("vil_c_hiss", reson(&noise(0.8, 121, |t| swell(t)), |_| 6000.0, 3000.0));
    for i in 0..4 {
        add(&format!("vil_c_{i}"), meow([420.0, 330.0, 520.0, 280.0][i], [0.55, 0.8, 0.3, 0.9][i], 130 + i as u32));
    }

    // ---- mari lwyd
    let mut mt = jig(&[(69., 0.12), (72., 0.12), (76., 0.12), (74., 0.12), (72., 0.12), (69., 0.12), (67., 0.24), (69., 0.12), (72., 0.12), (76., 0.12), (79., 0.3)], 1.0);
    for i in 0..6 {
        mix(&mut mt, &clack(), 0.2 * i as f32, 0.6);
    }
    add("vil_m_theme", reverb(&mt, 0.6, 0.2));
    let mut kn = Vec::new();
    for i in 0..3 {
        mix(&mut kn, &thud(130.0, 0.2), i as f32 * 0.28, 1.0);
        mix(&mut kn, &reson(&noise(0.03, 140 + i, |t| 1.0 - t), |_| 1500.0, 700.0), i as f32 * 0.28, 0.5);
    }
    add("vil_knock", kn);
    let mut sc = Vec::new();
    let mut r = Rng(150);
    for i in 0..8 {
        mix(&mut sc, &reson(&noise(0.07, 151 + i, |t| swell(t)), |t| 3000.0 + 800.0 * t, 900.0), i as f32 * 0.1 + 0.02 * r.next().abs(), 0.9);
    }
    add("vil_scribble", sc);
    let mut cl = clack();
    mix(&mut cl, &clack(), 0.08, 0.8);
    add("vil_m_clack", cl);
    let mut right = Vec::new();
    for (i, n) in [72., 76., 79., 84.].iter().enumerate() {
        mix(&mut right, &bell(note(*n), 0.5), i as f32 * 0.07, 0.6);
    }
    add("vil_m_right", reverb(&right, 0.4, 0.2));
    let mut wrong = tone(0.6, Wave::Square, |t| 130.0 - 20.0 * t, |t| swell(t) * 0.7);
    mix(&mut wrong, &tone(0.6, Wave::Square, |t| 92.0 - 14.0 * t, |t| swell(t) * 0.7), 0.0, 1.0);
    add("vil_m_wrong", reson(&wrong, |_| 600.0, 500.0));
    let mut laugh = Vec::new();
    for i in 0..5 {
        mix(&mut laugh, &neigh(0.22), i as f32 * 0.19, 1.0 - 0.1 * i as f32);
        mix(&mut laugh, &clack(), i as f32 * 0.19 + 0.1, 0.5);
    }
    add("vil_m_laugh", reverb(&laugh, 0.5, 0.15));
    let mv = ["W AA*2 S EH IY L", "N EH*2 EH*2 IY", "HH AA*3 HH AA*2", "R AY*2 M . AO*2 R . D AY*2"];
    for (i, t) in mv.iter().enumerate() {
        let mut w = say(t, 0.85, |x| 240.0 + 160.0 * (x * 5.0).sin().abs(), 160 + i as u32);
        mix(&mut w, &clack(), 0.1, 0.6);
        add(&format!("vil_m_{i}"), w);
    }
    v
}
