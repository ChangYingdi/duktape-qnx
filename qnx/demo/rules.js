// Demo: scriptable cold-chain storage controller, rules file.
//
// On a real device this JSON blob is the part that ships over the wire
// (fleet management push, config update) — the firmware never changes,
// only the rules do. controller.js parses it with JSON.parse and drives
// the control loop from it. Loaded by the `duk` command line before
// sensors.js and controller.js (same context, evaluated in order).
var RULES_JSON = '{' +
    '"device": "coldstore-1",' +
    '"tempFanOnC": 8.0,' +        // cold store: fan (circulation) above this
    '"tempHeaterOnC": 2.0,' +     // heater (defrost guard) below this
    '"humidityDehumOnPct": 85,' + // dehumidifier above this
    '"vibrationAlarmMmS": 4.5,' + // vibration alarm threshold
    '"tempAlarmHighC": 12.0' +    // cargo-at-risk alarm threshold
    '}';
