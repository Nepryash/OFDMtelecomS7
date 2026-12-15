clear;
clc;
close all;

%% Parameters
sampleRate = 1e6;
centerFrequency = 1.5e9;
numBits = 32;
bits = repmat([1 0], 1, 16);
trellis = poly2trellis(7, [171 133]);
encodedBits = convenc(bits, trellis);
interleavedBits = matintrlv(encodedBits, 8, 8);
disp(bits)
txSymbols = pskmod(interleavedBits(:), 4, pi/4, ...
    'gray', 'InputType', 'bit');
samplesPerSymbol = 4;

txFilter = comm.RaisedCosineTransmitFilter( ...
    'Shape', 'Square root', ...
    'RolloffFactor', 0.35, ...
    'FilterSpanInSymbols', 10, ...
    'OutputSamplesPerSymbol', samplesPerSymbol);
%% Transmitter
tx = sdrtx('Pluto');
tx.RadioID = 'usb:0';
tx.BasebandSampleRate = sampleRate;
tx.CenterFrequency = centerFrequency;
tx.Gain = -30;

%% Receiver
rx = sdrrx('Pluto');
rx.RadioID = 'usb:0';
rx.BasebandSampleRate = sampleRate;
rx.CenterFrequency = centerFrequency;
rx.GainSource = 'Manual';
rx.Gain = 35;
rx.SamplesPerFrame = 10000;
rx.OutputDataType = 'double';

%% Start continuous transmission
transmitRepeat(tx, txSymbols);
%% Receive samples
rx();  % Discard first capture

for counter = 1:20

    [rxdata, datavalid, overflow] = rx();

    if datavalid && ~overflow
        break;
    end

end

%% Stop radio
release(tx);
release(rx);
%% Matched filter
pulse = rcosdesign(0.35, 10, samplesPerSymbol, 'sqrt').';

filteredSamples = conv(rxdata, pulse);
%% Check received data
disp(datavalid)
disp(overflow)

if ~datavalid || overflow
    error('No valid capture received');
end

%% Remove DC offset
rxdata = rxdata - mean(rxdata);

%% Display received samples
disp(rxdata(1:10))
receivedSymbols = filteredSamples;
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
