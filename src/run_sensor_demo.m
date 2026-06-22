function run_sensor_demo()
%RUN_SENSOR_DEMO  電流センサ誤差(ゲイン/オフセット/ノイズ/AD量子化)の効果を比較する。
% 使い方:  matlab -batch "addpath('src'); run_sensor_demo"

here = fileparts(mfilename('fullpath'));
proj = fileparts(here);

evalin('base', sprintf('run(''%s'')', fullfile(here, 'parameter.m')));
build_mils(fullfile(proj, 'models', 'MILS.slx'));

mdl = 'MILS';
set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'ode4', ...
    'FixedStep', 'dt', 'StartTime', '0', 'StopTime', '0.3');

% 計測電流(ds_iuvw)をロギング
addProbe(mdl, 'ds_iuvw', 'log_i', 400);

% 比較条件: {名前, gain, offset, noise, adc_fs, adc_bits}
scen = {
    '理想センサ',                       1.00, 0.0, 0.0, 50, 0
    'ゲイン+オフセット+ノイズ+量子化',  1.05, 1.0, 1.5, 50, 8
};

f = figure('Position', [80 80 1000 600], 'Visible', 'off');
for s = 1:size(scen,1)
    prm = evalin('base', 'mils_prm');
    prm(25) = 0; prm(26) = 0;          % 故障は無効化して純粋にセンサ誤差を見る
    prm(28) = scen{s,2};               % gain
    prm(29) = scen{s,3};               % offset
    prm(30) = scen{s,4};               % noise
    prm(31) = scen{s,5};               % adc_fs
    prm(32) = scen{s,6};               % adc_bits
    assignin('base', 'mils_prm', prm);

    fprintf('=== sim %d : %s ===\n', s, scen{s,1});
    out = sim(mdl);
    ii = pick(out, 'log_i');
    t  = (0:size(ii,1)-1)' * 1e-4;

    subplot(2,1,s);
    plot(t, ii(:,1), 'LineWidth', 0.8); grid on;
    ylabel('iu_{meas} [A]'); title(scen{s,1});
    if s==size(scen,1); xlabel('time [s]'); end
end
sgtitle('電流センサ 計測値 (U相): 誤差なし vs 誤差あり');

% パラメータを既定へ戻す
evalin('base', sprintf('run(''%s'')', fullfile(here, 'parameter.m')));

resdir = fullfile(proj, 'results');
if ~exist(resdir, 'dir'); mkdir(resdir); end
png = fullfile(resdir, 'sensor_error.png');
exportgraphics(f, png, 'Resolution', 120);
fprintf('電流センサ誤差の比較図を保存しました: %s\n', png);
end

function addProbe(mdl, dsname, var, y)
    if isempty(find_system(mdl, 'SearchDepth', 1, 'Name', ['p_' var]))
        add_block('simulink/Signal Routing/Data Store Read', [mdl '/p_' var], ...
            'DataStoreName', dsname, 'Position', [-520, y, -450, y+20]);
        add_block('simulink/Sinks/To Workspace', [mdl '/tw_' var], ...
            'VariableName', var, 'SaveFormat', 'Array', ...
            'SampleTime', '1e-4', 'Position', [-420, y, -350, y+20]);
        add_line(mdl, ['p_' var '/1'], ['tw_' var '/1'], 'autorouting', 'on');
    end
end

function v = pick(out, name)
    try
        v = out.get(name);
    catch
        v = evalin('base', name);
    end
end
