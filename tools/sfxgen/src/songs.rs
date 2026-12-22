//! Public-domain tunes, arranged by someone who should not have been given the drum machine.
use crate::{Buf, Rng, SR, Wave, drive, mix, noise, note, pluck, reson, reverb, swell, tone, vib};

type Tune = &'static [(f32, f32)]; // (MIDI note, beats); note 0 is a rest

#[derive(Clone, Copy)]
enum Voice {
    Kazoo,
    Bells,
    Cowbell,
    Chip,
    Muzak,
    Brass,
}

fn play(v: Voice, n: f32, secs: f32) -> Buf {
    let f = note(n);
    match v {
        Voice::Kazoo => tone(secs, Wave::Kazoo, |t| f * (1.0 - 0.06 * (-t * 25.0).exp()) * vib(t, 6.0 * secs, 0.013), swell),
        Voice::Bells => {
            let mut b = tone(secs.max(0.7), Wave::Sine, |_| f, pluck(3.0));
            mix(&mut b, &tone(0.4, Wave::Sine, |_| f * 4.01, pluck(4.0)), 0.0, 0.35);
            mix(&mut b, &tone(0.15, Wave::Sine, |_| f * 9.2, pluck(5.0)), 0.0, 0.12);
            b
        }
        Voice::Cowbell => {
            let mut b = tone(secs.min(0.42), Wave::Square, |_| f, pluck(2.2));
            mix(&mut b, &tone(secs.min(0.3), Wave::Square, |_| f * 1.483, pluck(2.8)), 0.0, 0.7);
            drive(&reson(&b, |_| f * 2.0, 900.0), 3.0)
        }
        Voice::Chip => tone(secs, Wave::Square, |t| f * vib(t, 6.0 * secs, 0.008), pluck(0.7)),
        Voice::Muzak => {
            let mut b = tone(secs, Wave::Sine, |t| f * vib(t, 5.0 * secs, 0.01), swell);
            mix(&mut b, &tone(secs, Wave::Sine, |_| f * 2.0, pluck(1.5)), 0.0, 0.25);
            b
        }
        Voice::Brass => {
            let raw = tone(secs, Wave::Saw, |t| f * vib(t, 5.0 * secs, 0.01), swell);
            reson(&raw, |t| 500.0 + 900.0 * (t * 8.0).min(1.0), 600.0)
        }
    }
}

fn kick(hard: f32) -> Buf {
    drive(&tone(0.28, Wave::Sine, |t| 45.0 + 150.0 * (-t * 14.0).exp(), pluck(1.3)), hard)
}
fn clap(seed: u32) -> Buf {
    let mut b = Vec::new();
    for i in 0..3 {
        mix(&mut b, &noise(0.12, seed + i, |t| (1.0 - t).powi(5)), i as f32 * 0.011, 0.7);
    }
    reson(&b, |_| 1500.0, 1300.0)
}
fn hat(seed: u32, secs: f32) -> Buf {
    reson(&noise(secs, seed, |t| (1.0 - t).powi(3)), |_| 8500.0, 4000.0)
}
fn bass808(n: f32, secs: f32, slide: f32) -> Buf {
    drive(&tone(secs, Wave::Sine, |t| note(n + slide * t) * (1.0 + 0.8 * (-t * 60.0).exp()), |t| (t * 200.0).min(1.0) * (1.0 - t).sqrt()), 4.0)
}

struct Song {
    bpm: f32,
    beats: usize,
    out: Buf,
}

