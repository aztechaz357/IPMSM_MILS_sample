このMATLABコード `motor_out` は、モータの「肉体（状態変数）」の内部で計算された抽象的な値を、現実の測定器や制御器で扱える「具体的な物理量（三相電流、トルク、正規化された角度など）」に変換して外部へ出力する役割を持っています。

いわば、モータ内部の隠れた状態を、僕たちが観測できる形に「翻訳・可視化」する関数です。物理的な意味を3つのポイントに分けて解説します。

---

## 1. 電流の逆座標変換（$dq \rightarrow \alpha\beta \rightarrow uvw$）

### 物理的意味

モータの内部計算（状態方程式）では、扱いやすさのためにローターと一緒に回転する直流的な世界（$dq$軸）で電流 $i_d, i_q$ を扱っていました。しかし、**実際にモータの銅線（U・V·W相の巻線）を流れているのは、目に見える三相交流電流**です。

ここでは、電流コントローラで行った変換とは真逆のステップ（逆パーク変換・逆クラーク変換）を踏むことで、「$d$軸・$q$軸の電流がこれだけのとき、実際のU相、V相、W相の電線には何アンペアの交流電流が流れているか」を物理的に再現しています。

### 数式

コード内の `ialpha`, `ibeta` は、回転座標から固定座標へ戻す**逆パーク変換**です。

$$i_\alpha = i_d \cos\theta_e - i_q \sin\theta_e$$

$$i_\beta = i_d \sin\theta_e + i_q \cos\theta_e$$

続いて、直交二相から実際の三相の電線へと分配する逆クラーク変換（等振幅変換）を行います。

$$i_u = i_\alpha$$

$$i_v = -\frac{1}{2}i_\alpha + \frac{\sqrt{3}}{2}i_\beta$$

$$i_w = -\frac{1}{2}i_\alpha - \frac{\sqrt{3}}{2}i_\beta$$

この変換によって、綺麗な三相交流波形（120°ずつ位相がずれたサイン波）が導き出されます。

---

## 2. 電気角の正規化（$0 \sim 2\pi$ への丸め）

### 物理的意味

モータが回り続けると、累積の回転角度（機械角 $\theta_m$ や電気角 $\theta_e$）は、 $2\pi, 4\pi, 100\pi, 1000\pi \dots$ と無限に大きくなっていきます。

しかし、制御器やインバータが知りたいのは「無限に増え続ける累積値」ではなく、「いま現在の磁極の周期（ $0^\circ \sim 360^\circ$ ）の中のどこに磁石がいるのか」というピンポイントな位相情報です。
そのため、`mod(the, 2*pi)` を使って、角度を常に $0 \sim 2\pi$（ $\text{rad}$ ）の範囲にパッキング（巻き直し）しています。

### 数式

数学的には、電気角の全累積値 $\theta_{e\_total}$ を $2\pi$ で割った「余り（剰余）」を求めています。

$$\theta_e = \theta_{e\_total} \pmod{2\pi}$$

これにより、モータが何万回転しようとも、出力される電気角は必ず $[0, 2\pi)$ の間に美しく収まり、次の制御タスクでそのまま使えます。

---

## 3. 電磁トルク $T_e$ の出力

### 物理的意味

モータの肉体内部（状態方程式）で発生した電磁トルクを、外部の軸出力（計測されるトルク）として再計算しています。埋込磁石同期モータ（IPMSM）なので、ここでも磁石の力（第1項）とローター鉄心の吸引力（第2項）の合算値が出力されます。

### 数式

$$T_e = \frac{3}{2} P_n \left\{ \psi i_q + (L_d - L_q) i_d i_q \right\}$$

---

## Graphvizによる「内部状態から物理出力への翻訳」マップ

このコードが状態変数ベクトル $x$ を分解し、どのような物理量として外部に送り出しているのか、その構造を可視化しました。

```graphviz
digraph Motor_Output_Flow {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 入力：モータの内部状態変数
    subgraph cluster_state {
        label="モータ内部状態変数 (x)";
        style=filled;
        color="#F5F5F5";
        id [label="d軸電流 (id)", fillcolor="#E6F2FF", style=filled];
        iq [label="q軸電流 (iq)", fillcolor="#E6F2FF", style=filled];
        wm [label="機械角速度 (wm)", fillcolor="#E6F2FF", style=filled];
        thm [label="機械角 (thm)", fillcolor="#E6F2FF", style=filled];
    }

    // 計算・変換ブロック
    elec_ang [label="電気角換算\nthe = Pn * thm", shape=ellipse];
    
    subgraph cluster_inv_transform {
        label="逆座標変換";
        style=dashed;
        color=gray;
        inv_park [label="逆パーク変換\n(dq -> αβ)"];
        inv_clark [label="逆クラーク変換\n(αβ -> uvw)"];
        inv_park -> inv_clark [label="iα, iβ"];
    }

    mod_calc [label="2πでの剰余計算\nmod(the, 2π)", shape=ellipse];
    tq_calc [label="電磁トルク再計算\nTe = f(id, iq)", shape=ellipse];

    // 最終的な観測可能出力
    subgraph cluster_outputs {
        label="外部出力変数の生成 (観測値)";
        style=filled;
        color="#FFF5EE";
        out_iuvw [label="三相相電流\niuvw [iu, iv, iw]", fillcolor="#FFFFD2", style=filled];
        out_the  [label="正規化電気角\ntheta_e (0〜2π)", fillcolor="#FFFFD2", style=filled];
        out_wm   [label="機械角速度\nomega_m", fillcolor="#FFFFD2", style=filled];
        out_te   [label="電磁トルク\nTe", fillcolor="#FFFFD2", style=filled];
    }

    // 信号の結線
    // 電流ルート
    id -> inv_park;
    iq -> inv_park;
    inv_clark -> out_iuvw;

    // 角度・位相ルート
    thm -> elec_ang;
    elec_ang -> inv_park [label="cos/sin用基準角"];
    elec_ang -> mod_calc;
    mod_calc -> out_the;

    // 速度ルート
    wm -> out_wm [label="そのままスルーパス"];

    // トルクルート
    id -> tq_calc [style=dotted];
    iq -> tq_calc [style=dotted];
    tq_calc -> out_te;
}

```