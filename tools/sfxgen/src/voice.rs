//! A tiny formant speech synth, so a robot can say "bruh". Bad on purpose, but every word should be recognisable.
use crate::{Buf, Rng, SR, drive, mix, reson, reverb};

struct Ph {
    f: [f32; 3],
    voice: f32,
    hiss: f32,
    hiss_at: f32,
    hiss_w: f32,
    ms: f32,
}

fn phoneme(p: &str) -> Ph {
    let v = |a, b, c, ms| Ph { f: [a, b, c], voice: 1.0, hiss: 0.0, hiss_at: 3000.0, hiss_w: 1000.0, ms };
    let soft = |a, b, c, voice, ms| Ph { f: [a, b, c], voice, hiss: 0.0, hiss_at: 3000.0, hiss_w: 1000.0, ms };
    let h = |f: [f32; 3], voice, hiss, hiss_at, hiss_w, ms| Ph { f, voice, hiss, hiss_at, hiss_w, ms };
    match p {
        "IY" => v(270., 2290., 3010., 110.),
        "IH" => v(390., 1990., 2550., 90.),
        "EH" => v(530., 1840., 2480., 100.),
        "AE" => v(660., 1720., 2410., 130.),
        "AA" => v(730., 1090., 2440., 120.),
        "AO" => v(570., 840., 2410., 120.),
        "UH" => v(440., 1020., 2240., 90.),
        "UW" => v(300., 870., 2240., 110.),
        "AH" => v(640., 1190., 2390., 95.),
        "ER" => v(490., 1350., 1690., 120.),
        "W" => soft(300., 610., 2200., 0.7, 60.),
        "Y" => soft(270., 2300., 3000., 0.7, 50.),
        "L" => soft(360., 1300., 2600., 0.7, 65.),
        "R" => soft(330., 1060., 1380., 0.75, 70.),
        "M" => soft(280., 900., 2200., 0.45, 75.),
        "N" => soft(280., 1700., 2600., 0.45, 70.),
        "B" => h([200., 800., 2200.], 0.25, 0.25, 700., 600., 45.),
        "D" => h([250., 1700., 2600.], 0.25, 0.4, 3800., 1800., 40.),
        "G" => h([250., 2000., 2500.], 0.25, 0.4, 1900., 700., 45.),
        "P" => h([400., 1000., 2200.], 0.0, 0.6, 900., 700., 45.),
        "T" => h([400., 1800., 2600.], 0.0, 1.0, 4500., 2200., 40.),
        "K" => h([400., 1900., 2400.], 0.0, 1.0, 2000., 700., 50.),
        "S" => h([400., 1700., 2600.], 0.0, 1.0, 6500., 2000., 110.),
        "SH" => h([400., 1800., 2500.], 0.0, 1.0, 2900., 1100., 110.),
        "F" => h([400., 1200., 2300.], 0.0, 0.45, 5000., 5000., 90.),
        "V" => h([280., 1200., 2300.], 0.5, 0.25, 4500., 4000., 60.),
        "HH" => h([500., 1500., 2500.], 0.0, 0.5, 1500., 1500., 60.),
        _ => h([400., 1200., 2400.], 0.0, 0.0, 3000., 1000., 90.), // "." is a pause
    }
}

