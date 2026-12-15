numBits = 32;
bits = repmat([1 0], 1, 16);
trellis = poly2trellis(7, [171 133]);
encodedBits = convenc(bits, trellis);
decodedBits = vitdec(encodedBits, trellis, 5 * (7 - 1), ...
    'trunc', 'hard');
numErrors = sum(bits ~= decodedBits);
interleavedBits = matintrlv(encodedBits, 8, 8);
disp(numBits)
txSymbols = pskmod(interleavedBits(:), 4, pi/4, ...
    'gray', 'InputType', 'bit');

%% Display the bitstreams
fprintf('Input bits:       ');
fprintf('%d', bits);
fprintf('\n');

fprintf('Encoded bits:     ');
fprintf('%d', encodedBits);
fprintf('\n');

fprintf('Interleaved bits: ');
fprintf('%d', interleavedBits);
fprintf('\n');

%% Show which bit pair produced each complex symbol
bitPairs = reshape(interleavedBits, 2, []).';

disp('Bit pairs and their QPSK symbols:');
disp(table(bitPairs, txSymbols));

%% Plot the transmitted constellation
figure;
scatter(real(txSymbols), imag(txSymbols), 60, 'filled');
grid on;
axis equal;
xlim([-1.5 1.5]);
ylim([-1.5 1.5]);
xlabel('In-phase (I)');
ylabel('Quadrature (Q)');
title('Transmitted QPSK symbols');

%% Pulse shaping: QPSK symbols -> complex I/Q samples
sampleRate = 1e6;
samplesPerSymbol = 4;

txFilter = comm.RaisedCosineTransmitFilter( ...
    'Shape', 'Square root', ...
    'RolloffFactor', 0.35, ...
    'FilterSpanInSymbols', 10, ...
    'OutputSamplesPerSymbol', samplesPerSymbol);

% Zero guards separate repetitions and let the filter settle.
% These are waveform guards, not encoder tail bits.
guard = zeros(10,1);
txSamples = txFilter([guard; txSymbols(:); guard]);

% Keep the waveform within Pluto's input range
txSamples = 0.7 * txSamples / max(abs(txSamples));

%% Configure ADALM-Pluto
tx = sdrtx('Pluto', ...
    'RadioID', 'usb:0', ...
    'CenterFrequency', 1.5e9, ...
    'BasebandSampleRate', sampleRate, ...
    'Gain', -30);

%% Start repeated transmission
transmitRepeat(tx, txSamples);

disp('Transmitting. Run release(tx) to stop.');


rx = sdrrx('Pluto', ...
    'RadioID', 'usb:0', ...
    'CenterFrequency', 1.5e9, ...
    'BasebandSampleRate', sampleRate, ...
    'SamplesPerFrame', 8192, ...
    'GainSource', 'Manual', ...
    'Gain', 10, ...
    'OutputDataType', 'double');
info(rx)
rx();
rxSamples = rx();

for counter = 1:20
    [data,datavalid,overflow] = rxPluto();
    % Check for overflow of received samples.
    if (overflow) % dropped samples
        disp('samples dropped');
    else
        rxLogNoOverflow(data);
    end
    % Check for overflow and validity of received data.
    if ~(overflow) % no dropped samples
        if ~(datavalid) % received desired data
            rxLogDataValid(data);
        end
    else
        disp('no valid data received');
    end
end
%% Stop radio
release(tx);
release(rx);

%% Matched filter
pulse = rcosdesign(0.35, 10, samplesPerSymbol, 'sqrt').';

filteredSamples = conv(rxSamples, pulse);

%% Display received signal
figure;
plot(abs(filteredSamples));
title('Received signal after matched filtering');
xlabel('Samples');
ylabel('Magnitude');
grid on;

receivedBits = pskdemod(receivedSymbols, 4, pi/4, ...
    'gray', 'OutputType', 'bit');

restoredBits = matdeintrlv(receivedBits, 8, 8);

decodedBits = vitdec(restoredBits, trellis, ...
    30, 'trunc', 'hard');

%% Display the bitstreams
fprintf('Received bits:     ');
fprintf('%d', receivedBits);
fprintf('\n');
fprintf('Decoded bits:     ');
fprintf('%d', decodedBits);
fprintf('\n');

fprintf('DeInterleaved bits: ');
fprintf('%d', restoredBits);
fprintf('\n');
