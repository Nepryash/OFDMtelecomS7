function waveform = adam_waveform(symbols)
% Turn the existing modulator's 14 symbols into a radio waveform.
persistent pulse preamble
if isempty(pulse)
    pulse = rcosdesign(0.35,10,4,'sqrt').';
    preamble = adam_preamble;
end
packet = [zeros(32,1); preamble; symbols(:); zeros(32,1)];
upsampled = zeros(4*numel(packet),1);
upsampled(1:4:end) = packet;
shaped = conv(upsampled,pulse);
shaped = 0.7*shaped/max(abs(shaped));
% A larger USB frame gives the host more time to process each capture.
waveform = repmat(shaped,16,1);
end
