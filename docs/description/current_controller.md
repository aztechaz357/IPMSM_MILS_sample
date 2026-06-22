このMATLABコードは、モータ駆動システムの「頭脳（コントローラ）」にあたる最も重要な部分です。

前回、モータの「肉体（物理モデル）」の解説で「回転による逆起電力や $d$軸・$q$軸の干渉が起こる」と言いましたが、このコードはその邪魔な物理現象を計算によって打ち消し（非干渉化）、モータの電流を指令値通りにピタッと制御するためのものです。

物理的な意味を3つのポイントに分けて解説します。

---

## 1. PI制御と非干渉化（デカップリング）

### 物理的意味

モータ内部では、$d$軸の電流が動くと $q$軸の電圧に影響を与え、$q$軸の電流が動くと $d$軸の電圧に影響を与えるという「速度起電力による干渉」が発生しています。これがあると、電流を綺麗にコントロールできません。

そこで、コントローラ側で「モータ内部で発生するハズの邪魔な電圧を先回りして計算し、あらかじめ足し引き（相殺）しておく」**という高度な技を使っています。これが**非干渉化（デカップリング）制御です。

### 数式

モータの持つ本来の物理特性（電圧方程式）は次式でした。


$$v_d = R i_d + L_d \frac{di_d}{dt} - \omega_e L_q i_q$$

$$v_q = R i_q + L_q \frac{di_q}{dt} + \omega_e (L_d i_d + \psi)$$

ここで、コードの「5. PI制御 + 非干渉化」を見てみます。PI制御の出力を $v_{d\_PI}, v_{q\_PI}$ と置くと、出力される電圧指令 $v_d, v_q$ は次のようになっています。


$$v_d = \underbrace{K_{pd} e_d + K_{id} \int e_d dt}_{v_{d\_PI}} - \omega_e L_q i_q$$

$$v_q = \underbrace{K_{pq} e_q + K_{iq} \int e_q dt}_{v_{q\_PI}} + \omega_e (L_d i_d + \psi)$$

この制御器の電圧指令をモータの電圧方程式（ $v_d, v_q$ ）に代入すると、右辺のあちこちの項が綺麗に相殺され、最終的に次のシンプルな関係だけが残ります。


$$v_{d\_PI} = R i_d + L_d \frac{di_d}{dt}$$

$$v_{q\_PI} = R i_q + L_q \frac{di_q}{dt}$$

干渉項が物理的に消滅し、ただの単純な $R-L$ 回路になりました。これで $d$軸と $q$軸を完全に独立して（お互いを気にせず）制御できるようになります。

---

## 2. 電圧の円制限（サチュレーション）

### 物理的意味

インバータ（心臓）が物理的に出せる最高電圧は、直流母線電圧 $V_{dc}$ などによって物理的な限界値 $V_{max}$ が決まっています。
$d$軸の電圧指令と $q$軸の電圧指令を合成したトータルの電圧ベクトル（合成ベクトル）の長さが $V_{max}$ の円（限界線）を飛び出してしまった場合、インバータはそれ以上の電圧を出せません。

コードでは、円の外に飛び出したら「電圧ベクトルの向き（位相）はそのままに、長さだけを限界の円周上にギュッと縮める」という物理的制限（円制限）をかけています。

### 数式

合成電圧ベクトルの大きさ $v_m$ が $V_{max}$ を超えたとき（ $v_m = \sqrt{v_d^2 + v_q^2} > V_{max}$ ）、各軸の電圧を縮小比率 $\frac{V_{max}}{v_m}$ でスケーリングします。

$$v_d \leftarrow v_d \times \frac{V_{max}}{v_m}$$

$$v_q \leftarrow v_q \times \frac{V_{max}}{v_m}$$

---

## 3. アンチワインドアップ（積分器の暴走防止）

### 物理的意味

急加速時や過負荷時など、インバータの能力限界（ $V_{max}$ ）を超えて「これ以上電圧を出せない状態（飽和状態）」になったとき、実電流は指令値に追いつけなくなります。
すると、電流の「偏差 $e_d, e_q$ 」がずっと残り続けることになります。

