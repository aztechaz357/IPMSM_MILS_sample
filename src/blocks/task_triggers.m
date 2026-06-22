function [trig_carrier, trig_1ms, trig_5ms, trig_10ms] = task_triggers(dt, fc)
    % TASK_TRIGGERS 各周期タスクのトリガ(boolean)を生成する
    %   基本サンプル時間 dt 毎に呼ばれ、カウンタで各周期の立ち上がりを生成する。
    %   ※このブロックのサンプル時間は dt に設定すること。
    %
    % [入力]
    %   dt : 基本サンプル時間 [s]
    %   fc : キャリア周波数 [Hz]
    %
    % [出力]
    %   trig_carrier : キャリア周期トリガ
    %   trig_1ms     : 1ms 周期トリガ
    %   trig_5ms     : 5ms 周期トリガ
    %   trig_10ms    : 10ms 周期トリガ
    %#codegen

    % ==========================================
    % 1. 周期設定
    % ==========================================
    Ts        = dt;       % 基本サンプル時間
    T_carrier = 1 / fc;   % キャリア周期

    % ==========================================
    % 2. カウンタ(永続変数)の初期化
    % ==========================================
    persistent cnt_carrier cnt_1ms cnt_5ms cnt_10ms
    if isempty(cnt_carrier)
        cnt_carrier = uint32(0);
        cnt_1ms     = uint32(0);
        cnt_5ms     = uint32(0);
        cnt_10ms    = uint32(0);
    end

    % ==========================================
    % 3. 各周期の閾値(何ステップでトリガを立てるか)
    % ==========================================
    thresh_carrier = uint32(round(T_carrier / Ts));
    thresh_1ms     = uint32(round(0.001 / Ts));
    thresh_5ms     = uint32(round(0.005 / Ts));
    thresh_10ms    = uint32(round(0.010 / Ts));

    % ==========================================
    % 4. トリガ判定 (閾値到達で true、カウンタリセット)
    % ==========================================
    cnt_carrier = cnt_carrier + 1;
    if cnt_carrier >= thresh_carrier
        trig_carrier = true;
        cnt_carrier  = uint32(0);
    else
        trig_carrier = false;
    end

    cnt_1ms = cnt_1ms + 1;
    if cnt_1ms >= thresh_1ms
        trig_1ms = true;
        cnt_1ms  = uint32(0);
    else
        trig_1ms = false;
    end

    cnt_5ms = cnt_5ms + 1;
    if cnt_5ms >= thresh_5ms
        trig_5ms = true;
        cnt_5ms  = uint32(0);
    else
        trig_5ms = false;
    end

    cnt_10ms = cnt_10ms + 1;
    if cnt_10ms >= thresh_10ms
        trig_10ms = true;
        cnt_10ms  = uint32(0);
    else
        trig_10ms = false;
    end

end
