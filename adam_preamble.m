function p = adam_preamble
% A fixed sequence shared by the packet builder and receiver.
saved = rng;
rng(13);
half = exp(1j*(pi/4 + (pi/2)*randi([0 3],64,1)));
p = [half; half];
rng(saved);
end
