// Creates every sound in assets/sounds from scratch, so there is nothing to
// license. Change a recipe and run: node tools/make-sounds.js
// Everything tonal is in D minor, so sounds that overlap stay in tune.
const fs = require("node:fs");
const path = require("node:path");

const RATE = 44100;
const OUT = path.join(__dirname, "..", "assets", "sounds");

let noiseSeed = 1;
const noise = () => {
    noiseSeed = (Math.imul(noiseSeed, 1664525) + 1013904223) >>> 0;
    return noiseSeed / 2147483648 - 1;
};
const note = (semitonesFromD4) => 293.66 * 2 ** (semitonesFromD4 / 12);
const silence = (seconds) => new Float32Array(Math.ceil(seconds * RATE));

function add(target, source, at = 0, gain = 1) {
    const start = Math.round(at * RATE);
    for (let i = 0; i < source.length && start + i < target.length; i++)
        target[start + i] += source[i] * gain;
}

// Partials of a small bell: [frequency ratio, loudness, decay speed]
const BELL = [[1, 1, 1], [2, 0.45, 1.6], [3.01, 0.22, 2.4], [4.2, 0.12, 3.6], [5.43, 0.07, 5]];

function bell(frequency, length, { attack = 0.003, decay = 5 } = {}) {
    const out = silence(length);
    for (let i = 0; i < out.length; i++) {
        const t = i / RATE;
        let value = 0;
        for (const [ratio, loudness, speed] of BELL)
            value += loudness * Math.sin(2 * Math.PI * frequency * ratio * t) *
                Math.exp((-t * decay * speed) / length);
        out[i] = value * 0.5 * Math.min(1, t / attack);
    }
    return out;
}

// A soft held tone: a few slightly detuned partials.
function pad(frequency, length, { attack = 0.15, release = 0.4 } = {}) {
    const out = silence(length);
    for (let i = 0; i < out.length; i++) {
        const t = i / RATE;
        let value = 0;
        for (const detune of [0.996, 1, 1.005])
            for (let harmonic = 1; harmonic <= 5; harmonic++)
                value += Math.sin(2 * Math.PI * frequency * detune * harmonic * t) / harmonic ** 1.7;
        out[i] = value * 0.2 * Math.min(1, t / attack, (length - t) / release);
    }
    return out;
}

// A sine that slides between two pitches: thumps and falls.
function slide(from, to, length, decay = 6) {
    const out = silence(length);
    let phase = 0;
    for (let i = 0; i < out.length; i++) {
        const t = i / out.length;
        phase += (2 * Math.PI * from * (to / from) ** t) / RATE;
        out[i] = Math.sin(phase) * Math.exp(-t * decay) * Math.min(1, i / 90);
    }
    return out;
}

// Noise through a sliding band-pass filter: anything made of paper or air.
function swish(length, from, to, { q = 1.2, peak = 0.35 } = {}) {
    const out = silence(length);
    let low = 0;
    let band = 0;
    let soft = 0;
    for (let i = 0; i < out.length; i++) {
        const t = i / out.length;
        const f = 2 * Math.sin((Math.PI * from * (to / from) ** t) / RATE);
        low += f * band;
        band += f * (noise() - low - band / q);
        const envelope = t < peak ? t / peak : (1 - t) / (1 - peak);
        soft += (band - soft) * 0.22; // takes the hiss off
        out[i] = soft * envelope ** 1.6;
    }
    return out;
}

// A small hall: four delay loops and two diffusers.
function reverb(input, amount, tail = 1) {
    const out = silence(input.length / RATE + tail);
    const wet = silence(out.length / RATE);
    for (const [delay, feedback] of [[1557, 0.8], [1617, 0.79], [1491, 0.81], [1422, 0.82]]) {
        const loop = new Float32Array(delay);
        let dull = 0;
        for (let i = 0; i < out.length; i++) {
            const value = loop[i % delay];
            dull = value * 0.7 + dull * 0.3;
            loop[i % delay] = (input[i] ?? 0) + dull * feedback;
            wet[i] += value * 0.25;
        }
    }
    for (const delay of [225, 556]) {
        const buffer = new Float32Array(delay);
        for (let i = 0; i < wet.length; i++) {
            const held = buffer[i % delay];
            buffer[i % delay] = wet[i] + held * 0.5;
            wet[i] = held - wet[i] * 0.5;
        }
    }
    for (let i = 0; i < out.length; i++) {
        const fade = Math.min(1, (out.length - i) / (0.25 * RATE));
        out[i] = ((input[i] ?? 0) + wet[i] * amount) * fade;
    }
    return out;
}

// Plays [semitone, start time, loudness] bells one after another.
function melody(notes, ring, options) {
    const out = silence(Math.max(...notes.map(([, at]) => at)) + ring);
    for (const [semitone, at, gain = 1] of notes)
        add(out, bell(note(semitone), ring, options), at, gain);
    return out;
}

