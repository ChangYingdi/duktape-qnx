// Demo: scriptable cold-chain storage controller, control loop.
//
// The "application" half of the demo: it consumes the rules (rules.js,
// JSON) and the sensor feed (sensors.js), evaluates the rules once per
// tick, drives four actuators (fan, heater, dehumidifier, alarm) and
// prints a trace an operator could watch on the device console. At the
// end it emits a one-line JSON status — the shape a real unit would
// report upstream to fleet management.
//
// Runs under the ported `duk` on QNX 8.0; no host code involved.
(function () {
    var rules = JSON.parse(RULES_JSON);
    var feed = makeSensorFeed(20261201);
    var i, s, line;

    var act = { fan: false, heater: false, dehumidifier: false, alarm: false };
    var stats = {
        ticks: 0, fanTicks: 0, heaterTicks: 0, dehumTicks: 0,
        alarmTicks: 0, stateChanges: 0, maxTempC: -999, maxVibrationMmS: 0
    };

    function setActuator(name, on, tick, why) {
        if (act[name] !== on) {
            act[name] = on;
            stats.stateChanges++;
            print('>> t=' + tick + ' ' + name.toUpperCase() + ' -> ' +
                  (on ? 'ON' : 'OFF') + ' (' + why + ')');
        }
    }
    function fmt(n) { return (n < 10 ? '0' : '') + n; }

    print('=== COLDSTORE DEMO on Duktape ' + Duktape.version +
          ' (' + Duktape.env + ') ===');
    print('device=' + rules.device + ' rules=' + RULES_JSON);

    for (i = 0; i < feed.length; i++) {
        s = feed[i];
        stats.ticks++;
        if (s.tempC > stats.maxTempC) { stats.maxTempC = s.tempC; }
        if (s.vibrationMmS > stats.maxVibrationMmS) {
            stats.maxVibrationMmS = s.vibrationMmS;
        }

        setActuator('fan', s.tempC > rules.tempFanOnC, s.tick,
                    'temp ' + s.tempC + 'C vs fan-on ' + rules.tempFanOnC + 'C');
        setActuator('heater', s.tempC < rules.tempHeaterOnC, s.tick,
                    'temp ' + s.tempC + 'C vs heater-on ' + rules.tempHeaterOnC + 'C');
        setActuator('dehumidifier', s.humidityPct > rules.humidityDehumOnPct,
                    s.tick, 'humidity ' + s.humidityPct + '% vs ' +
                    rules.humidityDehumOnPct + '%');
        var alarmNow = s.vibrationMmS > rules.vibrationAlarmMmS ||
                       s.tempC > rules.tempAlarmHighC;
        if (alarmNow && !act.alarm) {
            print('!! t=' + s.tick + ' ALARM raised: ' +
                  (s.vibrationMmS > rules.vibrationAlarmMmS
                      ? 'vibration ' + s.vibrationMmS + ' mm/s'
                      : 'temp ' + s.tempC + 'C'));
        }
        if (!alarmNow && act.alarm) {
            print('!! t=' + s.tick + ' ALARM cleared');
        }
        act.alarm = alarmNow;

        if (act.fan) { stats.fanTicks++; }
        if (act.heater) { stats.heaterTicks++; }
        if (act.dehumidifier) { stats.dehumTicks++; }
        if (act.alarm) { stats.alarmTicks++; }

        line = 't=' + fmt(s.tick) +
               ' temp=' + s.tempC.toFixed(1) + 'C' +
               ' hum=' + s.humidityPct + '%' +
               ' vib=' + s.vibrationMmS.toFixed(1) + 'mm/s' +
               ' door=' + (s.doorOpen ? 'OPEN' : 'shut') +
               ' | fan=' + (act.fan ? 'ON' : 'off') +
               ' heater=' + (act.heater ? 'ON' : 'off') +
               ' dehum=' + (act.dehumidifier ? 'ON' : 'off') +
               ' alarm=' + (act.alarm ? 'ALARM' : 'ok');
        print(line);
    }

    print('--- summary after ' + stats.ticks + ' ticks ---');
    print('fan_ticks=' + stats.fanTicks +
          ' heater_ticks=' + stats.heaterTicks +
          ' dehum_ticks=' + stats.dehumTicks +
          ' alarm_ticks=' + stats.alarmTicks +
          ' state_changes=' + stats.stateChanges);
    print('max_temp=' + stats.maxTempC.toFixed(1) + 'C' +
          ' max_vibration=' + stats.maxVibrationMmS.toFixed(1) + 'mm/s');
    print('STATUS_JSON ' + JSON.stringify({
        device: rules.device,
        ticks: stats.ticks,
        alarmTicks: stats.alarmTicks,
        maxTempC: stats.maxTempC,
        engine: 'duktape-' + Duktape.version,
        env: Duktape.env
    }));
    print('=== COLDSTORE DEMO DONE ===');
})();
