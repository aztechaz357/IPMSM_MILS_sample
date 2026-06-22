function w = wiring_data()
% WIRING_DATA  MILS.slx の全結線(自動生成: export_wiring)。
%   各行: {親システム(相対), 源ブロック, 源ポート番号, 先ブロック, 先ポート種別, 先ポート番号}
%   build_mils がこれを読み込んで配線を再生成する。GUIで配線変更後は export_wiring で更新する。
w = {
    'Command', '指令生成', 2, 'W_Tl', 'inport', 1
    'Command', '指令生成', 1, 'W_wraw', 'inport', 1
    'Command', 'Clock', 1, '指令生成', 'inport', 1
    'Command', 'prm', 1, '指令生成', 'inport', 2
    '', 'SystemControl', 1, 'Control', 'inport', 1
    'Control', 'Trigger', 1, 'Demux', 'inport', 1
    'Control', 'Demux', 1, 'Scope', 'inport', 1
    'Control', 'Demux', 2, 'Scope', 'inport', 2
    'Control', 'Demux', 3, 'Scope', 'inport', 3
    'Control', 'Demux', 4, 'Scope', 'inport', 4
    'Control', 'Demux', 1, 'Task_Carrier', 'trigger', 1
    'Control/Task_Carrier', '電流制御器', 1, 'PWM信号作成器', 'inport', 1
    'Control/Task_Carrier', 'R_th', 1, 'PWM信号作成器', 'inport', 2
    'Control/Task_Carrier', 'prm', 1, 'PWM信号作成器', 'inport', 3
    'Control/Task_Carrier', 'PWM信号作成器', 1, 'W_duty', 'inport', 1
    'Control/Task_Carrier', '電流制御器', 1, 'W_vdq', 'inport', 1
    'Control/Task_Carrier', 'R_idq', 1, '電流制御器', 'inport', 1
    'Control/Task_Carrier', 'R_i', 1, '電流制御器', 'inport', 2
    'Control/Task_Carrier', 'R_th', 1, '電流制御器', 'inport', 3
    'Control/Task_Carrier', 'R_wm', 1, '電流制御器', 'inport', 4
    'Control/Task_Carrier', 'prm', 1, '電流制御器', 'inport', 5
    'Control', 'Demux', 3, 'Task_Five_ms', 'trigger', 1
    'Control/Task_Five_ms', '速度指令_トルク指令変換', 1, 'W_trq', 'inport', 1
    'Control/Task_Five_ms', 'R_wcmd', 1, '速度指令_トルク指令変換', 'inport', 1
    'Control/Task_Five_ms', 'R_wm', 1, '速度指令_トルク指令変換', 'inport', 2
    'Control/Task_Five_ms', 'prm', 1, '速度指令_トルク指令変換', 'inport', 3
    'Control', 'Demux', 2, 'Task_One_ms', 'trigger', 1
    'Control/Task_One_ms', 'トルク指令_電流指令変換', 1, 'W_idq', 'inport', 1
    'Control/Task_One_ms', 'R_trq', 1, 'トルク指令_電流指令変換', 'inport', 1
    'Control/Task_One_ms', 'prm', 1, 'トルク指令_電流指令変換', 'inport', 2
    'Control', 'Demux', 4, 'Task_Ten_ms', 'trigger', 1
    'Control/Task_Ten_ms', '速度指令生成', 1, 'W_wcmd', 'inport', 1
    'Control/Task_Ten_ms', 'R_raw', 1, '速度指令生成', 'inport', 1
    'Control/Task_Ten_ms', 'prm', 1, '速度指令生成', 'inport', 2
    'Plant', 'モータモデル_出力', 1, 'Scope_Plant', 'inport', 1
    'Plant', 'モータモデル_出力', 3, 'Scope_Plant', 'inport', 2
    'Plant', 'モータモデル_出力', 4, 'Scope_Plant', 'inport', 3
    'Plant', 'モータモデル_出力', 4, 'W_Te', 'inport', 1
    'Plant', '電流センサ模擬', 1, 'W_iuvw', 'inport', 1
    'Plant', '位置センサ模擬', 2, 'W_omega', 'inport', 1
    'Plant', '位置センサ模擬', 1, 'W_theta', 'inport', 1
    'Plant', 'R_duty', 1, 'インバータ模擬', 'inport', 1
    'Plant', 'Clock', 1, 'インバータ模擬', 'inport', 2
    'Plant', 'モータモデル_出力', 1, 'インバータ模擬', 'inport', 3
    'Plant', 'prm', 1, 'インバータ模擬', 'inport', 4
    'Plant', '積分器', 1, 'モータモデル_出力', 'inport', 1
    'Plant', 'prm', 1, 'モータモデル_出力', 'inport', 2
    'Plant', 'インバータ模擬', 1, 'モータモデル_状態方程式', 'inport', 1
    'Plant', '積分器', 1, 'モータモデル_状態方程式', 'inport', 2
    'Plant', 'R_Tl', 1, 'モータモデル_状態方程式', 'inport', 3
    'Plant', 'prm', 1, 'モータモデル_状態方程式', 'inport', 4
    'Plant', 'モータモデル_出力', 2, '位置センサ模擬', 'inport', 1
    'Plant', 'モータモデル_出力', 3, '位置センサ模擬', 'inport', 2
    'Plant', 'prm', 1, '位置センサ模擬', 'inport', 3
    'Plant', 'モータモデル_状態方程式', 1, '積分器', 'inport', 1
    'Plant', 'モータモデル_出力', 1, '電流センサ模擬', 'inport', 1
    'Plant', 'prm', 1, '電流センサ模擬', 'inport', 2
    'SystemControl', 'Trigger_Generator', 1, 'Mux', 'inport', 1
    'SystemControl', 'Trigger_Generator', 2, 'Mux', 'inport', 2
    'SystemControl', 'Trigger_Generator', 3, 'Mux', 'inport', 3
    'SystemControl', 'Trigger_Generator', 4, 'Mux', 'inport', 4
    'SystemControl', 'Trigger_Generator', 1, 'Scope', 'inport', 1
    'SystemControl', 'Trigger_Generator', 2, 'Scope', 'inport', 2
    'SystemControl', 'Trigger_Generator', 3, 'Scope', 'inport', 3
    'SystemControl', 'Trigger_Generator', 4, 'Scope', 'inport', 4
    'SystemControl', 'Constant', 1, 'Trigger_Generator', 'inport', 1
    'SystemControl', 'Constant1', 1, 'Trigger_Generator', 'inport', 2
    'SystemControl', 'Mux', 1, 'Trigger', 'inport', 1
};
end
