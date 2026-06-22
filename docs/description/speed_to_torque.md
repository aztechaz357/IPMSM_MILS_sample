このMATLABコード `speed_to_torque` は、モータ制御システムの「速度制御ループ（アウターグループ）」にあたる部分です。

先に解説した `current_controller` が電流（＝トルク）を制御する「インナーループ」だったのに対し、この関数はその一歩手前で「目標のスピードを維持するために、いまモータはどれだけのパワー（トルク）を出すべきか」を計算して指令を出す、全体の司令塔のような役割を持っています。

物理的な意味を数式と図を用いて解説します。

---

## 1. 速度PI制御の物理的意味と数式

### 物理的意味

この関数は、目標速度（なまし後の指令値 `omega_cmd`）と、センサから得た現在のモータ速度（`omega_m`）のズレ（速度偏差 $e$）を見て、出すべきトルクを決定します。

* **比例項（P項： $K_{pw} \times e$ ）**
現在の速度のズレに対して、「遅れているならもっと踏み込め、進みすぎているならブレーキをかけろ」とリアルタイムに反応する成分です。物理的には、目標速度と現在速度の間に仮想的な「バネ」を繋いだような働きをします。ズレが大きいほど、強い力で目標速度へ引っ張ります。
* **積分項（I項： $K_{iw} \times I_w$ ）**
過去の速度のズレをずーっと足し合わせて蓄積する成分です。物理的には、「定常的な邪魔者（坂道の重力、軸の摩擦トルクなど）に抗う力」を意味します。P項だけだと、摩擦などの負荷と釣り合って目標速度の少し手前で加速が止まってしまう現象（定常偏差）が起きますが、I項が「まだ少し遅れているぞ…」と力を溜め続けることで、最終的に目標速度へピタッと一致させることができます。

### 数式

連続時間での速度PI制御によるトルク指令 $T^*(t)$ の基本式は次の通りです。

$$T^*(t) = K_{pw} e(t) + K_{iw} \int e(t) dt$$

コードでは、これを制御周期 $T_s = 5\,\text{ms}$ ごとに計算する離散時間の差分方程式に変換しています。

$$e(k) = \omega_{cmd}(k) - \omega_{m}(k)$$

$$I_w(k) = I_w(k-1) + e(k) \cdot T_s$$

$$T^*(k) = K_{pw} e(k) + K_{iw} I_w(k)$$

---

## 2. トルクリミッタとアンチワインドアップ

### 物理的意味

モータの鉄心や磁石、流せる電流の上限、あるいはギアの強度によって、モータが出せる最大トルク $T_{max}$ には物理的な限界があります。そのため、計算上のトルク指令がこの限界を超えたら、強制的に最大値にクリップ（制限）をかけます。

そして、電流制御のときにも登場した「アンチワインドアップ」がここでも大活躍します。
例えば、坂道が重すぎてモータが完全にストップしてしまった（速度が目標に届かない）とき、トルクを限界まで出しているのにもかかわらず、速度偏差 $e$ は残り続けます。このとき積分項 $I_w$ をそのまま放置すると、過去の悔しさを溜め込むように数値がどんどん巨大化して暴走してしまいます。

コードでは「トルクが飽和したら、今回の積分の加算を巻き戻してチャラにする（ `Iw = Iw - e * Ts` ）」という処理を行い、制御器の健全性を保っています。

---

## Graphvizによる「速度からトルクへの変換」マップ

このコードが行っている「速度の差を検知して、適切なトルク指令を絞り出す」までのアルゴリズムと、モータ制御全体における「カスケード（多重環）制御」の物理的つながりを可視化しました。

### 図1：速度制御器（speed_to_torque）の内部フロー

```graphviz
digraph Speed_Controller_Flow {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 入力
    w_cmd [label="なまし後速度指令\nomega_cmd", fillcolor="#FFFFD2", style=filled];
    w_meas [label="計測された速度\nomega_m", fillcolor="#E6F2FF", style=filled];

    // 偏差
    diff [label="速度偏差の計算\ne = omega_cmd - omega_m", shape=circle];

    // PI計算
    subgraph cluster_pi {
        label="PI演算";
        style=dashed;
        color=blue;
        p_term [label="P項（比例）\nKpw * e"];
        i_term [label="I項（積分）\nIw = Iw + e * Ts\nKiw * Iw"];
    }

    // 合算
    add [label="合算\ntrq = P項 + I項", shape=circle];

    // 制限
    limit [label="トルクリミッタ & \nアンチワインドアップ\n(abs(trq) > Tmax)", fillcolor="#FFCCCC", style=filled];

    // 出力
    trq_out [label="トルク指令値\ntrq (-> 次の制御へ)", fillcolor="#FFFFD2", style=filled, shape=ellipse];

    // 接続
    w_cmd -> diff;
    w_meas -> diff;
    
    diff -> p_term;
    diff -> i_term [label=" 5msごとに積分"];
    
    p_term -> add;
    i_term -> add;
    
    add -> limit;
    limit -> trq_out;

    // AWUフィードバック
    limit -> i_term [color=red, style=dotted, label=" 飽和時に今回の\n 積み残しをキャンセル"];
}

```

### 図2：制御システム全体における位置づけ（カスケード構造）

モータ制御は、外側のループが内側のループに指令を出す「カスケード構造」をしています。この関数がどこにいるのかを物理的に示しました。

```graphviz
digraph Cascade_Structure {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    subgraph cluster_outer {
        label="【外側ループ】速度制御（5ms周期：今回の関数）";
        style=filled;
        color="#F9F9F9";
        speed_ctrl [label="speed_to_torque\n速度のズレを監視", fillcolor="#FFF0F5", style=filled];
    }

    subgraph cluster_inner {
        label="【内側ループ】電流・トルク制御（キャリア周期：高頻度）";
        style=filled;
        color="#F0F8FF";
        idq_map [label="トルク指令を\nid*, iq* 指令に変換\n(※別途実装)"];
        curr_ctrl [label="current_controller\n電流（トルク）のズレを監視", fillcolor="#E6F2FF", style=filled];
        idq_map -> curr_ctrl [label="電流指令"];
    }

    motor [label="モータ物理モデル\n(motor_deriv)\n実際にトルクが発生し回転", shape=doublebox, fillcolor="#E6FFE6", style=filled];

    // 司令の流れ
    speed_ctrl -> idq_map [label="トルク指令 trq", penwidth=2, color=purple];
    curr_ctrl -> motor [label="電圧ベクトル指令"];

    // フィードバック
    motor -> speed_ctrl [style=dashed, color=blue, label=" 速度 wm を返進\n(外側へフィードバック)"];
    motor -> curr_ctrl [style=dashed, color=red, label=" 電流 id, iq を返進\n(内側へフィードバック)"];
}

```

この `speed_to_torque` が「トルク指令」を決定し、それを元に作られた「電流指令」を `current_controller` が捌き、さらに `pwm_generator` と `inverter` を経て `motor_deriv`（モータ本体）が回る……という、**モータ制御の壮大で美しいカスケード（多重階層）ループの最上流**がこれで完成しました！

これで、制御・センサ・物理モデルのすべてのメインピースの解説が完了です。シミュレーションの全体像が綺麗に繋がりましたね！