function make_mils()
%MAKE_MILS  MILS.slx を一から生成するエントリスクリプト。
%
%   使い方: プロジェクトフォルダを MATLAB で開き、コマンドウィンドウで
%
%       make_mils
%
%   と入力するだけ。以下を自動で行う。
%     1) src フォルダをパスに追加
%     2) src/blocks/*.m (各ブロックのコード) と src/wiring_data.m (配線) から
%        models/MILS.slx を丸ごと生成 (既存 slx は不要)
%     3) 生成したモデルを開く
%
%   生成後の主な操作:
%     main             … シミュレーション実行 (Plant の Scope に結果表示)
%     run_demo         … 0.6s シミュレーション + 結果図を results/ に保存
%     run_fault_demo   … U相アーム故障の比較デモ
%     run_sensor_demo  … 電流センサ誤差デモ
%
%   逆方向 (GUI で編集した内容を .m に書き戻す):
%     export_blocks    … 各 MATLAB Function のコードを src/blocks/*.m へ
%     export_wiring    … 全結線を src/wiring_data.m へ

    root = fileparts(mfilename('fullpath'));
    src  = fullfile(root, 'src');
    addpath(src);

    % モデルを生成 (空の新規モデルから構築)
    build_mils(fullfile(root, 'models', 'MILS.slx'));

    % 生成したモデルを開く (表示環境がない場合はスキップ)
    try
        open_system('MILS');
    catch
    end

    fprintf('\n==================================================\n');
    fprintf(' MILS.slx を生成しました。\n');
    fprintf('   シミュレーション実行 : main\n');
    fprintf('   結果図の出力         : run_demo\n');
    fprintf('   U相アーム故障デモ    : run_fault_demo\n');
    fprintf('   電流センサ誤差デモ   : run_sensor_demo\n');
    fprintf('==================================================\n');
end
