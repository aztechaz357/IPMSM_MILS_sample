
<!-- @import "[TOC]" {cmd="toc" depthFrom=1 depthTo=6 orderedList=false} -->

<!-- code_chunk_output -->

- [1. PWM（パルス幅変調）生成](#1-pwmパルス幅変調生成)
  - [物理的意味](#物理的意味)
  - [数式](#数式)
- [2. 故障注入とインバータレグの出力電圧](#2-故障注入とインバータレグの出力電圧)
  - [物理的意味](#物理的意味-1)
    - [① 通常のスイッチング（$S_u$ と $S_l$ が相補的）](#1-通常のスイッチングs_u-と-s_l-が相補的)
    - [② 両方のスイッチがOFF（オープン故障、またはデッドタイム時）](#2-両方のスイッチがoffオープン故障-またはデッドタイム時)
- [3. 三相交流の相電圧と中性点電位](#3-三相交流の相電圧と中性点電位)
  - [物理的意味](#物理的意味-2)
  - [数式](#数式-1)
- [図1：1相（レグ）の物理構造と電圧決定ロジック](#図11相レグの物理構造と電圧決定ロジック)
- [図2：三相レグ電圧からモータ相電圧への計算フロー](#図2三相レグ電圧からモータ相電圧への計算フロー)

<!-- /code_chunk_output -->

---

このMATLABコードは、**三相電圧形インバータ**の動作、およびその中の一相（U相）でスイッチの故障（オープン／ショート）が発生したときの挙動を物理的・電気的にシミュレーションしたものです。

コードの各ブロックが持つ物理的な意味を、数式と図を用いて順を追って解説します。

---

## 1. PWM（パルス幅変調）生成

コードの「2. PWM生成」では、モータに流したい電流・電圧の指令値（デューティ）を、実際のスイッチのON/OFF信号（ゲート信号）に変換しています。

### 物理的意味

インバータは直流電圧 $V_{dc}$ から任意の交流電圧を作り出すため、高周波の**三角波キャリア信号**と**デューティ指令値**を比較する「三角波比較方式PWM」を使用します。

### 数式

コード内の `tri = abs(2 * (ph - floor(ph + 0.5)))` は、振幅 $[0, 1]$、周波数 $f_c$ の対称三角波 $v_{tri}(t)$ を生成しています。
各相 $k \in \{u, v, w\}$ のデューティ指令値を $d_k$ とすると、上アームスイッチの指令 $S_u(k)$ は次のように決定されます。

$$S_u(k) = \begin{cases} 1 & (d_k > v_{tri}(t)) \\ 0 & (d_k \le v_{tri}(t)) \end{cases}$$

下アームスイッチの指令 $S_l(k)$ は、短絡を防ぐために上アームと逆の動作（相補動作）を原則とするため、次式となります。

$$S_l(k) = 1 - S_u(k)$$

---

## 2. 故障注入とインバータレグの出力電圧

コードの「3. 故障注入」と「4. インバータ各脚(レグ)の出力電圧決定」は、インバータのスイッチング素子（IGBTやMOSFETなど）と、並列に接続された**還流（フリーホイール）ダイオード**の物理的な動作を表しています。

### 物理的意味

インバータの1つの相（レグ）は、直流母線のプラス側（$V_{dc}$）につながる上アームと、マイナス側（GND: $0\text{V}$）につながる下アームで構成されています。

スイッチの状態とモータから流れる電流の向きによって、出力されるレグ電圧 $v_{leg}$ は以下のように物理的に決定されます。

#### ① 通常のスイッチング（$S_u$ と $S_l$ が相補的）

* **$S_u = 1, S_l = 0$（上ON）**：出力は直流母線に直結されるため、 $v_{leg} = V_{dc}$ となります。
* **$S_u = 0, S_l = 1$（下ON）**：出力はGNDに直結されるため、 $v_{leg} = 0$ となります。
*(※コード上、故障によって上下が同時にON（$S_u=1, S_l=1$）になった場合は、簡易的に $V_{dc}$ を出力するモデルにしています。)*

#### ② 両方のスイッチがOFF（オープン故障、またはデッドタイム時）

スイッチが両方ともOFF（$S_u = 0, S_l = 0$）のとき、出力端子は浮いた状態（ハイインピーダンス）になります。しかし、モータはインダクタンス（コイル成分）を持っているため、**電流を流し続けようとする物理的性質**があります。このとき、スイッチに並列な「還流ダイオード」を電流が通るため、電圧は**電流の向き $i_{uvw}$** によって強制的に決まります。

* **電流がモータへ流れ込んでいる場合（$i > 0$）**
下側アームのダイオードが導通し、GNDから電流を吸い上げます。

$$\text{流路：GND} \rightarrow \text{下ダイオード} \rightarrow \text{モータ} \quad \Rightarrow \quad v_{leg} = 0$$


* **電流がモータから戻ってきている場合（$i < 0$）**
上側アームのダイオードが導通し、直流母線（電源）へ電流を押し戻します（回生状態）。

$$\text{流路：モータ} \rightarrow \text{上ダイオード} \rightarrow \text{直流母線} \quad \Rightarrow \quad v_{leg} = V_{dc}$$



---

## 3. 三相交流の相電圧と中性点電位

コードの「5. 相電圧の計算」では、各レグの出力電圧（GND基準）から、実際にモータの巻線に印加される**相電圧**（中性点基準）を計算しています。

### 物理的意味

多くの三相モータ（永久磁石同期モータや誘導モータ）は、内部で3つの巻線が1点（中性点 $n$）で結ばれる**Y結線（スター結線）**かつ**中性点非接地**の構造をとっています。
レグ電圧 $v_{u\_leg}, v_{v\_leg}, v_{w\_leg}$ は電源の負極（GND）を基準とした電位ですが、モータの各相の巻線に発生する電圧（相電圧 $v_u, v_v, v_w$）は、モータの内部の中性点電位 $v_n$ を基準としなければなりません。

### 数式

三相の負荷が平衡（各相のインピーダンスが等しい）しており、中性点がどこにも接地されていない場合、キルヒホッフの電流則（各相から中性点に流れ込む電流の総和はゼロ： $i_u + i_v + i_w = 0$）から、中性点電位 $v_n$ は3つのレグ電圧の平均値になります。

$$v_n = \frac{v_{u\_leg} + v_{v\_leg} + v_{w\_leg}}{3}$$

これがコード内の `vn = mean(vleg);` です。

したがって、最終的にモータの各巻線に印加される物理的な相電圧 $v_{uvw}$ は、レグ電圧からこの中性点電位を差し引いたものになります。

$$v_u = v_{u\_leg} - v_n$$

$$v_v = v_{v\_leg} - v_n$$

$$v_w = v_{w\_leg} - v_n$$

これが `vuvw = vleg - vn;` の意味です。この処理があるため、片方の相で故障が起きてレグ電圧のバランスが崩れると、中性点電位 $v_n$ が激しく変動し、健全な残りの相の相電圧にも歪み（故障の影響）が波及するという物理現象が正しく再現されます。


---

Graphviz（DOT言語）を使って、コードが表現している「1相分（レグ）の物理的な回路構造と判定ロジック」**および**「レグ電圧からモータ相電圧への計算フロー」の2つの図を作成しました。

MarkdownのGraphviz表示に対応している環境（コンパイル機能のある閲覧ソフトなど）であれば、以下のコードがそのままSVGの図としてレンダリングされます。対応していない場合でも、テキストから構造が読み取れるよう色やラベルを工夫しています。

---

## 図1：1相（レグ）の物理構造と電圧決定ロジック

コードの「3. 故障注入」と「4. レグ電圧決定」のブロックを表した図です。スイッチのON/OFF（故障による強制固定含む）と、両者OFF時の電流（$i_{uvw}$）の向きによるダイオード還流のルートを示しています。

```graphviz
digraph Leg_Structure {
    rankdir=LR;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 電源レール
    subgraph cluster_power {
        label="直流電源レール";
        style=filled;
        color="#f9f9f9";
        Vdc [label="直流母線 (Vdc)", fillcolor="#FFD2D2", style=filled];
        GND [label="GND (0V)", fillcolor="#D2D2FF", style=filled];
    }

    // レグの内部
    subgraph cluster_leg {
        label="インバータ相レグ (k相)";
        style=dashed;
        color=gray;
        
        Su [label="上アームスイッチ\n(Su=1でON)\n※故障時は1か0に固定", fillcolor="#E6F2FF", style=filled];
        Sl [label="下アームスイッチ\n(Sl=1でON)\n※故障時は1か0に固定", fillcolor="#E6F2FF", style=filled];
        
        D_up [label="上側還流ダイオード\n(モータから戻る電流で導通)", color=red, style=dashed];
        D_lo [label="下側還流ダイオード\n(モータへ吸い込む電流で導通)", color=blue, style=dashed];
    }

    // 出力端子
    Output [label="レグ出力電圧 vleg(k)\n[ Vdc / 0V ]", shape=ellipse, fillcolor="#FFFFD2", style=filled];

    // 通常のスイッチング経路
    Vdc -> Su;
    Su -> Output [label="Su=1 のとき"];
    Output -> Sl;
    Sl -> GND [label="Sl=1 のとき"];

    // 両アームOFF（またはオープン故障）時のダイオード還流経路
    Output -> D_up [color=red, style=dotted];
    D_up -> Vdc [color=red, style=dotted, label="両OFF かつ i < 0\n(回生電流)"];
    GND -> D_lo [color=blue, style=dotted];
    D_lo -> Output [color=blue, style=dotted, label="両OFF かつ i > 0\n(力行電流)"];
}

```

---

## 図2：三相レグ電圧からモータ相電圧への計算フロー

コードの「5. 相電圧の計算」のブロックを表した図です。インバータが物理的に出力した3つの電圧（GND基準）から、Y結線モータの内部電位（中性点電位 $v_n$）を介して、最終的な各相の印加電圧を導き出す流れです。

```graphviz
digraph Voltage_Calculation {
    rankdir=TB;
    fontname="Sans-serif";
    node [fontname="Sans-serif", fontsize=10, shape=box];
    edge [fontname="Sans-serif", fontsize=9];

    // 入力：各脚の出力電圧
    vleg1 [label="U相レグ電圧\nvleg(1)", fillcolor="#FFF0F5", style=filled];
    vleg2 [label="V相レグ電圧\nvleg(2)", fillcolor="#FFF0F5", style=filled];
    vleg3 [label="W相レグ電圧\nvleg(3)", fillcolor="#FFF0F5", style=filled];

    // 中性点電位の導出
    mean [label="平均値の計算\nmean(vleg)", shape=ellipse, fillcolor="#E6FFE6", style=filled];
    vn [label="モータ中性点電位\nvn", shape=doublecircle, fillcolor="#FFFFE0", style=filled];

    vleg1 -> mean;
    vleg2 -> mean;
    vleg3 -> mean;
    mean -> vn;

    // 各相での差し引き（差分電位の決定）
    sub1 [label="減算\n(レグ電圧 - vn)", shape=circle, fillcolor="#F0F0F0", style=filled];
    sub2 [label="減算\n(レグ電圧 - vn)", shape=circle, fillcolor="#F0F0F0", style=filled];
    sub3 [label="減算\n(レグ電圧 - vn)", shape=circle, fillcolor="#F0F0F0", style=filled];

    // U相の計算
    vleg1 -> sub1;
    vn -> sub1 [style=dashed, color=gray];

    // V相の計算
    vleg2 -> sub2;
    vn -> sub2 [style=dashed, color=gray];

    // W相の計算
    vleg3 -> sub3;
    vn -> sub3 [style=dashed, color=gray];

    // 最終出力：モータ巻線への印加電圧
    vu [label="U相 相電圧\nvu", fillcolor="#E6F2FF", style=filled, width=1.5];
    vv [label="V相 相電圧\nvv", fillcolor="#E6F2FF", style=filled, width=1.5];
    vw [label="W相 相電圧\nvw", fillcolor="#E6F2FF", style=filled, width=1.5];

    sub1 -> vu;
    sub2 -> vv;
    sub3 -> vw;
}

```

---