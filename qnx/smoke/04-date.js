// Smoke 04: date/time provider — the phase-1 flagged risk point.
// duk_config.h for QNX derives from QNX 6.5-era assumptions; these lines
// show whether time(), localtime/gmtime and msec resolution behave on 8.0.
var now = Date.now();
print('Date.now()=' + now);
print('now>0: ' + (now > 0));
var epoch = new Date(0);
print('epoch iso=' + epoch.toISOString());
var d = new Date(1704067200000);  // 2024-01-01T00:00:00.000Z
print('iso=' + d.toISOString());
print('utcYear=' + d.getUTCFullYear());
print('utcMonth=' + d.getUTCMonth());
print('tzOffsetMin=' + d.getTimezoneOffset());
print('SMOKE date OK');
