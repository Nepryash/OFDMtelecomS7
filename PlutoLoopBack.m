clear;
clc;
close all;

%% Parameters
sampleRate = 1e6;
centerFrequency = 1.5e9;
signalFrequency = 50e3;

%% Generate waveform
t = (0:9999)' / sampleRate;

waveform = 0.5 * exp(1j*2*pi*signalFrequency*t);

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


%% Show which bit pair produced each complex symbol
bitPairs = reshape(interleavedBits, 2, []).';

disp('Bit pairs and their QPSK symbols:');
disp(table(bitPairs, txSymbols));
txFilter = comm.RaisedCosineTransmitFilter( ...
    'Shape', 'Square root', ...
    'RolloffFactor', 0.35, ...
    'FilterSpanInSymbols', 10, ...
    'OutputSamplesPerSymbol', samplesPerSymbol);
%% Start continuous transmission
transmitRepeat(tx, waveform);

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

%% Plot time domain
figure;

subplot(2,1,1);
plot(real(waveform(1:100)));
title('Transmitted signal');
grid on;

subplot(2,1,2);
plot(real(rxdata(1:100)));
title('Received signal');
grid on;

%% Calculate frequency spectrum
N = length(rxdata);
f = (-N/2:N/2-1)*sampleRate/N;

txSpectrum = fftshift(fft(waveform));
rxSpectrum = fftshift(fft(rxdata));

%% Plot frequency domain
figure;

subplot(2,1,1);
plot(f/1000,20*log10(abs(txSpectrum)+eps));
title('Transmitted spectrum');
xlabel('Frequency (kHz)');
ylabel('Magnitude (dB)');
grid on;

subplot(2,1,2);
plot(f/1000,20*log10(abs(rxSpectrum)+eps));
title('Received spectrum');
xlabel('Frequency (kHz)');
ylabel('Magnitude (dB)');
grid on;

