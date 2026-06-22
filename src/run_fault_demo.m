function run_fault_demo()
%RUN_FAULT_DEMO  U相アーム故障(上/下アーム オープン故障)を模擬し比較図を保存する。
% 使い方:  matlab -batch "addpath('src'); run_fault_demo"

here = fileparts(mfilename('fullpath'));
proj = fileparts(here);

evalin('base', sprintf('run(''%s'')', fullfile(here, 'parameter.m')));
build_mils(fullfile(proj, 'models', 'MILS.slx'));

mdl = 'MILS';
set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'ode4', ...
    'FixedStep', 'dt', 'StartTime', '0', 'StopTime', '0.6');

% ---- ロギングプローブ ----
addProbe(mdl, 'ds_omega_m', 'log_w',  400);
addProbe(mdl, 'ds_iuvw',    'log_i',  440);
addProbe(mdl, 'ds_Te',      'log_Te', 480);

% 故障発生時刻
ftime = 0.30;

% シナリオ: {名前, U上アームmode, U下アームmode}   (0:健全 1:オープン 2:ショート)
scen = {
    '健全 (Healthy)',            0, 0
    'U相 上アーム オープン故障',  1, 0
    'U相 下アーム オープン故障',  0, 1
};

f = figure('Position', [80 80 1100 800], 'Visible', 'off');
n = size(scen, 1);
for s = 1:n
    prm = evalin('base', 'mils_prm');
    prm(25) = scen{s,2};
    prm(26) = scen{s,3};
    prm(27) = ftime;
    assignin('base', 'mils_prm', prm);

    fprintf('=== sim %d/%d : %s ===\n', s, n, scen{s,1});
    out = sim(mdl);

    w  = pick(out, 'log_w');
    ii = pick(out, 'log_i');
    Te = pick(out, 'log_Te');
    t  = (0:size(ii,1)-1)' * 1e-4;

    % 左列: 相電流
    subplot(n, 2, 2*s-1);
    plot(t, ii, 'LineWidth', 0.6); grid on; hold on;
    yl = ylim; plot([ftime ftime], yl, 'k--');
    ylabel('i_{uvw} [A]'); title(scen{s,1});
    if s==1; legend('iu','iv','iw','Location','northwest'); end
    if s==n; xlabel('time [s]'); end

    % 右列: 速度とトルク
    subplot(n, 2, 2*s);
    yyaxis left;  plot(t, w,  'LineWidth', 1.0); ylabel('\omega [rad/s]');
    yyaxis right; plot(t, Te, 'LineWidth', 0.8); ylabel('T_e [N·m]');
    grid on; hold on; yl = ylim; plot([ftime ftime], yl, 'k--');
    title('速度 / トルク');
    if s==n; xlabel('time [s]'); end
end
sgtitle(sprintf('インバータ U相アーム故障 模擬 (故障発生 t=%.2fs)', ftime));

% パラメータを健全に戻す
prm = evalin('base', 'mils_prm'); prm(25)=0; prm(26)=0;
assignin('base', 'mils_prm', prm);

resdir = fullfile(proj, 'results');
if ~exist(resdir, 'dir'); mkdir(resdir); end
png = fullfile(resdir, 'mils_fault.png');
exportgraphics(f, png, 'Resolution', 120);
fprintf('故障比較図を保存しました: %s\n', png);
end

function addProbe(mdl, dsname, var, y)
    if isempty(find_system(mdl, 'SearchDepth', 1, 'Name', ['p_' var]))
        add_block('simulink/Signal Routing/Data Store Read', [mdl '/p_' var], ...
            'DataStoreName', dsname, 'Position', [20, y, 90, y+20]);
        add_block('simulink/Sinks/To Workspace', [mdl '/tw_' var], ...
            'VariableName', var, 'SaveFormat', 'Array', ...
            'SampleTime', '1e-4', 'Position', [140, y, 220, y+20]);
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
