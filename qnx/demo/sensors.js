// Demo: deterministic simulated sensor feed.
//
// A linear congruential generator with a fixed seed produces the same
// 24 ticks on every run and on every platform, so the demo output in
// evidence/ is byte-for-byte reproducible. The feed models one day
// (one tick = one hour) of a cold store: a slow temperature drift, a
// humidity cycle, door openings at ticks 6 and 18, and a compressor
// fault injected at tick 17 (temperature climbs, vibration spikes)
// that clears again at tick 21.
function makeSensorFeed(seed) {
    var state = seed >>> 0;
    function rnd() {
        state = (state * 1664525 + 1013904223) >>> 0;
        return state / 4294967296;
    }
    var feed = [];
    var i, temp, hum, vib, door;
    for (i = 0; i < 24; i++) {
        temp = 4.6 + 2.7 * Math.sin(i / 3.5) + (rnd() - 0.5) * 0.8;
        hum = 70 + 12 * Math.sin(i / 5.0 + 1.0) + (rnd() - 0.5) * 4;
        vib = 0.6 + rnd() * 0.7;
        door = (i === 6 || i === 18);
        if (door) {
            temp += 1.6;             // warm air rushes in
            hum += 9;
        }
        if (i >= 17 && i <= 20) {    // compressor fault window
            temp += (i - 16) * 2.6;  //  +2.6, +5.2, +7.8, +10.4
            vib = 5.2 + rnd() * 1.4; //  bearing rattle
            hum += 3;
        }
        feed.push({
            tick: i,
            tempC: Math.round(temp * 10) / 10,
            humidityPct: Math.round(hum),
            vibrationMmS: Math.round(vib * 10) / 10,
            doorOpen: door
        });
    }
    return feed;
}
