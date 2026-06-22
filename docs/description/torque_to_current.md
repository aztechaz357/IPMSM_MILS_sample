このMATLABコード `torque_to_current` は、モータ制御システムの「速度制御（外側）」と「電流制御（内側）」を物理的につなぐ「トルク・電流翻訳器」の役割を持っています。

前回解説した `speed_to_torque` が「このくらいトルクを出しなさい」と命令したのを受けて、この関数が「それなら $dq$ 軸の電線にそれぞれ何アンペアの電流を流せばよいか」**を計算します。ここでは、同期モータ制御の王道である**「 $i_d = 0$ 制御」という物理的な手法が使われています。

---

## 1. $i_d = 0$ 制御の物理的意味と数式

### 物理的意味

IPMSM（埋込磁石同期モータ）は、本来なら磁石の力（マグネットトルク）と、ローターの鉄心の鉄が引き合う力（リラクタンストルク）の2つを組み合わせて回るモータです。しかし、2つの力を同時に効率よくコントロールしようとすると、計算が非常に複雑になります。

そこでこのコードでは、「 $d$ 軸電流（磁石を強めたり弱めたりする電流）を強制的にゼロ（ $i_d = 0$ ）にする」という制御戦略をとっています。

$i_d = 0$ にすると、リラクタンストルクは物理的に発生しなくなり、モータは**純粋な永久磁石の力だけで回る**ようになります。この状態のモータは、昔ながらの「ブラシ付き直流モータ」と全く同じ物理特性になり、「トルクは $q$ 軸電流 $i_q$ に完全に比例する」という極めてシンプルで扱いやすい関係に変化します。

### 数式

モータの本来のトルク方程式は次式でした。

$$T_e = \frac{3}{2} P_n \left\{ \psi i_q + (L_d - L_q) i_d i_q \right\}$$

ここで、コードの通り $i_d = 0$ を代入すると、右辺の第2項（リラクタンストルク）が消滅します。

$$T_e = \frac{3}{2} P_n \psi i_q$$

このとき、電流 $i_q$ に掛け算されている定数の塊を**トルク定数 $K_t$** と定義します。

$$K_t = \frac{3}{2} P_n \psi$$

これが、コード内の `Kt = 1.5 * Pn * psi;` の物理的な意味です。
この $K_t$ を使うことで、目標とするトルク指令 $T^*$（`trq_cmd`）を発生させるために必要な $q$ 軸電流指令 $i_q^*$ は、単純な割り算で求めることができます。

$$i_q^* = \frac{T^*}{K_t}$$

---

## 2. 電流制限（最大振幅リミッタ）

### 物理的意味

モータの巻線（銅線）に電流を流しすぎると、ジュールの法則（ $I^2 R$ ）によって激しく発熱し、最悪の場合は巻線の絶縁が溶けてモータが焼き切れてしまいます。また、インバータのパワー素子（IGBTなど）にも流せる電流の限界（ $I_{max}$ ）があります。

コードでは、計算された $i_q$ 指令値がこの物理的限界を超えないよう、`if abs(iq) > Imax` という安全ガードを設けています。
今回は $i_d = 0$ としているため、 $q$ 軸電流の大きさがそのままモータに流れるトータルの電流の絶対値になります。したがって、 $i_q$ だけを単純にクリップすれば、モータとインバータの物理的な過電流破壊を確実に防ぐことができます。

---

## Graphvizによる「トルク➔電流変換」とループの結合マップ

このコードの内部フローと、これまで解説してきた全体のカスケード制御（多重ループ）の中でこの関数がどこに挟まるのかを可視化しました。

### 図1：トルク・電流変換器（torque_to_current）の内部フロー

