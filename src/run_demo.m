function run_demo()
%RUN_DEMO  MILS をビルドして 0.6s シミュレーションし、結果図を保存する。
% 使い方:  matlab -batch "addpath('src'); run_demo"

here = fileparts(mfilename('fullpath'));
proj = fileparts(here);

evalin('base', sprintf('run(''%s'')', fullfile(here, 'parameter.m')));
build_mils(fullfile(proj, 'models', 'MILS.slx'));

mdl = 'MILS';
set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'ode4', ...
    'FixedStep', 'dt', 'StartTime', '0', 'StopTime', '0.6');

% ---- ロギングプローブ ----
probes = {
    'ds_omega_m',   'log_w'
    'ds_omega_cmd', 'log_wcmd'
    'ds_iuvw',      'log_i'
    'ds_Te',        'log_Te'
    'ds_idq_cmd',   'log_idq'
};
y = 400;
for k = 1:size(probes,1)
    rd = [mdl '/p_' probes{k,2}];
    tw = [mdl '/tw_' probes{k,2}];
    if isempty(find_system(mdl,'SearchDepth',1,'Name',['p_' probes{k,2}]))
        add_block('simulink/Signal Routing/Data Store Read', rd, ...
            'DataStoreName', probes{k,1}, 'Position', [-520, y, -450, y+20]);
        add_block('simulink/Sinks/To Workspace', tw, ...
            'VariableName', probes{k,2}, 'SaveFormat', 'Array', ...
            'SampleTime', '1e-4', 'Position', [-420, y, -350, y+20]);
        add_line(mdl, ['p_' probes{k,2} '/1'], ['tw_' probes{k,2} '/1'], 'autorouting','on');
    end
    y = y + 40;
end

fprintf('=== simulation start (0.6s) ===\n');
out = sim(mdl);
fprintf('=== simulation done ===\n');

g = @(n) local_get(out, n);
t = (0:numel(g('log_w'))-1)' * 1e-4;
w    = g('log_w');    wc = g('log_wcmd');
ii   = g('log_i');    Te = g('log_Te');   idq = g('log_idq');

f = figure('Position',[100 100 900 700],'Visible','off');
subplot(3,1,1);
plot(t, wc, '--', t, w, 'LineWidth', 1.2); grid on;
ylabel('\omega [rad/s]'); legend('指令','実速度','Location','southeast');
title('IPMSM MILS シミュレーション結果');
subplot(3,1,2);
plot(t, ii, 'LineWidth', 0.8); grid on;
ylabel('i_{uvw} [A]'); legend('iu','iv','iw');
subplot(3,1,3);
plot(t, Te, 'LineWidth', 1.2); grid on;
ylabel('T_e [N·m]'); xlabel('time [s]');

resdir = fullfile(proj, 'results');
if ~exist(resdir, 'dir'); mkdir(resdir); end
png = fullfile(resdir, 'mils_result.png');
exportgraphics(f, png, 'Resolution', 120);
fprintf('結果図を保存しました: %s\n', png);
fprintf('omega_m(final)=%.2f  Te(final)=%.3f  iq_cmd(final)=%.3f\n', ...
    w(end), Te(end), idq(end,2));
end

function v = local_get(out, name)
    try
        v = out.get(name);
    catch
        v = evalin('base', name);
    end
end