impl Song {
    fn new(bpm: f32, beats: usize) -> Self {
        Song { bpm, beats, out: vec![0.0; (beats as f32 * 60.0 / bpm * SR) as usize] }
    }
    fn at(&mut self, beat: f32, b: &[f32], gain: f32) {
        mix(&mut self.out, b, beat * 60.0 / self.bpm, gain);
    }
    /// `sour`: how far each note may be out of tune, in semitones.
    fn tune(&mut self, start: f32, tune: &[(f32, f32)], v: Voice, shift: f32, gain: f32, sour: f32) {
        let mut r = Rng(17 + start as u32);
        let mut at = start;
        for &(n, d) in tune {
            if n > 0.0 {
                let b = play(v, n + shift + sour * r.next(), d * 60.0 / self.bpm * 0.94);
                self.at(at, &b, gain);
            }
            at += d;
        }
    }
    /// Steps per beat taken from the pattern: 'x' is a hit.
    fn drums(&mut self, pattern: &str, per_beat: f32, b: &[f32], gain: f32) {
        let hits: Vec<bool> = pattern.chars().map(|c| c == 'x').collect();
        let steps = (self.beats as f32 * per_beat) as usize;
        for s in 0..steps {
            if hits[s % hits.len()] {
                self.at(s as f32 / per_beat, b, gain);
            }
        }
    }
    fn oompah(&mut self, chords: &[(f32, bool)], meter: usize, gain: f32) {
        for bar in 0..self.beats / meter {
            let (root, minor) = chords[bar % chords.len()];
            for q in 0..meter {
                let at = (bar * meter + q) as f32;
                let low = q == 0 || (meter == 4 && q == 2);
                if low {
                    let b = play(Voice::Brass, root - if q == 2 { 5.0 } else { 0.0 }, 0.8 * 60.0 / self.bpm);
                    self.at(at, &b, gain * 1.6);
                } else {
                    for k in [12.0, if minor { 15.0 } else { 16.0 }, 19.0] {
                        let b = play(Voice::Chip, root + k, 0.35 * 60.0 / self.bpm);
                        self.at(at, &b, gain * 0.22);
                    }
                }
            }
        }
    }
    /// Echo tails wrap round to the start, so the loop has no seam.
    fn done(self, room: f32, wet: f32, push: f32) -> Buf {
        let len = (self.beats as f32 * 60.0 / self.bpm * SR) as usize;
        let long = reverb(&self.out, room, wet);
        let mut out = long[..len].to_vec();
        for (i, x) in long[len..].iter().enumerate() {
            out[i % len] += x;
        }
        if push > 0.0 { drive(&out, push) } else { out }
    }
}