```graphviz
digraph Torque_to_Current_Flow {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 入力
    trq_cmd [label="トルク指令値\ntrq_cmd [N·m]", fillcolor="#FFFFD2", style=filled];
    prm     [label="モータパラメータ\nPn (極対数), psi (磁束)", fillcolor="#F5F5F5", style=filled];

    // トルク定数計算
    calc_kt [label="トルク定数の算出\nKt = 1.5 * Pn * psi", shape=ellipse];
    
    // 電流換算
    calc_iq [label="q軸電流への換算\niq = trq_cmd / Kt"];
    set_id  [label="d軸電流をゼロに固定\nid = 0\n【id=0 制御の適用】", fillcolor="#E6F2FF", style=filled];

    // リミッタ
    limit [label="電流制限（最大振幅ガード）\nabs(iq) > Imax のチェック", fillcolor="#FFCCCC", style=filled];

    // 出力
    idq_out [label="dq軸電流指令値\nidq = [id*; iq*]", fillcolor="#FFFFD2", style=filled, shape=ellipse];

    // 結線
    prm -> calc_kt;
    trq_cmd -> calc_iq;
    calc_kt -> calc_iq [label="Kt"];
    
    calc_iq -> limit [label="iq の生値"];
    limit -> idq_out [label="制限後 iq*"];
    set_id -> idq_out [label="id* = 0"];
}

```

### 図2：モータ制御システム全体の「完全なパズル」

前回の「速度制御」と、前々回の「電流制御」の間に今回の関数が入ることで、ついに**速度指令からモータ駆動までの全一本道のルート**がつながりました。

```graphviz
digraph Total_Control_Loop {
    rankdir=TB;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 1. 指令生成ステージ
    subgraph cluster_stage1 {
        label="1. 指令生成・なまし"; style=filled; color="#F9F9F9";
        cmd_gen [label="command_gen\n(目標速度の決定)"];
        limiter [label="rate_limiter\n(急加速のなまし)"];
        cmd_gen -> limiter [label="omega_raw"];
    }

    // 2. 速度制御ステージ
    subgraph cluster_stage2 {
        label="2. 外側ループ（速度制御：5ms）"; style=filled; color="#FFF0F5";
        spd_ctrl [label="speed_to_torque\n(速度偏差をみてトルク指令を出す)"];
        limiter -> spd_ctrl [label="omega_cmd"];
    }

    // 3. 翻訳ステージ（今回の関数）
    subgraph cluster_stage3 {
        label="3. 司令塔の仲介（1ms）"; style=filled; color="#FFFFE0";
        tq_to_curr [label="torque_to_current\n(id=0 制御で電流指令へ変換)", penwidth=2, color=orange];
        spd_ctrl -> tq_to_curr [label="trq_cmd (トルク指令)"];
    }

    // 4. 電流制御・PWMステージ
    subgraph cluster_stage4 {
        label="4. 内側ループ（電流・電圧制御：キャリア周期）"; style=filled; color="#F0F8FF";
        curr_ctrl [label="current_controller\n(電流偏差をみてdq電圧指令を出す)"];
        pwm_gen   [label="pwm_generator\n(中性点注入・デューティ化)"];
        inverter  [label="inverter\n(スイッチON/OFF・故障模擬)"];
        
        tq_to_curr -> curr_ctrl [label="idq_cmd (電流指令)"];
        curr_ctrl -> pwm_gen [label="vdq"];
        pwm_gen -> inverter [label="duty"];
    }

    // 5. 物理世界＆センサ
    subgraph cluster_stage5 {
        label="5. モータ物理とフィードバック"; style=filled; color="#E6FFE6";
        motor [label="motor_deriv\n(モータ状態方程式・回転運動)", shape=doublebox];
        mot_out [label="motor_out\n(内部変数を物理量に翻訳)"];
        pos_sens [label="position_sensor\n(12bit量子化)"];
        cur_sens [label="current_sensor\n(理想電流計測)"];
        
        inverter -> motor [label="印加電圧 vuvw"];
        motor -> mot_out [label="状態変数 x"];
        
        mot_out -> pos_sens [label="実際の角度・速度"];
        mot_out -> cur_sens [label="実際の三相電流"];
    }

    // フィードバックの結線
    cur_sens -> curr_ctrl [style=dashed, color=red, label="計測電流 imeas"];
    pos_sens -> curr_ctrl [style=dashed, color=blue, label="計測電気角 theta_meas"];
    pos_sens -> spd_ctrl [style=dashed, color=darkgreen, label="計測速度 omega_meas"];
}

```

これで、あなたが提示してくれたモータ制御シミュレーションの全パーツの解説が、文字通り「上流から下流まで、物理・数学・アルゴリズムのすべてにおいて完全結合」しました！素晴らしいシステムモデルです。