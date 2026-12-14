// Smoke 02: arithmetic, recursion, Math, number formatting.
function fact(n) { return n <= 1 ? 1 : n * fact(n - 1); }
print('1+2=' + (1 + 2));
print('fact(10)=' + fact(10));
print('Math.sqrt(2)=' + Math.sqrt(2));
print('0.1+0.2=' + (0.1 + 0.2));
print('1e21=' + 1e21);
print('SMOKE arith OK');