const WISH: Tune = &[
    (62., 1.), (67., 1.), (67., 0.5), (69., 0.5), (67., 0.5), (66., 0.5), (64., 1.), (64., 1.), (64., 1.), (69., 1.), (69., 0.5), (71., 0.5), (69., 0.5), (67., 0.5),
    (66., 1.), (62., 1.), (62., 1.), (71., 1.), (71., 0.5), (72., 0.5), (71., 0.5), (69., 0.5), (67., 1.), (64., 1.), (62., 0.5), (62., 0.5), (64., 1.), (69., 1.), (66., 1.), (67., 2.),
];
const JINGLE: Tune = &[
    (76., 1.), (76., 1.), (76., 2.), (76., 1.), (76., 1.), (76., 2.), (76., 1.), (79., 1.), (72., 1.5), (74., 0.5), (76., 4.),
    (77., 1.), (77., 1.), (77., 1.5), (77., 0.5), (77., 1.), (76., 1.), (76., 1.), (76., 0.5), (76., 0.5), (76., 1.), (74., 1.), (74., 1.), (76., 1.), (74., 2.), (79., 2.),
    (76., 1.), (76., 1.), (76., 2.), (76., 1.), (76., 1.), (76., 2.), (76., 1.), (79., 1.), (72., 1.5), (74., 0.5), (76., 4.),
    (77., 1.), (77., 1.), (77., 1.5), (77., 0.5), (77., 1.), (76., 1.), (76., 1.), (76., 0.5), (76., 0.5), (79., 1.), (79., 1.), (77., 1.), (74., 1.), (72., 4.),
];
const DECK: Tune = &[
    (79., 1.5), (77., 0.5), (76., 1.), (74., 1.), (72., 1.), (74., 1.), (76., 1.), (72., 1.), (74., 0.5), (76., 0.5), (77., 0.5), (74., 0.5), (76., 1.5), (74., 0.5), (72., 1.), (71., 1.), (72., 2.),
    (79., 1.5), (77., 0.5), (76., 1.), (74., 1.), (72., 1.), (74., 1.), (76., 1.), (72., 1.), (74., 0.5), (76., 0.5), (77., 0.5), (74., 0.5), (76., 1.5), (74., 0.5), (72., 1.), (71., 1.), (72., 2.),
    (74., 1.5), (76., 0.5), (77., 1.), (74., 1.), (76., 1.5), (77., 0.5), (79., 1.), (74., 1.), (76., 0.5), (78., 0.5), (79., 1.), (81., 0.5), (83., 0.5), (84., 1.), (83., 1.), (81., 1.), (79., 2.),
    (79., 1.5), (77., 0.5), (76., 1.), (74., 1.), (72., 1.), (74., 1.), (76., 1.), (72., 1.), (81., 0.5), (81., 0.5), (81., 0.5), (81., 0.5), (79., 1.5), (77., 0.5), (76., 1.), (74., 1.), (72., 2.),
];
const BELLS: Tune = &[(82., 1.), (81., 0.5), (82., 0.5), (79., 1.), (79., 0.5), (74., 0.5)];
const PLUM: Tune = &[
    (0., 1.), (79., 0.25), (76., 0.25), (79., 0.5), (78., 0.5), (75., 0.5), (76., 0.5), (74., 0.25), (74., 0.25), (74., 0.5), (73., 0.25), (73., 0.25), (73., 0.5),
    (72., 0.25), (72., 0.25), (72., 0.5), (71., 0.25), (76., 0.25), (72., 0.25), (76., 0.25), (71., 0.5),
];
const KING: Tune = &[
    (59., 0.5), (61., 0.5), (62., 0.5), (64., 0.5), (66., 0.5), (62., 0.5), (66., 1.), (65., 0.5), (61., 0.5), (65., 1.), (64., 0.5), (60., 0.5), (64., 1.),
    (59., 0.5), (61., 0.5), (62., 0.5), (64., 0.5), (66., 0.5), (62., 0.5), (66., 0.5), (71., 0.5), (69., 0.5), (66., 0.5), (62., 0.5), (66., 0.5), (69., 2.),
];
const REST_YE: Tune = &[
    (52., 1.), (52., 1.), (59., 1.), (59., 1.), (57., 1.), (55., 1.), (54., 1.), (52., 1.), (50., 1.), (52., 1.), (54., 1.), (55., 1.), (57., 1.), (59., 3.),
    (52., 1.), (52., 1.), (59., 1.), (59., 1.), (57., 1.), (55., 1.), (54., 1.), (52., 1.), (50., 1.), (52., 1.), (54., 1.), (55., 1.), (57., 1.), (59., 3.),
];
const SILENT: Tune = &[
    (67., 1.5), (69., 0.5), (67., 1.), (64., 3.), (67., 1.5), (69., 0.5), (67., 1.), (64., 3.), (74., 2.), (74., 1.), (71., 3.), (72., 2.), (72., 1.), (67., 3.),
    (69., 2.), (69., 1.), (72., 1.5), (71., 0.5), (69., 1.), (67., 1.5), (69., 0.5), (67., 1.), (64., 3.), (74., 2.), (74., 1.), (77., 1.5), (74., 0.5), (71., 1.), (72., 3.), (76., 3.),
    (72., 1.), (67., 1.), (64., 1.), (67., 1.5), (65., 0.5), (62., 1.), (60., 6.),
];
const AULD: Tune = &[
    (60., 1.), (65., 1.5), (65., 0.5), (65., 1.), (69., 1.), (67., 1.5), (65., 0.5), (67., 1.), (69., 1.), (65., 1.5), (65., 0.5), (69., 1.), (72., 1.), (74., 3.),
    (74., 1.), (72., 1.5), (69., 0.5), (69., 1.), (65., 1.), (67., 1.5), (65., 0.5), (67., 1.), (69., 1.), (65., 1.5), (62., 0.5), (62., 1.), (60., 1.), (65., 3.),
];

