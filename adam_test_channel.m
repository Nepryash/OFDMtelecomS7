function capture = adam_test_channel(waveform)
% Offline test only: delayed waveform with carrier offset and phase rotation.
n=(0:numel(waveform)-1).';
capture=[zeros(137,1); waveform(1:end-137)];
capture=0.6*capture.*exp(1j*(0.7+2*pi*8500*n/1e6));
end