/// `text`: phonemes split by spaces, "AH*2" for twice as long. `pitch`: Hz over the line, 0 to 1.
pub(crate) fn say(text: &str, speed: f32, pitch: impl Fn(f32) -> f32, seed: u32) -> Buf {
    let stops = ["B", "D", "G", "P", "T", "K"];
    let mut track: Vec<(Ph, usize)> = Vec::new();
    for tok in text.split_whitespace() {
        let (name, long) = tok.split_once('*').map_or((tok, 1.0), |(a, b)| (a, b.parse().unwrap()));
        if stops.contains(&name) {
            track.push((Ph { voice: 0.0, hiss: 0.0, ..phoneme(name) }, (0.035 * SR / speed) as usize)); // lips shut
        }
        let p = phoneme(name);
        let n = (p.ms * 0.001 * long * SR / speed) as usize;
        track.push((p, n));
    }
    let total: usize = track.iter().map(|x| x.1).sum();
    let (mut f, mut voice, mut hiss) = ([Vec::with_capacity(total), Vec::with_capacity(total), Vec::with_capacity(total)], Vec::new(), Vec::new());
    let first = &track[0].0;
    let (mut now, mut a, mut b) = (first.f, 0.0, 0.0);
    let mut centres = Vec::new();
    let glide = 1.0 - (-1.0 / (0.013 * SR)).exp();
    let quick = 1.0 - (-1.0 / (0.005 * SR)).exp();
    for (p, n) in &track {
        for _ in 0..*n {
            for k in 0..3 {
                now[k] += (p.f[k] - now[k]) * glide;
                f[k].push(now[k]);
            }
            a += (p.voice - a) * quick;
            b += (p.hiss - b) * quick;
            voice.push(a);
            hiss.push(b);
            centres.push((p.hiss_at, p.hiss_w));
        }
    }
    let mut r = Rng(seed);
    let mut ph = 0.0f32;
    let (mut glottis, mut noise) = (Vec::with_capacity(total), Vec::with_capacity(total));
    for i in 0..total {
        ph = (ph + pitch(i as f32 / total as f32) / SR).fract();
        // a rounded pulse that slams shut: the buzz of a throat
        let pulse = if ph < 0.6 { (ph / 0.6 * std::f32::consts::PI).sin().powi(2) } else { 0.0 } - 0.3;
        glottis.push((pulse + 0.35 * (1.0 - 2.0 * ph) + r.next() * 0.02) * voice[i]);
        noise.push(r.next() * hiss[i]);
    }
    let at = |v: &Vec<f32>, t: f32| v[((t * total as f32) as usize).min(total - 1)];
    let mut out = vec![0.0; total];
    for (k, (w, gain)) in [(80.0, 1.0), (110.0, 0.8), (160.0, 0.45)].iter().enumerate() {
        mix(&mut out, &reson(&glottis, |t| at(&f[k], t), *w), 0.0, *gain);
    }
    // one fixed filter per hiss colour keeps the resonator simple
    let mut colours: Vec<(f32, f32)> = centres.clone();
    colours.sort_by(|x, y| x.partial_cmp(y).unwrap());
    colours.dedup();
    for c in colours {
        let part: Buf = noise.iter().zip(&centres).map(|(x, y)| if *y == c { *x } else { 0.0 }).collect();
        mix(&mut out, &reson(&part, |_| c.0, c.1), 0.0, 0.9);
    }
    out
}

/// Deadpan office robot: flat voice, slight metallic echo.
fn robot(text: &str, hz: f32, seed: u32) -> Buf {
    let dry = say(text, 0.92, |t| hz * (1.08 - 0.16 * t), seed);
    let mut out = dry.clone();
    mix(&mut out, &dry, 0.011, 0.45);
    reverb(&drive(&out, 2.0), 0.5, 0.18)
}

pub fn all() -> Vec<(String, Buf)> {
    let lines = [
        ("skill_issue", "S K IH L . IH SH UW*1.8"),
        ("minus_aura", "M AA IH N AH S . AO*1.2 R AH*1.8"),
        ("plus_aura", "P L AH S . AO*1.2 R AH*1.8"),
        ("fired", "Y UW . AA R . F AA IH ER D"),
        ("sus", "S AH*2.2 S*1.4"),
        ("cook", "L EH T . HH IH M . K UH*1.6 K"),
        ("cooked", "Y UW . AA R . K UH*1.5 K T"),
        ("ratio", "R EH IH SH IY AO UW*1.4"),
        ("sigma", "S IH*1.2 G M AH*2.2"),
        ("mid", "M IH*1.8 D"),
        ("combo", "K AA*1.2 M B AO UW*1.3"),
        ("nice", "N AA*1.3 IH S*1.3"),
        ("welcome", "W EH L K AH M . T UW . W ER*1.3 K"),
        ("get_out", "G EH T . AA*1.4 UW T"),
        ("slopmas", "S L AA*1.5 P . M AH S"),
        ("sponsor", "AE D . B R EH IH K"),
    ];
    let mut v: Vec<(String, Buf)> = lines.iter().enumerate().map(|(i, (n, t))| (format!("v_{n}"), robot(t, 118.0, 300 + i as u32))).collect();
    let bruh = say("B R AH*4", 0.8, |t| 98.0 - 30.0 * t, 401);
    v.push(("v_bruh".into(), reverb(&drive(&bruh, 3.0), 0.7, 0.25)));
    let six = say("S IH K S . S EH*1.2 V EH N*2", 0.95, |t| if t < 0.42 { 190.0 } else { 250.0 - 60.0 * (t - 0.42) }, 402);
    v.push(("v_six_seven".into(), reverb(&drive(&six, 2.5), 0.4, 0.15)));
    let kevin = say("K EH*2.4 V IH*1.6 N*1.6", 0.95, |t| if t < 0.5 { 175.0 } else { 235.0 - 110.0 * (t - 0.5) }, 403);
    v.push(("v_kevin".into(), reverb(&drive(&kevin, 2.5), 0.6, 0.18)));
    let wow = say("W AA*3 UW*2", 1.0, |t| 240.0 + 260.0 * (t * 3.14).sin(), 404);
    v.push(("v_wow".into(), drive(&wow, 2.0)));
    let no = say("N AO*4 UW*7", 0.8, |t| 260.0 - 120.0 * t + 10.0 * (t * 60.0).sin(), 405);
    v.push(("v_no".into(), reverb(&drive(&no, 4.0), 1.6, 0.4)));
    v
}
