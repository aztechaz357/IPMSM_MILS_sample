function build_mils(mdlpath)
%BUILD_MILS  空モデルから MILS.slx を丸ごと自動生成する。
%
%   build_mils                       % models/MILS.slx を対象に構築
%   build_mils('models/MILS.slx')    % パスを明示
%
%  構成:
%   - Plant         : インバータ模擬 + IPMSMモータモデル + 電流/位置センサ模擬
%   - Control
%       Task_Carrier: 電流制御器(電流指令→電圧指令) + PWM信号作成器
%       Task_One_ms : トルク指令→電流指令変換器
%       Task_Five_ms: 速度指令→トルク指令変換器
%       Task_Ten_ms : 速度指令生成(レートリミッタ)
%   - Command       : 速度指令/負荷トルク プロファイル生成
%
%  ブロックのコードは src/blocks/*.m、配線は src/wiring_data.m から生成する。
%  (GUI でコードを変えたら export_blocks、配線を変えたら export_wiring で書き戻す)

    if nargin < 1
        here    = fileparts(mfilename('fullpath'));
        mdlpath = fullfile(here, '..', 'models', 'MILS.slx');
    end
    mdlpath = char(mdlpath);
    addpath(fileparts(mfilename('fullpath')));   % wiring_data 等を参照可能にする

    [~, mdl] = fileparts(mdlpath);

    if bdIsLoaded(mdl); close_system(mdl, 0); end

    % ----------------------------------------------------------------
    % 0-0) 空の新規モデルからスケルトンを生成する (自己完結・既存slx不要)
    %      4サブシステム + タスクトリガ生成器 + triggeredタスク(配線は最後に一括)
    % ----------------------------------------------------------------
    buildSkeleton(mdl);

    % ----------------------------------------------------------------
    % 0-b) ルートに Data Store Memory を用意する
    % ----------------------------------------------------------------
    %  {データストア名, 初期値, 日本語説明(Description として注釈表示)}
    dsm = {
        'ds_omega_cmd_raw', '0',             '速度指令(生値)。Command→10msタスク(レート制限)。[rad/s]'
        'ds_omega_cmd',     '0',             'なまし後の速度指令。10ms→5msタスク(速度制御)。[rad/s]'
        'ds_Tl',            '0',             '負荷トルク。Command→Plant(モータ)。[N*m]'
        'ds_trq_cmd',       '0',             'トルク指令。5ms(速度制御)→1ms(トルク→電流)。[N*m]'
        'ds_idq_cmd',       '[0;0]',         'dq軸電流指令[id*;iq*]。1ms→キャリア(電流制御)。[A]'
        'ds_vdq_cmd',       '[0;0]',         'dq軸電圧指令[vd;vq]。キャリアタスク出力(記録用)。[V]'
        'ds_duty',          '[0.5;0.5;0.5]', '三相デューティ[du;dv;dw]。キャリア(PWM)→Plant(インバータ)。[0-1]'
        'ds_iuvw',          '[0;0;0]',       '三相相電流(計測)[iu;iv;iw]。Plant(電流センサ)→キャリア。[A]'
        'ds_theta_e',       '0',             '電気角(計測)。Plant(位置センサ)→キャリア(電流制御)。[rad]'
        'ds_omega_m',       '0',             '機械角速度(計測)。Plant(位置センサ)→5ms/10ms。[rad/s]'
        'ds_Te',            '0',             'モータ発生トルク(記録用)。Plant(モータ)。[N*m]'
    };
    % サブシステムと重ならないよう、ダイアグラム下部にグリッド配置する
    ncol = 3;
    x0 = 40; y0 = 440; dx = 360; dy = 90; w = 200; h = 20;
    for k = 1:size(dsm,1)
        col = mod(k-1, ncol);
        row = floor((k-1)/ncol);
        x = x0 + col*dx;
        y = y0 + row*dy;
        addDSM(mdl, dsm{k,1}, dsm{k,2}, [x, y, x+w, y+h], dsm{k,3});
    end

    % ----------------------------------------------------------------
    % 1) Plant サブシステム (ブロック配置のみ。配線は applyWiring で一括)
    % ----------------------------------------------------------------
    plant = [mdl '/Plant'];
    clearContents(plant);

    addConst(plant, 'prm',   'mils_prm', [-260, 300, -180, 330]);
    add_block('simulink/Sources/Clock', [plant '/Clock'], 'Position', [-260, 120, -230, 150]);

    % --- インバータ回路模擬 (duty + 三角波キャリア比較 -> 相電圧, U相故障注入) ---
    addRead(plant, 'R_duty', 'ds_duty', [-260, 40, -200, 60]);
    addMF(plant, 'インバータ模擬', [-120, 30, 20, 170], 'inverter.m');

    % --- IPMSM モータモデル (連続系: 状態微分 -> 積分器 -> 出力) ---
    addRead(plant, 'R_Tl', 'ds_Tl', [-120, 200, -60, 220]);
    addMF(plant, 'モータモデル_状態方程式', [120, 30, 280, 170], 'motor_deriv.m');
    add_block('simulink/Continuous/Integrator', [plant '/積分器'], ...
        'Position', [320, 60, 360, 100], 'InitialCondition', '[0;0;0;0]');
    addMF(plant, 'モータモデル_出力', [430, 40, 600, 200], 'motor_out.m');

    % --- 電流センサ模擬 (ADC 相当の離散サンプル Tc で動作) ---
    addMF(plant, '電流センサ模擬', [680, 30, 820, 100], 'current_sensor.m', 'Tc');
    addWrite(plant, 'W_iuvw', 'ds_iuvw', [880, 40, 940, 60]);

    % --- 位置センサ模擬 ---
    addMF(plant, '位置センサ模擬', [680, 130, 820, 200], 'position_sensor.m');
    addWrite(plant, 'W_theta', 'ds_theta_e', [880, 130, 940, 150]);
    addWrite(plant, 'W_omega', 'ds_omega_m', [880, 180, 940, 200]);

    % --- 実トルク記録 ---
    addWrite(plant, 'W_Te', 'ds_Te', [680, 250, 740, 270]);

    % --- Plant 結果表示用 Scope (相電流 / 速度 / トルク, 縦3段) ---
    add_block('simulink/Sinks/Scope', [plant '/Scope_Plant'], ...
        'NumInputPorts', '3', 'Position', [980, 40, 1040, 200], ...
        'OpenAtSimulationStart', 'on');
    sc = get_param([plant '/Scope_Plant'], 'ScopeConfiguration');
    sc.LayoutDimensions = [3 1];

    % ----------------------------------------------------------------
    % 2) Control / Task_Carrier : 電流制御器 + PWM信号作成器
    % ----------------------------------------------------------------
    tc = [mdl '/Control/Task_Carrier'];
    clearContents(tc, 'Trigger');
    addConst(tc, 'prm', 'mils_prm', [-260, 260, -180, 290]);
    addRead(tc, 'R_idq', 'ds_idq_cmd', [-260,   0, -200,  20]);
    addRead(tc, 'R_i',   'ds_iuvw',    [-260,  60, -200,  80]);
    addRead(tc, 'R_th',  'ds_theta_e', [-260, 120, -200, 140]);
    addRead(tc, 'R_wm',  'ds_omega_m', [-260, 180, -200, 200]);
    addMF(tc, '電流制御器', [-120, 0, 60, 180], 'current_controller.m');
    addWrite(tc, 'W_vdq', 'ds_vdq_cmd', [140, 20, 200, 40]);
    addMF(tc, 'PWM信号作成器', [140, 90, 320, 200], 'pwm_generator.m');
    addWrite(tc, 'W_duty', 'ds_duty', [380, 110, 440, 130]);

    % ----------------------------------------------------------------
    % 3) Control / Task_One_ms : トルク指令→電流指令変換器
    % ----------------------------------------------------------------
    t1 = [mdl '/Control/Task_One_ms'];
    clearContents(t1, 'Trigger');
    addConst(t1, 'prm', 'mils_prm', [-260, 110, -180, 140]);
    addRead(t1, 'R_trq', 'ds_trq_cmd', [-260, 20, -200, 40]);
    addMF(t1, 'トルク指令_電流指令変換', [-120, 10, 80, 120], 'torque_to_current.m');
    addWrite(t1, 'W_idq', 'ds_idq_cmd', [160, 40, 220, 60]);

    % ----------------------------------------------------------------
    % 4) Control / Task_Five_ms : 速度指令→トルク指令変換器
    % ----------------------------------------------------------------
    t5 = [mdl '/Control/Task_Five_ms'];
    clearContents(t5, 'Trigger');
    addConst(t5, 'prm', 'mils_prm', [-260, 110, -180, 140]);
    addRead(t5, 'R_wcmd', 'ds_omega_cmd', [-260, 20, -200, 40]);
    addRead(t5, 'R_wm',   'ds_omega_m',   [-260, 70, -200, 90]);
    addMF(t5, '速度指令_トルク指令変換', [-120, 10, 80, 120], 'speed_to_torque.m');
    addWrite(t5, 'W_trq', 'ds_trq_cmd', [160, 40, 220, 60]);

    % ----------------------------------------------------------------
    % 5) Control / Task_Ten_ms : 速度指令生成 (レートリミッタ)
    % ----------------------------------------------------------------
    t10 = [mdl '/Control/Task_Ten_ms'];
    clearContents(t10, 'Trigger');
    addConst(t10, 'prm', 'mils_prm', [-260, 110, -180, 140]);
    addRead(t10, 'R_raw', 'ds_omega_cmd_raw', [-260, 20, -200, 40]);
    addMF(t10, '速度指令生成', [-120, 10, 80, 120], 'rate_limiter.m');
    addWrite(t10, 'W_wcmd', 'ds_omega_cmd', [160, 40, 220, 60]);

    % ----------------------------------------------------------------
    % 6) Command : 速度指令 / 負荷トルク プロファイル生成
    % ----------------------------------------------------------------
    cmd = [mdl '/Command'];
    clearContents(cmd);
    add_block('simulink/Sources/Clock', [cmd '/Clock'], 'Position', [-260, 60, -230, 90]);
    addConst(cmd, 'prm', 'mils_prm', [-260, 130, -180, 160]);
    addMF(cmd, '指令生成', [-120, 30, 80, 130], 'command_gen.m');
    addWrite(cmd, 'W_wraw', 'ds_omega_cmd_raw', [160, 40, 220, 60]);
    addWrite(cmd, 'W_Tl',   'ds_Tl',            [160, 90, 220, 110]);

    % ----------------------------------------------------------------
    % 7) 配線 (wiring_data.m のデータに基づき一括で結線)
    % ----------------------------------------------------------------
    applyWiring(mdl);

    % ----------------------------------------------------------------
    % 8) サブシステムへ日本語説明(Description)を付与し注釈表示する
    % ----------------------------------------------------------------
    setDesc([mdl '/SystemControl'], 'タスクトリガ生成: キャリア/1ms/5ms/10ms のトリガを生成する');
    setDesc([mdl '/Command'],       '指令生成: 速度指令・負荷トルクのプロファイルを生成する');
    setDesc([mdl '/Control'],       'マルチレート制御: 電流制御/PWM/トルク→電流/速度→トルク/指令生成');
    setDesc([mdl '/Plant'],         'プラント模擬: インバータ・IPMSMモータ・電流/位置センサ');
    setDesc([mdl '/Control/Task_Carrier'],  'キャリアタスク: 電流制御器 + PWM信号作成器');
    setDesc([mdl '/Control/Task_One_ms'],   '1msタスク: トルク指令→電流指令変換(id=0制御)');
    setDesc([mdl '/Control/Task_Five_ms'],  '5msタスク: 速度指令→トルク指令変換(速度PI)');
    setDesc([mdl '/Control/Task_Ten_ms'],   '10msタスク: 速度指令生成(レートリミッタ)');

    % ----------------------------------------------------------------
    % 9) 各サブシステム内の Data Store Read/Write・Constant に注釈を付与
    % ----------------------------------------------------------------
    dsdesc = containers.Map(dsm(:,1), dsm(:,3));   % データストア名 -> 説明
    annotateIO(mdl, dsdesc);

    % ----------------------------------------------------------------
    % 保存
    % ----------------------------------------------------------------
    mdldir = fileparts(mdlpath);
    if ~isempty(mdldir) && ~exist(mdldir, 'dir'); mkdir(mdldir); end
    save_system(mdl, mdlpath, 'OverwriteIfChangedOnDisk', true);
    fprintf('MILS モデルの構築が完了しました: %s\n', mdlpath);
end

%% ====================== ヘルパ関数 ==============================

function buildSkeleton(mdl)
    % 空の新規モデルから、4サブシステムとトリガ生成の骨格を構築する(配線なし)。
    %   SystemControl : dt/fc 定数 + タスクトリガ生成器 + Mux + Scope + Outport
    %   Control       : Trigger入力 + Demux + Scope + 4つの triggered タスク
    %   Plant, Command: 空のサブシステム (中身は後段で投入)
    new_system(mdl);

    % ソルバ設定 (自己完結のため既定値を投入: configuration.m と同等)
    set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'ode4', ...
        'FixedStep', 'dt', 'StartTime', '0', 'StopTime', 'SimEnd');

    % --- 4つのサブシステム ---
    add_block('built-in/Subsystem', [mdl '/SystemControl'], 'Position', [85, 104, 185, 146]);
    add_block('built-in/Subsystem', [mdl '/Control'],       'Position', [315, 104, 415, 146]);
    add_block('built-in/Subsystem', [mdl '/Plant'],         'Position', [590, 104, 690, 146]);
    add_block('built-in/Subsystem', [mdl '/Command'],       'Position', [85, 274, 185, 316]);

    % --- SystemControl: タスクトリガ生成 ---
    sc = [mdl '/SystemControl'];
    add_block('built-in/Constant', [sc '/Constant'],  'Value', 'dt', 'Position', [20, 30, 50, 50]);
    add_block('built-in/Constant', [sc '/Constant1'], 'Value', 'fc', 'Position', [20, 90, 50, 110]);
    addMF(sc, 'Trigger_Generator', [120, 20, 300, 140], 'task_triggers.m', 'dt');
    add_block('built-in/Mux',       [sc '/Mux'],   'Inputs', '4',       'Position', [360, 20, 365, 150]);
    add_block('simulink/Sinks/Scope', [sc '/Scope'], 'NumInputPorts', '4', 'Position', [440, 20, 470, 120]);
    add_block('built-in/Outport',   [sc '/Trigger'], 'Position', [440, 150, 470, 164]);

    % --- Control: トリガ分配 + 4タスク ---
    ctl = [mdl '/Control'];
    add_block('built-in/Inport',  [ctl '/Trigger'], 'Position', [20, 60, 40, 74]);
    add_block('built-in/Demux',   [ctl '/Demux'],   'Outputs', '4', 'Position', [90, 20, 95, 150]);
    add_block('simulink/Sinks/Scope', [ctl '/Scope'], 'NumInputPorts', '4', 'Position', [200, 10, 230, 110]);
    tasks = {'Task_Carrier', 'Task_One_ms', 'Task_Five_ms', 'Task_Ten_ms'};
    yp = [150, 210, 270, 330];
    for k = 1:4
        tb = [ctl '/' tasks{k}];
        add_block('built-in/Subsystem', tb, 'Position', [200, yp(k), 300, yp(k)+40]);
        add_block('simulink/Ports & Subsystems/Trigger', [tb '/Trigger'], 'Position', [40, 20, 60, 40]);
    end
end

function applyWiring(mdl)
    % wiring_data.m の結線情報に基づき、全ての配線を生成する。
    w = wiring_data();
    for r = 1:size(w, 1)
        sysRel = w{r,1};
        if isempty(sysRel); sys = mdl; else; sys = [mdl '/' sysRel]; end
        sh = getPort([sys '/' w{r,2}], 'outport', w{r,3});   % 源(出力ポート)
        dh = getPort([sys '/' w{r,4}], w{r,5}, w{r,6});       % 先(入力/トリガ等)
        add_line(sys, sh, dh, 'autorouting', 'on');
    end
end

function h = getPort(blk, type, num)
    % ブロックの指定ポート(種別+番号)のハンドルを返す
    ph = get_param(blk, 'PortHandles');
    switch lower(type)
        case 'outport';  h = ph.Outport(num);
        case 'inport';   h = ph.Inport(num);
        case 'trigger';  h = ph.Trigger(num);
        case 'enable';   h = ph.Enable(num);
        case 'ifaction'; h = ph.Ifaction(num);
        case 'reset';    h = ph.Reset(num);
        otherwise;       error('未対応のポート種別: %s', type);
    end
end

function tf = bdIsLoaded(mdl)
    tf = any(strcmp(find_system('SearchDepth',0,'type','block_diagram'), mdl));
end

function clearContents(sys, varargin)
    % sys 内のブロックを全削除する。varargin に残すブロック名を指定。
    keep = varargin;
    blks = find_system(sys, 'SearchDepth', 1, 'LookUnderMasks', 'on', ...
        'FollowLinks', 'off', 'Type', 'Block');
    % まず線を消す
    lns = find_system(sys, 'SearchDepth', 1, 'FindAll', 'on', 'Type', 'line');
    for i = 1:numel(lns)
        try; delete_line(lns(i)); catch; end
    end
    for i = 1:numel(blks)
        nm = get_param(blks{i}, 'Name');
        if strcmp(blks{i}, sys); continue; end
        if any(strcmp(nm, keep)); continue; end
        try; delete_block(blks{i}); catch; end
    end
end

function addDSM(mdl, name, init, pos, desc)
    p = [mdl '/' name];
    if ~isempty(find_system(mdl, 'SearchDepth', 1, 'Name', name))
        delete_block(p);
    end
    add_block('simulink/Signal Routing/Data Store Memory', p, ...
        'DataStoreName', name, 'InitialValue', init, 'Position', pos, ...
        'Description', desc, 'AttributesFormatString', '%<Description>');
end

function setDesc(blk, desc)
    % ブロックに日本語説明(Description)を設定し、注釈として %<Description> を表示する
    set_param(blk, 'Description', desc, 'AttributesFormatString', '%<Description>');
end

function annotateIO(mdl, dsdesc)
    % モデル内の Data Store Read / Write と Constant ブロックに日本語注釈を付与する。
    %   DSR/DSW : 対象データストアの説明を【読出し】/【書込み】付きで表示
    %   Constant: 値(mils_prm/dt/fc 等)に応じた説明を表示

    % --- Data Store Read ---
    blks = find_system(mdl, 'BlockType', 'DataStoreRead');
    for i = 1:numel(blks)
        nm = get_param(blks{i}, 'DataStoreName');
        setDesc(blks{i}, sprintf('【%s 読出し】%s', nm, firstClause(dsdesc, nm)));
    end

    % --- Data Store Write ---
    blks = find_system(mdl, 'BlockType', 'DataStoreWrite');
    for i = 1:numel(blks)
        nm = get_param(blks{i}, 'DataStoreName');
        setDesc(blks{i}, sprintf('【%s 書込み】%s', nm, firstClause(dsdesc, nm)));
    end

    % --- Constant ---
    blks = find_system(mdl, 'BlockType', 'Constant');
    for i = 1:numel(blks)
        v = get_param(blks{i}, 'Value');
        switch v
            case 'mils_prm'; d = 'モータ・制御パラメータ配列 mils_prm';
            case 'dt';       d = '基本ステップ時間 dt [s]';
            case 'fc';       d = 'キャリア周波数 fc [Hz]';
            otherwise;       d = sprintf('定数 %s', v);
        end
        setDesc(blks{i}, d);
    end
end

function s = firstClause(dsdesc, nm)
    % データストアの説明から最初の句(最初の「。」まで)を取り出して簡潔な注釈にする
    s = '';
    if isKey(dsdesc, nm); s = dsdesc(nm); end
    idx = strfind(s, '。');
    if ~isempty(idx); s = s(1:idx(1)-1); end
end

function addConst(sys, name, val, pos)
    add_block('simulink/Sources/Constant', [sys '/' name], ...
        'Value', val, 'Position', pos);
end

function addRead(sys, name, dsname, pos)
    add_block('simulink/Signal Routing/Data Store Read', [sys '/' name], ...
        'DataStoreName', dsname, 'Position', pos);
end

function addWrite(sys, name, dsname, pos)
    add_block('simulink/Signal Routing/Data Store Write', [sys '/' name], ...
        'DataStoreName', dsname, 'Position', pos);
end

function addMF(sys, name, pos, codefile, varargin)
    % MATLAB Function ブロックを追加し、src/blocks/<codefile> の内容をコードとして設定する。
    % 第5引数にサンプル時間(文字列)を渡すと離散サンプル時間に設定する
    % (乱数生成 randn などは連続サンプル時間では使えないため)。
    blk = [sys '/' name];
    add_block('simulink/User-Defined Functions/MATLAB Function', blk, 'Position', pos);
    rt = sfroot;
    chart = rt.find('-isa', 'Stateflow.EMChart', 'Path', blk);
    blocksdir = fullfile(fileparts(mfilename('fullpath')), 'blocks');
    chart.Script = fileread(fullfile(blocksdir, codefile));
    if nargin >= 5 && ~isempty(varargin{1})
        chart.ChartUpdate = 'DISCRETE';
        chart.SampleTime  = varargin{1};
    end
end
