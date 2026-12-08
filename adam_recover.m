function [data,found,metrics] = adam_recover(samples)
% Recover one short QPSK packet from a capture; no payload bits are supplied.
persistent pulse preamble coarse
if isempty(pulse)
    pulse = rcosdesign(0.35,10,4,'sqrt').';
    preamble = adam_preamble;
    coarse = comm.CoarseFrequencyCompensator('Modulation','QPSK', ...
        'SampleRate',1e6,'FrequencyResolution',50);
end
data = complex(zeros(14,1));
found = false;
metrics = zeros(4,1); % correlation, frequency offset, power, peak magnitude
x = double(samples(:));
metrics(3) = mean(abs(x).^2);
metrics(4) = max(abs(x));
if any(~isfinite(x)) || ~any(x), return; end
x = x-mean(x);
[x,offset] = coarse(x);
y = conv(x,pulse);
L = numel(preamble);
best = 0;
frame = complex(zeros(L+14,1));
for phase=1:4
    symbols = y(phase:4:end);
    lastStart = floor((numel(samples)-phase)/4)-(L+14)+2;
    if lastStart<1, continue; end
    correlation = conv(symbols,flipud(conj(preamble)),'valid');
    energy = conv(abs(symbols).^2,ones(L,1),'valid');
    score = zeros(size(energy));
    ok = energy>0;
    score(ok) = abs(correlation(ok)).^2./(L*energy(ok));
    [peak,start] = max(score(1:lastStart));
    if peak>best
        best=peak;
        frame=symbols(start:start+L+14-1);
    end
end
metrics(1)=best;
metrics(2)=offset;
if best<0.65, return; end
% Use training to remove residual carrier slope, phase and flat gain.
phaseError=unwrap(angle(frame(1:L).*conj(preamble)));
fit=polyfit((0:L-1).',phaseError,1);
frame=frame.*exp(-1j*fit(1)*(0:L+14-1).');
gain=mean(frame(1:L).*conj(preamble));
if abs(gain)==0, return; end
data=frame(L+1:end)/gain;
metrics(2)=offset+fit(1)*1e6/(2*pi*4);
found=true;
end
