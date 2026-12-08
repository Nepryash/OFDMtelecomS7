numBits = 32;
bits = repmat([1 0], 1, 16);
trellis = poly2trellis(7, [171 133]);
encodedBits = convenc(bits, trellis);
decodedBits = vitdec(encodedBits, trellis, 5 * (7 - 1), ...
    'trunc', 'hard');
numErrors = sum(bits ~= decodedBits);
fprintf('Bits = %d\n', bits);
fprintf('encoded: %d\n', encodedBits);
fprintf('Decoded bit errors: %d\n', numErrors);
disp(numBits)