PI制御の「I（積分項）」は、偏差がある限りそれを過去からずーーっと足し算し続けるため、放っておくと積分値が文字通り天文学的な数字まで蓄積（暴走）してしまいます。これを**ワインドアップ現象**と呼びます。これが発生すると、次に減速したいときに積分のゴミが多すぎてブレーキが効かなくなります。

コードでは「電圧が飽和したら、その回の積分の加算をキャンセルする（ `Id_i = Id_i - ed * Ts` ）」という**アンチワインドアップ**の処理を行い、頭脳のパンクを防いでいます。

---

## Graphvizによる電流制御アルゴリズムの可視化

このコードの中で行われている「計測 ➔ 座標変換 ➔ PI＋非干渉化 ➔ 限界チェック」という一連の処理アルゴリズムのフローを可視化しました。

### 図1：電流制御の全体ブロック線図

```graphviz
digraph Current_Controller {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 入力信号
    idq_cmd [label="電流指令値\n[id*, iq*]", fillcolor="#FFFFD2", style=filled];
    iuvw    [label="実電流フィードバック\n[iu, iv, iw]", fillcolor="#E6F2FF", style=filled];
    theta_e [label="電気角 θe", fillcolor="#E0E0E0", style=filled];
    omega_m [label="機械角速度 ωm", fillcolor="#E0E0E0", style=filled];

    // 座標変換
    dq_trans [label="dq座標変換\n(三相交流 -> 直流へ)", fillcolor="#F5F5F5", style=filled];

    // 偏差とPI
    subgraph cluster_pi {
        label="PI制御部";
        style=dashed;
        color=blue;
        diff [label="偏差計算\ne = 指令 - 実測", shape=circle];
        pi_calc [label="比例(P) + 積分(I)\nゲイン乗算と時間積分"];
        diff -> pi_calc;
    }

    // 非干渉化
    decouple [label="非干渉化項の加減算\n- we*Lq*iq\n+ we*(Ld*id + psi)", fillcolor="#E6FFE6", style=filled];

    // 制限器
    limit [label="電圧円制限 & \nアンチワインドアップ\n(Vmaxによるクリップ)", fillcolor="#FFCCCC", style=filled];

    // 出力
    vdq [label="最終電圧指令\n[vd, vq]", fillcolor="#FFFFD2", style=filled, shape=ellipse];

    // 接続
    iuvw -> dq_trans;
    theta_e -> dq_trans [style=dashed];
    
    idq_cmd -> diff;
    dq_trans -> diff [label="実電流 [id, iq]"];
    
    pi_calc -> decouple [label="PI出力電圧"];
    omega_m -> decouple [style=dashed, label="電気速度 we へ換算"];
    dq_trans -> decouple [style=dashed, label="干渉成分の計算用"];

    decouple -> limit [label="補正後電圧"];
    limit -> vdq;
    
    // アンチワインドアップのフィードバック
    limit -> pi_calc [color=red, style=dotted, label=" 飽和時に積分を\n 巻き戻し (AWU)"];
}

```

### 図2：電圧の円制限（サチュレーション判断）のロジック

```graphviz
digraph Limit_Logic {
    rankdir=TB;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    start [label="計算された電圧指令 (vd, vq)", fillcolor="#F5F5F5", style=filled];
    calc_length [label="ベクトルの長さを計算\nvm = sqrt(vd² + vq²)", shape=ellipse];
    check [label="vm > Vmax ?", shape=diamond, fillcolor="#FFFFD2", style=filled];
    
    pass [label="そのまま出力\n(健全領域)", fillcolor="#E6FFE6", style=filled];
    scale [label="ベクトルの長さを縮小\nvd, vq を Vmax/vm 倍にする", fillcolor="#FFD2D2", style=filled];
    awu [label="アンチワインドアップ作動\n今回の積分増分を消去して保持", fillcolor="#FFD2D2", style=filled];

    start -> calc_length;
    calc_length -> check;
    
    check -> pass [label="No (制限内)"];
    check -> scale [label="Yes (飽和)"];
    scale -> awu;
}

```