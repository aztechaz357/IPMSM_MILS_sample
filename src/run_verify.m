function run_verify()
%RUN_VERIFY  MILS を構築し短時間シミュレーションして検証する。
% 使い方:  matlab -batch "addpath('src'); run_verify"

here = fileparts(mfilename('fullpath'));
proj = fileparts(here);

% パラメータは base ワークスペースで展開する (Constant ブロックが参照するため)
evalin('base', sprintf('run(''%s'')', fullfile(here, 'parameter.m')));

build_mils(fullfile(proj, 'models', 'MILS.slx'));   % モデル構築 & 保存

mdl = 'MILS';

% ---- ソルバ設定 ----
set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'ode4', ...
    'FixedStep', 'dt', 'StartTime', '0', 'StopTime', '0.2');

% ---- 検証用ロギングプローブ (速度) ----
if isempty(find_system(mdl, 'SearchDepth', 1, 'Name', 'probe_w'))
    add_block('simulink/Signal Routing/Data Store Read', [mdl '/probe_w'], ...
        'DataStoreName', 'ds_omega_m', 'Position', [-520, 420, -450, 440]);
    add_block('simulink/Sinks/To Workspace', [mdl '/probe_w_tw'], ...
        'VariableName', 'omega_log', 'SaveFormat', 'Array', ...
        'SampleTime', '1e-4', 'Position', [-420, 420, -350, 440]);
    add_line(mdl, 'probe_w/1', 'probe_w_tw/1', 'autorouting', 'on');
end

% ---- シミュレーション ----
fprintf('=== simulation start ===\n');
out = sim(mdl);
fprintf('=== simulation done ===\n');

w = out.get('omega_log');
if isempty(w); w = evalin('base', 'omega_log'); end
fprintf('omega_cmd(target) = 100.0 rad/s\n');
fprintf('omega_m(final)    = %.3f rad/s\n', w(end));
fprintf('omega_m(max)      = %.3f rad/s\n', max(w));
end
