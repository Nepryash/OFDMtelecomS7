clear;
clc;
close all;

%% Parameters
sampleRate = 1e6;
centerFrequency = 1.5e9;
samplesPerSymbol = 4;
numBits = 32;

%% Generate input bits
bits = repmat([1 0], 1, numBits/2);

%% Convolutional encoding
trellis = poly2trellis(7, [171 133]);

encodedBits = convenc(bits, trellis);

%% Interleaving
interleavedBits = matintrlv(encodedBits, 8, 8);

%% QPSK modulation
txSymbols = pskmod(interleavedBits(:), 4, pi/4, ...
    'gray', 'InputType', 'bit');

%% Transmitter filter
txFilter = comm.RaisedCosineTransmitFilter( ...
    'Shape', 'Square root', ...
    'RolloffFactor', 0.35, ...
    'FilterSpanInSymbols', 10, ...
    'OutputSamplesPerSymbol', samplesPerSymbol);

%% Create waveform

longSymbols = repmat(txSymbols, 100, 1);

reset(txFilter);
waveform = txFilter(longSymbols);

waveform = waveform(129:end);
%% Configure transmitter
tx = sdrtx('Pluto');

tx.RadioID = 'usb:0';
tx.BasebandSampleRate = sampleRate;
tx.CenterFrequency = centerFrequency;
tx.Gain = -30;

%% Configure receiver
rx = sdrrx('Pluto');

rx.RadioID = 'usb:0';
rx.BasebandSampleRate = sampleRate;
rx.CenterFrequency = centerFrequency;
rx.GainSource = 'Manual';
rx.Gain = 35;
rx.SamplesPerFrame = 10000;
rx.OutputDataType = 'double';

%% Start transmission and receive samples
try
    transmitRepeat(tx,waveform);

    % Discard first capture
    rx();

    for counter = 1:20

        [rxdata, datavalid, overflow] = rx();

        if datavalid && ~overflow
            break;
        end

    end

catch ME
    release(tx);
    release(rx);
    rethrow(ME);
end

%% Stop radio
release(tx);
release(rx);

%% Check received data
disp(datavalid)
disp(overflow)

if ~datavalid || overflow
    error('No valid capture received');
end

%% Matched filter
rxFilter = comm.RaisedCosineReceiveFilter( ...
    'Shape', 'Square root', ...
    'RolloffFactor', 0.35, ...
    'FilterSpanInSymbols', 10, ...
    'InputSamplesPerSymbol', samplesPerSymbol, ...
    'DecimationFactor', 1);

samples = rxFilter(rxdata);

filteredSamples = samples(2:samplesPerSymbol:end);

%% Spectrum analysis
N = length(rxdata);

txSignal = repmat(waveform, ceil(N/length(waveform)), 1);

txSignal = txSignal(1:N);

% Create spectrum analyzer
spectrum = spectrumAnalyzer( ...
    'SampleRate', sampleRate, ...
    'PlotAsTwoSidedSpectrum', true, ...
    'ShowLegend', true, ...
    'ChannelNames', {'Transmitted', 'Received'}, ...
    'Title', 'QPSK Transmitted and Received Spectrum');

% Display both signals
spectrum([txSignal rxdata]);

%% Extract and correct received symbols
phaseOffset = angle(-mean(filteredSamples.^4))/4;

correctedSymbols = filteredSamples * exp(-1j*phaseOffset);

fprintf('Phase offset: %.2f degrees\n', rad2deg(phaseOffset));

%% QPSK demodulation
%% Resolve phase ambiguity
bestMatches = 0;
receivedBits = [];

for k = 0:3
    rotated = correctedSymbols * exp(1j*k*pi/2);

    testBits = pskdemod(rotated, 4, pi/4, ...
        'gray', 'OutputType', 'bit');

    matches = strfind(testBits(:).', interleavedBits(:).');

    if length(matches) > bestMatches
        bestMatches = length(matches);
        receivedBits = testBits;
    end
end

fprintf('Correct frames: %d\n', bestMatches);

%% Deinterleaving
%restoredBits = matdeintrlv(receivedBits, 8, 8);

%% Viterbi decoding
%decodedBits = vitdec(restoredBits, trellis, ...
%    30, 'trunc', 'hard');

%% Display bitstreams
fprintf('Input bits:         ');
fprintf('%d', bits);
fprintf('\n');

fprintf('Encoded bits:       ');
fprintf('%d', encodedBits);
fprintf('\n');

fprintf('Interleaved bits:   ');
fprintf('%d', interleavedBits);
fprintf('\n');

fprintf('Received bits:      ');
fprintf('%d', receivedBits);
fprintf('\n');

fprintf('Deinterleaved bits: ');
%fprintf('%d', restoredBits);
fprintf('\n');

fprintf('Decoded bits:       ');
%fprintf('%d', decodedBits);
fprintf('\n');

%% Calculate bit error performance
scatterplot(txSymbols);
title('Transmitted QPSK');

scatterplot(filteredSamples);
title('Before phase correction');

scatterplot(correctedSymbols);
title('After phase correction');

