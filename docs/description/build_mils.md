ご提示いただいたMATLABスクリプト `build_mils.m` は、**Simulinkを用いたMILS（Model-in-the-Loop Simulation）環境を自動的に構築・設定するための自動化スクリプト**です。

このスクリプトを実行すると、手作業でブロックを配置することなく、永久磁石同期モータ（IPMSM）のベクトル制御システム（マルチレート制御）モデル（`MILS.slx`）が自動的に組み上がります。

このモデルの全体像、各ブロック間のデータの流れ、およびスクリプトの処理内容について詳しく解説します。

---

## 1. 全体アーキテクチャとデータフロー（図示）

このシステムでは、各サブシステム（Command、Control内の各タスク、Plant）間の信号の受け渡しに **Data Store Memory (DSM)** という共有メモリ方式が採用されています。

システムの全体的なデータフローをGraphvizで視覚化します。

```dot
digraph MILS_Architecture {
    fontname="Helvetica,Arial,sans-serif"
    node [fontname="Helvetica,Arial,sans-serif", fontsize=10, shape=box, style=filled, fillcolor="#EAF2F8"]
    edge [fontname="Helvetica,Arial,sans-serif", fontsize=9]
    rankdir=LR;
    
    // サブシステム群
    subgraph cluster_command {
        label = "Command (指令生成)";
        color = "#34495E";
        style = dashed;
        Command [label="指令生成\n(command_gen.m)", fillcolor="#AED6F1"];
    }

    subgraph cluster_control {
        label = "Control (マルチレート制御)";
        color = "#2E4053";
        style = dashed;
        
        Task_10ms [label="Task_Ten_ms (10ms)\n速度指令生成\n(rate_limiter.m)", fillcolor="#D5F5E3"];
        Task_5ms  [label="Task_Five_ms (5ms)\n速度→トルク変換\n(speed_to_torque.m)", fillcolor="#D5F5E3"];
        Task_1ms  [label="Task_One_ms (1ms)\nトルク→電流変換\n(torque_to_current.m)", fillcolor="#D5F5E3"];
        Task_Carr [label="Task_Carrier (キャリア)\n電流制御 & PWM\n(current_controller.m\npwm_generator.m)", fillcolor="#D5F5E3"];
    }

    subgraph cluster_plant {
        label = "Plant (制御対象プラント)";
        color = "#1A5276";
        style = dashed;
        
        Inverter [label="インバータ模擬", fillcolor="#FADBD8"];
        Motor    [label="IPMSMモータモデル\n(状態方程式+積分器)", fillcolor="#FADBD8"];
        Sensors  [label="電流・位置センサ模擬", fillcolor="#FADBD8"];
        
        Inverter -> Motor -> Sensors;
    }

    // Data Store Memory (DSM) 共有データ（ひし形または特殊形状）
    node [shape=cds, fillcolor="#FCF3CF", style=filled]
    ds_w_raw   [label="ds_omega_cmd_raw\n(速度指令 生値)"]
    ds_Tl      [label="ds_Tl\n(負荷トルク)"]
    ds_w_cmd   [label="ds_omega_cmd\n(なまし後速度指令)"]
    ds_trq_cmd [label="ds_trq_cmd\n(トルク指令)"]
    ds_idq_cmd [label="ds_idq_cmd\n(dq軸電流指令)"]
    ds_duty    [label="ds_duty\n(三相デューティ)"]
    ds_iuvw    [label="ds_iuvw\n(三相実電流)"]
    ds_th_e    [label="ds_theta_e\n(電気角)"]
    ds_w_m     [label="ds_omega_m\n(機械角速度)"]

    // 接続関係 (データフロー)
    Command -> ds_w_raw;
    Command -> ds_Tl;
    
    ds_w_raw -> Task_10ms;
    Task_10ms -> ds_w_cmd;
    
    ds_w_cmd -> Task_5ms;
    ds_w_m -> Task_5ms;
    Task_5ms -> ds_trq_cmd;
    
    ds_trq_cmd -> Task_1ms;
    Task_1ms -> ds_idq_cmd;
    
    ds_idq_cmd -> Task_Carr;
    ds_iuvw -> Task_Carr;
    ds_th_e -> Task_Carr;
    ds_w_m -> Task_Carr;
    Task_Carr -> ds_duty;
    
    ds_duty -> Inverter;
    ds_Tl -> Motor;
    
    Sensors -> ds_iuvw;
    Sensors -> ds_th_e;
    Sensors -> ds_w_m;
}

```

