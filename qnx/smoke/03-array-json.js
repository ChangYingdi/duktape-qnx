// Smoke 03: arrays, higher-order functions, JSON round-trip.
var a = [1, 2, 3, 4, 5];
print('map=' + a.map(function (x) { return x * x; }).join(','));
print('filter=' + a.filter(function (x) { return x % 2; }).join(','));
print('reduce=' + a.reduce(function (p, c) { return p + c; }, 0));
var o = { os: 'qnx', n: 42, arr: [1, 'two', true] };
var s = JSON.stringify(o);
print('json=' + s);
var p = JSON.parse(s);
print('roundtrip=' + (p.os === 'qnx' && p.n === 42 && p.arr[1] === 'two'));
print('SMOKE array-json OK');
