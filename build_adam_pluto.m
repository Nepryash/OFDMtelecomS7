function build_adam_pluto
% Work on a copy; the original and the dated backup are left alone.
folder=fileparts(mfilename('fullpath'));
addpath(folder);
source=fullfile(folder,'simulinkAdam.slx');
target=fullfile(folder,'simulinkAdam_pluto.slx');
copyfile(source,target,'f');
m='simulinkAdam_pluto';
if bdIsLoaded(m),close_system(m,0);end
load_system(target);
set_param(m,'Solver','FixedStepDiscrete','FixedStep','0.013824', ...
    'StopTime','2','ReturnWorkspaceOutputs','on','SimulationMode','normal', ...
    'InitFcn',sprintf('addpath(''%s''); clear adam_recover;',strrep(folder,'\','/')));
lines=find_system(m,'FindAll','on','SearchDepth',1,'Type','line');
for k=1:numel(lines),try,delete_line(lines(k));catch,end,end
blocks=find_system(m,'SearchDepth',1,'Type','Block');
for k=1:numel(blocks)
    b=blocks{k}; name=strrep(get_param(b,'Name'),newline,' ');
    if startsWith(name,'Display') || strcmp(name,'To Workspace') || strcmp(name,'AWGN Channel')
        delete_block(b);
    else
        set_param(b,'Name',name);
    end
end
set_param([m '/Constant'],'Value','[1;0;1;0;1;0;1;0]', ...
    'VectorParams1D','off','SampleTime','0.013824','Position',[40 100 100 140]);
set_param([m '/Convolutional Encoder'],'Position',[160 90 280 150]);
set_param([m '/Matrix Interleaver'],'Position',[340 90 450 150]);
set_param([m '/QPSK Modulator Baseband'],'Position',[510 90 620 150]);
set_param([m '/ADALM-Pluto Radio Transmitter'],'Position',[930 80 1100 160], ...
    'CenterFrequency','1.5e9','BasebandSampleRate','1e6','Gain','-30');
set_param([m '/ADALM-Pluto Radio Receiver'],'Position',[40 370 210 450], ...
    'CenterFrequency','1.5e9','BasebandSampleRate','1e6', ...
    'SamplesPerFrame','13824','OutputDataType','double', ...
    'GainSourceBlock','Dialog','Gain','10');

addFunction(m,'Preamble and pulse shaping',[690 80 850 160],sprintf([ ...
    'function wave = buildWave(symbols)\n' ...
    'coder.extrinsic(''adam_waveform'');\n' ...
    'wave = complex(zeros(13824,1));\nwave = adam_waveform(symbols);\nend']));
addFunction(m,'Matched filter and packet synchronization',[280 360 520 460],sprintf([ ...
    'function [data,valid,metrics] = recover(samples)\n' ...
    'coder.extrinsic(''adam_recover'');\n' ...
    'data=complex(zeros(14,1)); valid=false; metrics=zeros(4,1);\n' ...
    '[data,valid,metrics]=adam_recover(samples);\nend']));
set_param([m '/QPSK Demodulator Baseband'],'Position',[600 380 730 440]);
set_param([m '/Matrix Deinterleaver'],'Position',[790 380 910 440]);
set_param([m '/Viterbi Decoder'],'Position',[970 380 1090 440]);
addFunction(m,'Remove six tails',[1150 380 1270 440],sprintf([ ...
    'function payload = removeTails(decoded)\npayload=decoded(1:8);\nend']));
addFunction(m,'BER on valid packets only',[1000 650 1220 750],sprintf([ ...
    'function stats = compare(tx,rx,valid,overflow,underflow)\n' ...
    'persistent errors bits accepted rejected\n' ...
    'if isempty(errors), errors=0; bits=0; accepted=0; rejected=0; end\n' ...
    'if valid && ~overflow && ~underflow\n' ...
    'errors=errors+sum(double(tx(:))~=double(rx(:)));\n' ...
    'bits=bits+8; accepted=accepted+1;\n' ...
    'else, rejected=rejected+1; end\n' ...
    'ber=NaN; if bits>0, ber=errors/bits; end\n' ...
    'stats=[ber; errors; bits; accepted; rejected];\nend']));

connect(m,'Constant/1','Convolutional Encoder/1');
connect(m,'Convolutional Encoder/1','Matrix Interleaver/1');
connect(m,'Matrix Interleaver/1','QPSK Modulator Baseband/1');
connect(m,'QPSK Modulator Baseband/1','Preamble and pulse shaping/1');
connect(m,'Preamble and pulse shaping/1','ADALM-Pluto Radio Transmitter/1');
connect(m,'ADALM-Pluto Radio Receiver/1','Matched filter and packet synchronization/1');
connect(m,'Matched filter and packet synchronization/1','QPSK Demodulator Baseband/1');
connect(m,'QPSK Demodulator Baseband/1','Matrix Deinterleaver/1');
connect(m,'Matrix Deinterleaver/1','Viterbi Decoder/1');
connect(m,'Viterbi Decoder/1','Remove six tails/1');
connect(m,'Constant/1','BER on valid packets only/1');
connect(m,'Remove six tails/1','BER on valid packets only/2');
connect(m,'Matched filter and packet synchronization/2','BER on valid packets only/3');
connect(m,'ADALM-Pluto Radio Receiver/2','BER on valid packets only/4');
connect(m,'ADALM-Pluto Radio Transmitter/1','BER on valid packets only/5');

% Native analysis blocks; double-click a scope to open its display.
load_system('dspsnks4'); load_system('commsink2');
allScopes=find_system('commsink2','SearchDepth',1,'Type','Block');
constellation=allScopes(contains(allScopes,'Constellation'));
assert(~isempty(constellation),'Constellation block was not found.');
add_block(constellation{1},[m '/TX constellation'],'Position',[500 205 640 250]);
add_block(constellation{1},[m '/Recovered constellation'],'Position',[600 515 760 560]);
connect(m,'QPSK Modulator Baseband/1','TX constellation/1');
connect(m,'Matched filter and packet synchronization/1','Recovered constellation/1');
allScopes=find_system('dspsnks4','SearchDepth',1,'Type','Block');
spectrum=allScopes(contains(allScopes,'Spectrum'));
add_block(spectrum{1},[m '/TX spectrum'],'Position',[710 205 850 250]);
add_block(spectrum{1},[m '/RX spectrum'],'Position',[45 515 185 560]);
connect(m,'Preamble and pulse shaping/1','TX spectrum/1');
connect(m,'ADALM-Pluto Radio Receiver/1','RX spectrum/1');
for b={'TX spectrum','RX spectrum'}
    p=[m '/' b{1}];
    settings=get_param(p,'ScopeConfiguration');
    if isprop(settings,'SampleRateSource'),settings.SampleRateSource='Property';end
    if isprop(settings,'SampleRate'),settings.SampleRate='1e6';end
    if isprop(settings,'OpenAtSimulationStart'),settings.OpenAtSimulationStart=false;end
end
displaySignal(m,'Packet detected',[340 515 450 555], ...
    'Matched filter and packet synchronization/2');
displaySignal(m,'RX metrics',[280 650 540 760], ...
    'Matched filter and packet synchronization/3');
displaySignal(m,'BER Errors Bits Accepted Rejected',[1300 650 1540 790], ...
    'BER on valid packets only/1');
displaySignal(m,'TX underflow',[940 205 1070 245], ...
    'ADALM-Pluto Radio Transmitter/1');
displaySignal(m,'RX overflow',[45 620 180 660], ...
    'ADALM-Pluto Radio Receiver/2');
logSignal(m,'txSamples','Preamble and pulse shaping/1',[710 275 850 305]);
logSignal(m,'rxSamples','ADALM-Pluto Radio Receiver/1',[45 700 180 730]);
logSignal(m,'decodedPayload','Remove six tails/1',[1310 390 1460 430]);
logSignal(m,'receiverMetrics','Matched filter and packet synchronization/3',[590 680 780 710]);
logSignal(m,'berStats','BER on valid packets only/1',[1300 820 1450 850]);
note=Simulink.Annotation(m,'TRANSMITTER: 8 payload bits -> 28 coded bits -> 14 QPSK symbols -> framed I/Q at 1 MS/s');note.Position=[40 20];
note=Simulink.Annotation(m,'PHYSICAL LINK: Pluto TX -> approved attenuated cable/antennas -> Pluto RX. No Simulink wire connects the radios.');note.Position=[40 315];
note=Simulink.Annotation(m,'RX metrics: correlation score / frequency offset (Hz) / mean power / peak magnitude. BER counts only detected captures without overflow/underflow.');note.Position=[280 865];
set_param(m,'ShowLineDimensions','on');
save_system(m,target);

% Validate the hardware diagram without calling its radio blocks.
set_param(m,'SimulationCommand','update');
fprintf('Hardware model updated successfully; RF was not started.\n');

% A separate model exercises exactly the same baseband chain without radios.
offline=fullfile(folder,'simulinkAdam_offline.slx');
save_system(m,offline);
t='simulinkAdam_offline';
if ~bdIsLoaded(t),load_system(offline);end
removeRadio(t,'ADALM-Pluto Radio Transmitter');
removeRadio(t,'ADALM-Pluto Radio Receiver');
add_block('simulink/Sources/Constant',[t '/No TX underflow'], ...
    'Value','false','SampleTime','0.013824','Position',[930 80 1060 110]);
add_block('simulink/Sources/Constant',[t '/No RX overflow'], ...
    'Value','false','SampleTime','0.013824','Position',[40 370 180 400]);
addFunction(t,'Simulated delay and carrier offset',[40 420 230 480],sprintf([ ...
    'function y = channel(x)\ncoder.extrinsic(''adam_test_channel'');\n' ...
    'y=complex(zeros(13824,1)); y=adam_test_channel(x);\nend']));
load_system('commchan3');
add_block(['commchan3/AWGN' newline 'Channel'],[t '/AWGN Channel'], ...
    'Position',[260 420 380 480],'NoiseMethod','Signal to noise ratio  (SNR)', ...
    'SNR','20','SignalPower','0.02');
inputBits=eval(get_param([t '/Constant'],'Value'));
code=convenc([inputBits;zeros(6,1)],poly2trellis(7,[171 133]));
modulated=pskmod(matintrlv(code,4,7),4,pi/4,'gray','InputType','bit');
testSamples=adam_test_channel(adam_waveform(modulated));
set_param([t '/AWGN Channel'],'SignalPower',num2str(mean(abs(testSamples).^2),17));
connect(t,'Preamble and pulse shaping/1','Simulated delay and carrier offset/1');
connect(t,'Simulated delay and carrier offset/1','AWGN Channel/1');
connect(t,'AWGN Channel/1','Matched filter and packet synchronization/1');
connect(t,'AWGN Channel/1','RX spectrum/1');
connect(t,'AWGN Channel/1','rxSamples/1');
connect(t,'No TX underflow/1','BER on valid packets only/5');
connect(t,'No TX underflow/1','TX underflow/1');
connect(t,'No RX overflow/1','BER on valid packets only/4');
connect(t,'No RX overflow/1','RX overflow/1');
set_param(t,'StopTime','0.06912');
save_system(t,offline);
result=sim(t);
stats=result.berStats.Data;
disp('Offline BER statistics:');disp(stats);
last=stats(:,:,end);
assert(last(1)==0 && last(2)==0 && last(3)==48 && last(4)==6 && last(5)==0, ...
    'Offline packet detection or BER check failed.');
v=result.decodedPayload.Data;
assert(isequal(reshape(v,8,[]),repmat([1;0;1;0;1;0;1;0],1,6)));
save(fullfile(folder,'adam_offline_results.mat'),'result');
fprintf('Offline model completed; check BER and accepted-packet count.\n');
end

function addFunction(m,name,pos,code)
p=[m '/' name];
add_block('simulink/User-Defined Functions/MATLAB Function',p,'Position',pos);
r=sfroot;c=r.find('-isa','Stateflow.EMChart','Path',p);c.Script=code;
end
function connect(m,a,b)
add_line(m,a,b,'autorouting','on');
end
function displaySignal(m,name,pos,source)
add_block('simulink/Sinks/Display',[m '/' name],'Position',pos);
connect(m,source,[name '/1']);
end
function logSignal(m,name,source,pos)
add_block('simulink/Sinks/To Workspace',[m '/' name], ...
    'VariableName',name,'SaveFormat','Timeseries','MaxDataPoints','20','Position',pos);
connect(m,source,[name '/1']);
end
function removeRadio(m,name)
p=[m '/' name];ports=get_param(p,'PortHandles');
for field={'Inport','Outport'}
    for h=ports.(field{1})
        line=get_param(h,'Line');if line~=-1,delete_line(line);end
    end
end
delete_block(p);
end
