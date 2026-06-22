このMATLABコードは、IPMSM（埋込磁石同期モータ）の内部で起こっている「電気的な現象（回路）」と「機械的な現象（運動）」の相互作用を、微分方程式（状態方程式）を用いてシミュレーションするためのコアモデルです。

複雑に変化する三相交流の動きを、ローター（回転子）と一緒に回転する「$dq$軸座標系」に落とし込んで計算しているのが大きな特徴です。物理的な意味を4つのステップに分けて解説します。

---

## 1. 座標変換（$uvw \rightarrow \alpha\beta \rightarrow dq$）

### 物理的意味

モータの固定子巻線（U, V, W相）に流れる電圧や電流は、時間の経過とともに激しく変化する三相交流です。これをそのまま扱うと計算が非常に複雑になります。
そこで、このコードでは2段階の座標変換（クラーク変換・パーク変換）を行い、ローターの磁石と同じ速度で一緒に回転する視点（$dq$軸）に切り替えています。この視点に立つと、交流だった電圧や電流が、まるで直流のように変化の緩やかな値として扱えるようになります。

* **$d$軸（Direct axis）**：永久磁石が作る磁束と同じ方向の軸（界磁の軸）。
* **$q$軸（Quadrature axis）**：$d$軸から電気的に90°進んだ、トルクを効率よく発生させる軸。

### 数式

コード内の `valpha`, `vbeta` は三相交流を直交二相に変換するクラーク変換（等振幅変換）です。

$$v_\alpha = \frac{2}{3} \left( v_u - \frac{1}{2}v_v - \frac{1}{2}v_w \right)$$

$$v_\beta = \frac{2}{3} \left( \frac{\sqrt{3}}{2}v_v - \frac{\sqrt{3}}{2}v_w \right)$$

続いて、電気角 $\theta_e$ を用いてローター回転座標系へ投影する**パーク変換**を行います。

$$v_d = v_\alpha \cos\theta_e + v_\beta \sin\theta_e$$

$$v_q = -v_\alpha \sin\theta_e + v_\beta \cos\theta_e$$

---

## 2. 電気系の状態方程式（$dq$軸電流のダイナミクス）

### 物理的意味

求めた $v_d, v_q$ の電圧をモータに掛けたとき、各軸の電流 $i_d, i_q$ がどのように変化（応答）するかを表す回路の微分方程式です。

* **抵抗成分（$R i$）**：巻線の銅損による電圧降下です。
* **速度起電力・干渉項（$\omega_e L q i_q$ や $\omega_e (L_d i_d + \psi)$）**：モータが回転することで発生する、電流のインダクタンス成分や磁石の回転による「逆起電力」です。$d$軸と$q$軸の電流が互いに影響を及ぼし合う（干渉する）物理現象を表しています。

### 数式

インダクタンスの電圧式 $v = L \frac{di}{dt}$ を電流の微分形 $\frac{di}{dt}$ について整理したものです。

$$\frac{di_d}{dt} = \frac{1}{L_d} \left( v_d - R i_d + \omega_e L_q i_q \right)$$

$$\frac{di_q}{dt} = \frac{1}{L_q} \left( v_q - R i_q - \omega_e (L_d i_d + \psi) \right)$$

---

## 3. モータトルクの発生（電気 $\rightarrow$ 機械へのエネルギー変換）

### 物理的意味

モータが外部へ出力する回転力（電磁トルク $T_e$）を計算しています。IPMSM（埋込磁石型）の最大の特徴は、**2つの異なる性質のトルクの合計**で回ることです。

1. **マグネットトルク（第1項）**：永久磁石と $q$軸電流 $i_q$ によって生まれる、純粋な磁石の吸引・反発力。
2. **リラクタンストルク（第2項）**：ローターの構造上、$d$軸と$q$軸で磁気の通りやすさ（インダクタンス $L_d, L_q$）が異なるために生まれる、磁気抵抗を最小にしようとする力。IPMSMでは通常 $L_d < L_q$ となるため、$i_d$ にマイナスの電流を流すことでこのリラクタンストルクをプラスに発生させ、トータルトルクを底上げします。

### 数式

$$T_e = \frac{3}{2} P_n \left\{ \psi i_q + (L_d - L_q) i_d i_q \right\}$$

---

## 4. 機械系の状態方程式（回転運動）

### 物理的意味

モータのローターが受ける力のバランス（ニュートンの運動方程式の回転版）です。
モータが発生したトルク $T_e$ から、負荷トルク $T_l$ と、スピードに比例する摩擦の抵抗（粘性摩擦係数 $B \times \omega_m$）を差し引いた残りの力で、モータのローター（慣性モーメント $J$）が加速・減速（$\frac{d\omega_m}{dt}$）します。また、速度を積分すると位置（角度 $\theta_m$）になります。

### 数式

$$\frac{d\omega_m}{dt} = \frac{1}{J} \left( T_e - T_l - B \omega_m \right)$$

$$\frac{d\theta_m}{dt} = \omega_m$$

---

## Graphvizによる物理現象の相互連動マップ

このコードが表す一連の物理ループ（電圧から電流が生まれ、トルクが発生し、ローターが回って位置が変わり、それがまた次の電圧に影響する）をGraphvizで可視化しました。

```graphviz
digraph Motor_Dynamics {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 入力
    vuvw [label="三相入力電圧\nvuvw [vu, vv, vw]", fillcolor="#FFFFD2", style=filled];
    Tl [label="負荷トルク\nTl", fillcolor="#FFD2D2", style=filled];

    // 座標変換ブロック
    subgraph cluster_transform {
        label="座標変換";
        style=dashed;
        color=gray;
        clark [label="クラーク変換\n(三相 -> αβ)"];
        park [label="パーク変換\n(αβ -> dq)"];
        clark -> park [label="vα, vβ"];
    }

    // 電気系ブロック
    subgraph cluster_electrical {
        label="電気系ダイナミクス";
        style=filled;
        color="#F0F8FF";
        did [label="d軸電流の微分 (did)\n磁束方向の慣性", fillcolor="#E6F2FF", style=filled];
        diq [label="q軸電流の微分 (diq)\nトルク方向の慣性", fillcolor="#E6F2FF", style=filled];
    }

    // トルク発生
    torque [label="電磁トルク計算 (Te)\nマグネット + リラクタンス", fillcolor="#E6FFE6", style=filled, shape=ellipse];

    // 機械系ブロック
    subgraph cluster_mechanical {
        label="機械系ダイナミクス";
        style=filled;
        color="#F5F5F5";
        dwm [label="機械角速度の微分 (dwm)\n慣性モーメント J の加速", fillcolor="#FFFFFF", style=filled];
        dthm [label="機械角の微分 (dthm)\n位置への積分", fillcolor="#FFFFFF", style=filled];
    }

    // 信号の流れ
    vuvw -> clark;
    park -> did [label="vd"];
    park -> diq [label="vq"];
    
    did -> torque [label="id"];
    diq -> torque [label="iq"];
    
    torque -> dwm [label="Te"];
    Tl -> dwm [label="減速要素"];
    dwm -> dthm [label="wm"];

    // フィードバックループ（回転による逆起電力や角度の変化）
    dthm -> park [style=dashed, color=blue, label=" 現在の電気角 θe\n(座標回転の基準)"];
    dwm -> did [style=dashed, color=red, label=" 電気角速度 we\n(速度起電力の干渉)"];
    dwm -> diq [style=dashed, color=red, label=" 電気角速度 we\n(逆起電力)"];
}

```