---

## 2. 各サブシステムの役割と内部処理

### ① Command（指令生成サブシステム）

* **役割**: シミュレーションの入力となる「目標速度」と「負荷トルク」の時間変化（プロファイル）を作り出します。
* **内部**: `Clock` ブロックから時間経過を取得し、MATLAB Function (`command_gen.m`) で指令値を計算し、`ds_omega_cmd_raw` と `ds_Tl` に書き込みます。

### ② Control（マルチレート制御サブシステム）

実際のECU（電子制御ユニット）の内部処理を模した、**起動周期の異なる4つのタスク**で構成されています。

* **Task_Ten_ms（10ms周期）**:
* 生値の速度指令（`ds_omega_cmd_raw`）を読み込み、急激な変化を滑らかにする（レートリミッタ）処理を行い、`ds_omega_cmd` に出力します。


* **Task_Five_ms（5ms周期）**:
* 速度指令と、モータの実際の速度（`ds_omega_m`）の差分をとり、**速度PI制御**などを行って、モータに出してほしい「トルク指令（`ds_trq_cmd`）」を計算します。


* **Task_One_ms（1ms周期）**:
* トルク指令から、モータ効率が最大（$i_d=0$ 制御など）になるような「$dq$軸電流指令（`ds_idq_cmd`）」へ変換します。


* **Task_Carrier（キャリア周期・最高速）**:
* **電流制御器**: モータの実電流（`ds_iuvw`）と電気角（`ds_theta_e`）を用いて、指令通りの電流が流れるように電圧指令を計算します。
* **PWM信号作成器**: 電圧指令から、インバータを動かすための三相デューティ比（`ds_duty`）を生成します。



### ③ Plant（制御対象プラントサブシステム）

物理的な「インバータ」「モータ」「センサ」の挙動を模擬する連続系（Continuous）の物理モデルです。

* **インバータ模擬**: デューティ比と三角波キャリアを比較し、モータに印加される相電圧を計算します。
* **モータモデル（状態方程式＋積分器）**: モータの微分方程式（`motor_deriv.m`）を `Integrator`（積分器）ブロックに通すことで、電流や速度の「連続的な状態変化」をリアルに再現します。
* **センサ模擬**: 物理モデルが計算した真の値に対して、サンプリングや遅れ、ノイズなどを模擬して制御側（Control）へ引き渡します。

---

## 3. スクリプトの主な処理フロー（何をしているか）

このスクリプトは、単にブロックを置くだけでなく、**モデルのクリーンアップや可読性を高める処理**まで自動で行っています。

1. **初期化とクリーンアップ（0-a）**
* 既存のモデルを開き、ルート直下にある不要なブロックや、ブロック削除によって発生した「浮いた信号線（断片）」をきれいに一掃します。


2. **共有メモリの再配置（0-b）**
* `dsm` 配列で定義された11個の Data Store Memory ブロックを、ダイアグラム下部に重ならないよう規則正しくグリッド配置（3列構成）します。


3. **各サブシステムの構築（1 ～ 6）**
* 各サブシステム内の既存の中身を `clearContents` で全削除したあと、定数ブロック（`addConst`）、データ読み書きブロック（`addRead`/`addWrite`）、MATLAB Function（`addMF`）を座標指定で配置し、信号線（`ln`）で接続します。
* `addMF` 関数内では、外部の別ファイル（`src/blocks/*.m` など）から、実際の処理コードを**動的に読み込んでブロック内に流し込んでいます**。


4. **自動注釈の付与（7, 8）**
* ブロックのプロパティである `Description` や `AttributesFormatString` を利用して、**Simulinkの画面上に日本語の説明文が自動で表示されるよう設定**しています。これにより、一目でどのブロックが何のデータを扱っているかが分かるようになります。



---

## 💡 このスクリプトの優れたポイント

* **構成管理が容易**: モデルの構造がすべてコード（テキスト）で管理されているため、Gitなどのバージョン管理システムと非常に相性が良いです。
* **マルチレートMILSの定石**: 制御側が離散サンプリング（タスク駆動）、プラント側が連続系（積分器駆動）という、実機開発にきわめて近い環境が綺麗に自動構築されます。