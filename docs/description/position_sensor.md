このMATLABコード `position_sensor` は、モータの軸に取り付けられた**位置センサ（レゾルバや光学式エンコーダなど）が、現実のアナログな回転角をデジタルの値として読み取る瞬間の物理現象**をシミュレーションしています。

現実世界では角度は「連続した滑らかな値」ですが、マイコンやセンサの内部に入った瞬間に、ビット数に応じた「カクカクとした段階的な値（デジタル値）」に形を変えます。この現象を「量子化（Quantization）」と呼びます。

物理的な意味を2つのポイントに分けて解説します。

---

## 1. 角度の量子化（12bitデジタル変換の物理）

### 物理的意味

このコードでは、ハイブリッド車や産業用モータでよく使われる高信頼性センサ「レゾルバ」の12ビットモデルを想定しています。
12ビットのデジタル世界では、1回転（電気角 $2\pi = 360^\circ$）を $2^{12} = 4096$ 分割した細かさでしか角度を表現できません。

物理的には、どれだけモータが滑らかに回っていても、センサの出力データは細かな階段を上るような「カクカクとした動き」になり、そこには必ず量子化誤差（丸め誤差）が含まれます。このコードは、その「センサの限界（粗さ）」を忠実に再現することで、制御がそのノイズに耐えられるかをテストするために存在しています。

### 数式

12ビットの分解能を $N_{bits} = 12$ とします。このとき、デジタルデータの最小単位（1 LSB: Least Significant Bit）が持つ物理的な角度の隙間 $q$ は次のように計算されます。

$$q = \frac{2\pi}{2^{12}} = \frac{2\pi}{4096} \approx 0.001534 \text{ rad} \quad (\approx 0.0879^\circ)$$

実際の滑らかな電気角を $\theta_e$ とすると、この最小刻み $q$ で四捨五入（`round`）され、デジタルに変換された計測角度 $\theta_{meas}$ は次式で表されます。

$$\theta_{meas} = \text{round}\left( \frac{\theta_e}{q} \right) \times q$$

この処理により、$\theta_e$ が $q/2$ 変動するまでは計測値がピクリとも動かず、超えた瞬間にポンと $q$ だけジャンプする、センサ特有の階段状の挙動が再現されます。

---

## 2. 速度の理想計測（スルーパス）

### 物理的意味

実機では、モータの回転速度（ $\omega_m$ ）を直接測るスピードメーターのようなセンサを別途つけることは稀です。通常は、先ほど量子化した「角度の階段」が1秒間に何段進んだかという**デジタル差分（微分）計算**によって、マイコンが速度を推定します。

しかし、階段状にカクカク動く角度を無理やり微分すると、速度データに激しい「ガタつき（微分ノイズ）」が発生し、フィルターをかけるなどの面倒な処理が必要になります。

このコードの「2. 速度の計測」では、`omega_meas = omega_m;` となっており、モータの真の速度（連続で綺麗な値）をそのままコントローラに渡しています。これは、「今回は速度センサのノイズや遅れは無視して、理想的にスピードが測れていると仮定してシミュレーションしよう」という、モデルをシンプルに保つための割り切り（理想化）を意味しています。

---

## Graphvizによる「アナログからデジタルへの変調」マップ

このコードが、滑らかな物理量をどのようにデジタル風にカクカクさせて出力しているのか、その処理構造を可視化しました。

```graphviz
digraph Sensor_Quantization_Flow {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 入力：モータの真の物理量（アナログ・連続値）
    subgraph cluster_physical {
        label="モータ内部の真値 (滑らかな連続値)";
        style=filled;
        color="#F5F5F5";
        theta_e [label="実際の電気角\ntheta_e (0〜2π)", fillcolor="#E6F2FF", style=filled];
        omega_m [label="実際の機械角速度\nomega_m", fillcolor="#E6F2FF", style=filled];
    }

    // センサ内部の物理・デジタル変換ロジック
    subgraph cluster_sensor_inside {
        label="12bit レゾルバ（センサ内部）";
        style=dashed;
        color=gray;
        
        calc_lsb [label="最小刻みの計算\nq = 2π / 4096", shape=ellipse];
        div_q     [label="刻み幅で割る\ntheta_e / q"];
        round_val [label="四捨五入（デジタル化）\nround(...)"];
        mul_q     [label="物理的な角度に戻す\n× q"];
        
        calc_lsb -> div_q [style=dotted, label="刻み幅 q"];
        div_q -> round_val;
        round_val -> mul_q;
        calc_lsb -> mul_q [style=dotted, label="刻み幅 q"];
    }

    // 出力：マイコンが受け取る計測値（デジタル・段階値）
    subgraph cluster_measured {
        label="センサ計測出力 (マイコンへ送る値)";
        style=filled;
        color="#FFF5EE";
        theta_meas [label="計測電気角\ntheta_meas\n(カクカクした階段状データ)", fillcolor="#FFFFD2", style=filled];
        omega_meas [label="計測角速度\nomega_meas\n(ノイズなし理想データ)", fillcolor="#FFFFD2", style=filled];
    }

    // 信号の結線
    theta_e -> div_q;
    mul_q -> theta_meas;
    
    omega_m -> omega_meas [color=green, penwidth=2, label=" 理想的なスルーパス"];
}

```

これでシミュレーション内の一連の登場人物（インバータ、モータ本体、指令ジェネレータ、電流制御器、そしてこの位置センサ）がすべて揃いましたね！これらがループすることで、モータ制御全体の仮想実験ができるようになっています。