// name: [loudest sample, recipe]
const SOUNDS = {
    // Cards
    draw: [0.3, () => swish(0.13, 900, 2600)],
    card: [0.55, () => {
        const out = silence(0.2);
        add(out, swish(0.05, 5200, 1300, { peak: 0.04 }), 0, 1.3);
        add(out, slide(210, 70, 0.14), 0, 0.55);
        return out;
    }],
    shuffle: [0.4, () => {
        const out = silence(0.75);
        for (let i = 0; i < 16; i++)
            add(out, swish(0.05, 1300 + (i % 4) * 300, 2400, { peak: 0.1 }), 0.02 + i * 0.036, 0.5 + (i % 3) * 0.25);
        add(out, swish(0.09, 2600, 900, { peak: 0.05 }), 0.63, 1.2);
        return out;
    }],
    points: [0.4, () => reverb(bell(note(0), 0.55, { decay: 6 }), 0.25, 0.4)],
    turn: [0.22, () => reverb(melody([[12, 0], [19, 0.09]], 0.5), 0.35, 0.5)],
    click: [0.25, () => bell(note(24), 0.09, { decay: 7 })],

    // Specials
    echo: [0.5, () => {
        const out = silence(1.5);
        for (let i = 0; i < 4; i++)
            add(out, bell(note(12), 0.6, { decay: 6 }), i * 0.21, 0.55 ** i);
        return reverb(out, 0.5, 0.8);
    }],
    mirror: [0.5, () => {
        // The same phrase forwards, then backwards.
        const phrase = melody([[7, 0], [12, 0.1], [15, 0.2]], 0.35, { decay: 6 });
        const out = silence(1.15);
        add(out, phrase);
        add(out, phrase.slice().reverse(), 0.5);
        return reverb(out, 0.4, 0.6);
    }],
    shield: [0.6, () => {
        const out = silence(0.9);
        for (const [ratio, gain] of [[1, 1], [1.51, 0.7], [2.33, 0.5], [3.17, 0.35]])
            add(out, bell(note(-12) * ratio, 0.85, { decay: 7 }), 0, gain);
        add(out, slide(150, 55, 0.2), 0, 1.4);
        return reverb(out, 0.4, 0.7);
    }],
    swap: [0.45, () => {
        const out = silence(0.7);
        add(out, swish(0.32, 900, 4200), 0, 1);
        add(out, swish(0.32, 4200, 900), 0.24, 1);
        add(out, melody([[5, 0.04], [12, 0.28]], 0.35), 0, 0.35);
        return reverb(out, 0.25, 0.4);
    }],
    hallows: [0.75, () => {
        const out = silence(2.2);
        for (const semitone of [-24, -17, -12, -9])
            add(out, pad(note(semitone), 2, { attack: 0.35, release: 0.9 }), 0, 0.8);
        add(out, slide(90, 32, 1, 4), 0, 1.6);
        add(out, melody([[12, 0], [15, 0.14], [19, 0.28], [24, 0.42]], 1.2), 0.15, 0.35);
        return reverb(out, 0.6, 1.2);
    }],

    // Results
    bust: [0.8, () => {
        const out = silence(1);
        add(out, slide(170, 36, 0.6, 4), 0, 2);
        add(out, swish(0.3, 1500, 250, { peak: 0.02 }), 0, 1.1);
        for (const [semitone, at] of [[-5, 0.02], [-6, 0.2], [-11, 0.38]])
            add(out, pad(note(semitone - 7), 0.5, { attack: 0.02, release: 0.35 }), at, 0.9);
        return reverb(out, 0.35, 0.6);
    }],
    limit: [0.65, () => {
        const out = melody([[0, 0], [3, 0.07], [7, 0.14], [12, 0.21], [15, 0.28], [19, 0.35]], 0.9);
        add(out, pad(note(-12), 1, { attack: 0.05, release: 0.6 }), 0.1, 0.8);
        return reverb(out, 0.45, 0.8);
    }],
    place: [0.6, () => {
        const out = melody([[7, 0], [7, 0.13], [12, 0.26, 1.2]], 0.9);
        add(out, pad(note(0), 0.9, { attack: 0.04, release: 0.6 }), 0.26, 0.7);
        return reverb(out, 0.45, 0.8);
    }],
    win: [0.75, () => {
        // Ends on D major, the only bright chord in the game.
        const out = silence(3);
        add(out, melody([[0, 0], [5, 0.16], [7, 0.32], [12, 0.48], [16, 0.72], [19, 0.8], [24, 0.88]], 1.6));
        for (const semitone of [-12, -5, 0, 4])
            add(out, pad(note(semitone), 1.9, { attack: 0.06, release: 1.2 }), 0.72, 0.6);
        return reverb(out, 0.5, 1.2);
    }],
    lose: [0.55, () => {
        const out = silence(2.4);
        add(out, melody([[7, 0], [5, 0.24], [3, 0.48], [0, 0.78]], 1.2));
        add(out, pad(note(-12), 1.4, { attack: 0.1, release: 1 }), 0.78, 0.7);
        return reverb(out, 0.5, 1);
    }],
};

function save(name, samples, loudest) {
    const peak = samples.reduce((max, value) => Math.max(max, Math.abs(value)), 0);
    const data = Buffer.alloc(44 + samples.length * 2);
    data.write("RIFF", 0);
    data.writeUInt32LE(36 + samples.length * 2, 4);
    data.write("WAVEfmt ", 8);
    data.writeUInt32LE(16, 16);
    data.writeUInt16LE(1, 20); // PCM
    data.writeUInt16LE(1, 22); // mono
    data.writeUInt32LE(RATE, 24);
    data.writeUInt32LE(RATE * 2, 28);
    data.writeUInt16LE(2, 32);
    data.writeUInt16LE(16, 34);
    data.write("data", 36);
    data.writeUInt32LE(samples.length * 2, 40);
    samples.forEach((value, i) =>
        data.writeInt16LE(Math.round((value / peak) * loudest * 32767), 44 + i * 2));
    fs.writeFileSync(path.join(OUT, `${name}.wav`), data);
    console.log(`${name.padEnd(8)} ${(samples.length / RATE).toFixed(2)} s`);
}

fs.mkdirSync(OUT, { recursive: true });
for (const [name, [loudest, recipe]] of Object.entries(SOUNDS)) save(name, recipe(), loudest);