pub fn all() -> Vec<(String, Buf)> {
    let mut v = Vec::new();
    let m = |r: f32| (r, false);
    let n = |r: f32| (r, true);

    // Title: a kazoo band that has been standing in the cold
    let mut s = Song::new(168.0, 48);
    s.oompah(&[m(43.), m(43.), m(48.), m(45.), m(50.), m(47.), n(40.), m(50.)], 3, 0.26);
    s.tune(-1.0 + 1.0, &WISH[1..], Voice::Kazoo, 12.0, 0.3, 0.12);
    s.tune(24.0, &WISH[1..], Voice::Kazoo, 12.0, 0.3, 0.3);
    s.tune(24.0, &WISH[1..], Voice::Kazoo, 16.0, 0.18, 0.4);
    s.drums("xoo", 1.0, &kick(1.5), 0.5);
    s.drums("oxx", 1.0, &clap(3), 0.35);
    v.push(("music_title".into(), s.done(0.8, 0.15, 0.0)));

    // Monday: office synth, untuned since 1994, but now with a beat
    let mut s = Song::new(150.0, 64);
    s.oompah(&[m(48.), m(48.), m(48.), m(48.), m(53.), m(48.), m(50.), m(43.)], 4, 0.26);
    s.tune(0.0, JINGLE, Voice::Chip, 0.0, 0.16, 0.18);
    s.tune(0.0, JINGLE, Voice::Bells, 12.0, 0.12, 0.0);
    s.drums("xooo", 1.0, &kick(1.5), 0.45);
    s.drums("ooxo", 1.0, &clap(5), 0.4);
    s.drums("ox", 2.0, &hat(6, 0.05), 0.5);
    v.push(("music_0".into(), s.done(0.5, 0.1, 0.0)));

    // Tuesday: Deck the Halls at a rave for accountants
    let mut s = Song::new(158.0, 64);
    let roots = [48., 48., 43., 48., 48., 48., 43., 48., 43., 48., 50., 43., 48., 48., 53., 43.];
    for b in 0..64 {
        let r = roots[b / 4];
        for h in [0.25, 0.5, 0.75] {
            s.at(b as f32 + h, &play(Voice::Brass, r - 12.0 + if h == 0.5 { 12.0 } else { 0.0 }, 0.09), 0.5);
        }
    }
    s.tune(0.0, DECK, Voice::Chip, 0.0, 0.2, 0.0);
    s.tune(0.0, DECK, Voice::Kazoo, 12.0, 0.1, 0.1);
    s.drums("x", 1.0, &kick(3.0), 0.75);
    s.drums("ox", 1.0, &clap(8), 0.45);
    s.drums("ox", 2.0, &hat(9, 0.09), 0.7);
    v.push(("music_1".into(), s.done(0.5, 0.12, 1.4)));

    // Wednesday: Shchedryk, drifting sideways through a car park
    let mut s = Song::new(136.0, 64);
    for bar in 0..16 {
        let at = bar as f32 * 4.0;
        let r = [43., 41., 39., 38.][(bar / 2) % 4] - 12.0;
        s.tune(at, BELLS, Voice::Cowbell, 0.0, 0.85, 0.0);
        s.tune(at, BELLS, Voice::Chip, 0.0, 0.12, 0.0);
        if bar >= 8 {
            s.tune(at, BELLS, Voice::Bells, 12.0, 0.4, 0.0);
            s.tune(at, BELLS, Voice::Cowbell, -3.0, 0.3, 0.0);
        }
        s.at(at, &bass808(r, 0.5, 0.0), 0.4);
        s.at(at + 1.5, &bass808(r, 0.3, 0.0), 0.34);
        s.at(at + 2.5, &bass808(r + 12.0, 0.5, -12.0), 0.34);
    }
    s.drums("xooooxooooxooooo", 4.0, &kick(5.0), 0.5);
    s.drums("ooooxoooooooxoox", 4.0, &clap(11), 0.6);
    s.drums("x", 4.0, &hat(12, 0.03), 0.4);
    s.drums("ooooooooooooooooooooooooooxxxxxx", 8.0, &hat(13, 0.02), 0.5);
    v.push(("music_2".into(), s.done(0.7, 0.16, 2.2)));

    // Thursday: the Sugar Plum Fairy has a gym membership
    let mut s = Song::new(124.0, 64);
    for rep in 0..8 {
        let at = rep as f32 * 8.0;
        let shift = if rep % 4 == 3 { 5.0 } else { 0.0 };
        s.tune(at, PLUM, Voice::Bells, 12.0 + shift, 0.75, 0.0);
        s.tune(at, PLUM, Voice::Chip, 12.0 + shift, 0.14, 0.0);
        if rep >= 4 {
            s.tune(at, PLUM, Voice::Kazoo, shift, 0.14, 0.15);
        }
        for (b, r, d) in [(0.0, 40., 0.7), (1.5, 40., 0.3), (2.5, 43., 0.4), (4.0, 45., 0.7), (5.5, 47., 0.35), (6.5, 35., 0.6)] {
            s.at(at + b, &bass808(r - 12.0 + shift, d, 0.0), 0.4);
        }
    }
    s.drums("xooooooxooxooooo", 4.0, &kick(4.0), 0.5);
    s.drums("ooooxoooooooxooo", 4.0, &clap(21), 0.6);
    s.drums("xoxoxoxoxoxxxoxoxoxoxoxoxxxxxoxo", 4.0, &hat(22, 0.03), 0.45);
    v.push(("music_3".into(), s.done(0.9, 0.2, 1.8)));

    // Christmas Eve: the Mountain King has found the subwoofer
    let mut s = Song::new(164.0, 64);
    for rep in 0..4 {
        let at = rep as f32 * 16.0;
        let shift = if rep % 2 == 1 { 7.0 } else { 0.0 };
        s.tune(at, KING, Voice::Brass, shift, 0.55, 0.0);
        s.tune(at, KING, Voice::Chip, 12.0 + shift, 0.14, 0.0);
        if rep >= 2 {
            s.tune(at, KING, Voice::Kazoo, 24.0 + shift, 0.12, 0.2);
        }
        for b in 0..16 {
            s.at(at + b as f32 + 0.5, &bass808(35.0 + shift - if b % 8 >= 6 { 2.0 } else { 0.0 }, 0.16, 0.0), 0.8);
        }
    }
    s.drums("x", 1.0, &kick(6.0), 0.85);
    s.drums("ox", 1.0, &clap(31), 0.5);
    s.drums("oxxx", 4.0, &hat(32, 0.03), 0.5);
    v.push(("music_4".into(), s.done(0.5, 0.1, 2.0)));

    // Wellness: whales would like you to calm down
    let mut s = Song::new(92.0, 72);
    s.tune(0.0, SILENT, Voice::Muzak, 12.0, 0.35, 0.0);
    for bar in 0..24 {
        let r = [48., 48., 48., 48., 55., 55., 48., 48., 53., 53., 48., 48., 55., 55., 48., 48., 48., 55., 48., 48., 48., 48., 55., 48.][bar];
        for (q, k) in [0., 7., 16.].iter().enumerate() {
            s.at((bar * 3 + q) as f32, &play(Voice::Muzak, r + k, 1.2), 0.2);
        }
    }
    v.push(("music_wellness".into(), s.done(2.2, 0.45, 0.0)));

    // The Coal Mine: God Rest Ye, because nobody else here gets to
    let mut s = Song::new(104.0, 32);
    s.tune(0.0, REST_YE, Voice::Brass, 0.0, 0.8, 0.1);
    s.tune(0.0, REST_YE, Voice::Brass, -12.0, 0.8, 0.0);
    s.drums("xoxo", 1.0, &kick(3.0), 0.8);
    let clank = reson(&noise(0.2, 41, |t| (1.0 - t).powi(4)), |_| 2900.0, 90.0);
    s.drums("oxox", 1.0, &clank, 2.2);
    v.push(("music_coal".into(), s.done(1.8, 0.4, 1.5)));

    // The end: everyone is crying and nobody knows the words
    let mut s = Song::new(112.0, 32);
    s.oompah(&[m(41.), m(48.), m(41.), m(46.), m(41.), m(48.), n(50.), m(41.)], 4, 0.26);
    s.tune(0.0, &AULD[1..], Voice::Kazoo, 12.0, 0.28, 0.2);
    s.tune(0.0, &AULD[1..], Voice::Kazoo, 7.0, 0.12, 0.35);
    s.tune(0.0, &AULD[1..], Voice::Bells, 24.0, 0.14, 0.0);
    s.drums("xoxo", 1.0, &kick(1.5), 0.5);
    s.drums("oxox", 1.0, &clap(51), 0.35);
    v.push(("music_end".into(), s.done(1.0, 0.2, 0.0)));
    v
}
