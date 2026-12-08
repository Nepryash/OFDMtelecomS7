Your connected single-carrier Simulink link

Original: simulinkAdam.slx, left unchanged.
Backup: backups/simulinkAdam-before-pluto-20261207-121757.slx.
Hardware working copy: simulinkAdam_pluto.slx.
Offline check: simulinkAdam_offline.slx.

Keep the adam_*.m helper files in this folder with the models. The models
add their folder to the MATLAB path when initialized. The receiver helper
runs in host MATLAB, called from a MATLAB Function block. This is a desktop
simulation/radio model, not an FPGA deployment or standalone generated code.

What was kept

Your 8-bit input [1;0;1;0;1;0;1;0], convolutional encoder, 4x7 interleaver,
QPSK modulator/demodulator, 4x7 deinterleaver and terminated Viterbi decoder.
The encoder appends six tails: 8 information bits -> 28 coded bits ->
14 QPSK symbols. A final block removes the six decoded tail positions.

What was added

TX: 128 known preamble symbols, time-domain guard samples, root-raised-cosine
pulse shaping (rolloff 0.35, span 10 symbols), four samples per symbol, and
peak waveform scaling to 0.7. Sixteen short waveforms are packed into each
13824-sample USB frame. The sample rate is 1 MS/s and both radios use 1.5 GHz.

RX: DC removal, coarse carrier-offset correction, matched filtering,
packet/sample-phase search, and training-based residual carrier/phase/gain
correction. It extracts one complete 14-symbol data field per capture. The
same receiver is used for the offline and physical models.

This remains single-carrier QPSK. No OFDM, FFT modulator or cyclic prefix
has been added. Carrier-offset estimation internally uses a spectral FFT.
The short-packet receiver estimates timing per capture; it does not track
sample-clock drift continuously and has no strong-multipath equalizer.

Analysis

- TX constellation: the QPSK symbols before pulse shaping.
- TX spectrum: baseband spectrum of the waveform going to Pluto.
- RX spectrum: baseband spectrum from the physical receiver.
- Recovered constellation: symbols after synchronization/phase correction.
  Ignore zero points during captures without a detected packet.
- Packet detected: 1 when a complete preamble/data field passes correlation.
- RX metrics: [correlation score; frequency offset in Hz; mean sample power;
  peak complex magnitude]. Peak/power help identify weak signals or overload;
  they are not calibrated RF power measurements in dBm.
- TX underflow and RX overflow: 1 means a host/radio streaming problem.
- BER display: [payload BER; bit errors; compared bits; accepted captures;
  rejected captures]. Only valid captures with no overflow/underflow count.
- To Workspace logs: txSamples, rxSamples, decodedPayload, receiverMetrics,
  berStats. These are stored in the Simulink output object, normally out.

The repeated input is a test pattern. Accepted captures are not unique
packets. Rejected captures are not a packet-loss estimate. There is no CRC;
frame detection does not prove error-free data. Do not infer BER <1e-5 from
a small number of repeated eight-bit comparisons.

Try the offline model first

Open simulinkAdam_offline.slx and press Run. It has no radio blocks and
cannot transmit RF. It adds 137 samples of delay, 8500 Hz carrier offset,
a phase rotation, attenuation, and an AWGN block. The test stops after six
captures. The recovered payload should match 10101010.

Hardware test

1. Stop other Pluto models/scripts that may be using the same radio.
2. Connect your Pluto by USB. Both blocks default to usb:0. Change the IDs
   if your radio is identified differently.
3. Use the lab's approved attenuated TX-to-RX cable arrangement or antennas.
   An unattenuated direct cable is not the setup assumed here.
4. Open simulinkAdam_pluto.slx. It runs for two simulated seconds and starts
   RF only when you press Run. Initial gains are TX -30 dB and RX 10 dB
   (Dialog/manual setting), not measured optimum values.
5. Open the spectrum/constellation scopes you want to inspect. Start with
   most plots closed to reduce host processing load.
6. Watch the underflow/overflow flags, packet detection and accepted count.
   If flags occur, inspect USB/host performance before interpreting BER.
7. If no packets are detected, inspect RX power/constellation and adjust
   gains for your physical connection. The correlation threshold is 0.65.
8. Use Stop to end the model. The Pluto blocks release their radio resources
   when simulation ends normally or on an error.

The hardware model can be diagram-updated without a connected radio. Its
RF operation still needs a physical test; offline validation does not prove
received signal strength, RF performance or sustained real-time streaming.

Rebuilding

build_adam_pluto recreates the working copies from your saved original and
will replace edits made directly in those working copies. Save your own
version first. The timestamped original backup is not replaced.
