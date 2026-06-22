モーターの回転速度、機械角、電気角、極対数の関係は、丸暗記しようとすると「60だっけ？120だっけ？極数だっけ、極対数だっけ？」と混乱しやすいですよね。

忘れてもその場で「単位」と「物理的イメージ」から2秒で導き出せるステップを、Mermaidの図と合わせて整理しました。

---

## 💡 一目でわかる変換マップ

まずは全体のつながりです。左（マクロな回転）から右（ミクロな電気信号）へ流れるイメージを持つと忘れません。

```mermaid
graph LR
    subgraph 1. 時間の変換
        N["回転速度 N <br>[r/min] (rpm)"] -->|"/ 60"| n["回転速度 n <br>[r/sec] (rps)"]
    end

    subgraph 2. 空間の変換
        n -->|"＝ (同値)"| fm["機械角周波数 fm <br>[Hz]"]
        fm -->|"* p_p (極対数)"| fe["電気角周波数 fe <br>[Hz]"]
    end

    style N fill:#f9f,stroke:#333,stroke-width:2px
    style fe fill:#9f9,stroke:#333,stroke-width:2px
    style n fill:#bbf,stroke:#333,stroke-width:1px
    style fm fill:#bbf,stroke:#333,stroke-width:1px
```

---

## 🛠 変換の過程と導出

関係性を忘れたときは、以下の**2つのステップ**を順番に頭の中で組み立てます。

### ステップ1：時間を「分」から「秒」にする（r/min $\rightarrow$ r/sec）

* **意味：** 1分間に $N$ 回転するなら、1秒間には何回転するか？
* **導出：** 1分は60秒なので、60で割るだけです。

$$n = \frac{N}{60} \quad \text{[r/sec]}$$



> 💡 **ここがポイント：**
> 「1秒間に何回転するか」を表す $\text{[r/sec]}$ は、機械的な回転の周波数（1秒間のサイクル数）そのものです。
> つまり、**機械角周波数 $f_m = n = \frac{N}{60} \quad \text{[Hz]}$** となります。

### ステップ2：空間を「機械の回転」から「電気の波」にする（機械角 $\rightarrow$ 電気角）

* **意味：** モーターが物理的に1回転（機械角 $360^\circ$）するとき、電気的な波（N極とS極のペア）は何周期進むか？
* **導出：** 磁石の「N極とS極の1ペア（＝極対数 $p_p$）」を通過するごとに、電気角はちょうど1周期（$360^\circ$）進みます。
* したがって、1回転する間に、電気的な波は **極対数 $p_p$ の数だけ** 繰り返されます。

$$\text{電気角周波数 } f_e = p_p \times f_m \quad \text{[Hz]}$$

---

## 🧠 いつでも思い出せる「導くコツ」

もし公式をド忘れしたら、以下の**極端な具体例**を脳内でイメージしてください。

> 磁石が「N極・S極」の2個（＝**1極対、 $p_p=1$**）のモーターをイメージします。
> 1. これが **1秒間に 1回転（$1 \text{ r/sec} = 1 \text{ Hz}$）** しているとします。
> 2. 目の前をN極とS極が1回ずつ通り過ぎるので、センサーに現れる電気信号も **ちょうど1周期（$1 \text{ Hz}$）** です。
> 3. つまり、 $p_p=1$ のときは **$f_e = f_m$**。
> 
> 
> もし磁石が倍の4個（＝**2極対、 $p_p=2$**）になったら、1回転する間にN極・S極が2回通り過ぎるので、電気信号は **$2 \text{ Hz}$** になります。
> 💡 ここから **「電気角周波数 $f_e$ ＝ 極対数 $p_p$ $\times$ 機械角周波数 $f_m$」** をその場で確信できます。

---

## 🔗 よくある公式「$120$」との紐付け

教科書によく出てくる $f = \frac{PN}{120}$ （$P$ は極数）という公式は、上記のステップをがっちゃんこしただけです。

1. 極数 $P$ と極対数 $p_p$ の関係は、 $P = 2 p_p$ （極数は常に偶数で、ペアの2倍）。つまり $p_p = \frac{P}{2}$。
2. これを先ほどの式に代入します。

$$f_e = p_p \times n = \left(\frac{P}{2}\right) \times \left(\frac{N}{60}\right) = \frac{PN}{120}$$

* 「120」という数字の正体は、**「分を秒にするための $60$」$\times$「極数を極対数にするための $2$」** です。

これからは、「分速を秒速にする（$/60$）」「1回転で通る磁石のペア数をかける（$\times p_p$）」という2段階の物理的イメージだけで、いつでも正確に式を復元できます。制御設計や実装のデバッグ時にぜひこのロードマップを思い出してください！


---
---

$\text{rad/sec}$（角速度 $\omega$）が入ってくると、制御工学やブロック線図で扱う「数式」の世界と、仕様書などの「物理的な回転数・周波数」の世界がすべて一本の線でつながります。

ここでも丸暗記は不要です。**「1回転 ＝ $2\pi \text{ rad}$」** というシンプルな物理イメージだけで、すべての単位をスムーズに行き来できるようになります。

---

## 💡 `rad/sec` を含めた全体マップ

先ほどのマップに「角速度（ラジアン）の世界」を拡張しました。縦軸に $\times 2\pi$ の関係、横軸に $\times p_p$ （極対数）の関係が綺麗に並びます。

```mermaid
graph TD
    subgraph 1. 回転速度の世界
        N["回転速度 N <br>[r/min] (rpm)"] -->|"/ 60"| n["回転速度 n <br>[r/sec] (rps)"]
    end

    subgraph 2. 周波数の世界
        n -->|"＝ (同値)"| fm["機械角周波数 fm <br>[Hz]"]
        fm -->|"* p_p (極対数)"| fe["電気角周波数 fe <br>[Hz]"]
    end

    subgraph 3. 角速度の世界
        n -->|"* 2π"| wm["機械角速度 ωm <br>[rad/sec]"]
        fe -->|"* 2π"| we["電気角速度 ωe <br>[rad/sec]"]
        wm -->|"* p_p (極対数)"| we
    end

    style N fill:#f9f,stroke:#333,stroke-width:2px
    style we fill:#9f9,stroke:#333,stroke-width:2px
    style n fill:#bbf,stroke:#333,stroke-width:1px
    style fm fill:#bbf,stroke:#333,stroke-width:1px
    style wm fill:#bbf,stroke:#333,stroke-width:1px
    style fe fill:#bbf,stroke:#333,stroke-width:1px

```

```mermaid
graph LR
    subgraph 1. 時間の変換
        N["回転速度 N <br>[r/min] (rpm)"] -->|"/ 60"| n["回転速度 n <br>[r/sec] (rps)"]
    end

    subgraph 2. 周波数の世界
        fm["機械角周波数 fm <br>[Hz]"] -->|"* p_p (極対数)"| fe["電気角周波数 fe <br>[Hz]"]
    end

    subgraph 3. 角速度の世界
        wm["機械角速度 ωm <br>[rad/sec]"] -->|"* p_p (極対数)"| we["電気角速度 ωe <br>[rad/sec]"]
    end

    %% 世界をまたぐ結合関係（これで並列感が綺麗に出ます）
    n -->|"＝ (同値)"| fm
    n -->|"* 2π"| wm
    fe -->|"* 2π"| we

    style N fill:#f9f,stroke:#333,stroke-width:2px
    style we fill:#9f9,stroke:#333,stroke-width:2px
    style n fill:#bbf,stroke:#333,stroke-width:1px
    style fm fill:#bbf,stroke:#333,stroke-width:1px
    style wm fill:#bbf,stroke:#333,stroke-width:1px
    style fe fill:#bbf,stroke:#333,stroke-width:1px
```

```mermaid
graph TD
    N["回転速度 N <br>[r/min] (rpm)"] -->|"/ 60"| n["回転速度 n <br>[r/sec] (rps)"]

    subgraph mech["機械の世界（同等レイヤー）"]
        n -->|"＝ (同値)"| fm["機械角周波数 fm <br>[Hz]"]
        n -->|"* 2π"| wm["機械角速度 ωm <br>[rad/sec]"]
    end

    subgraph elec["電気の世界（同等レイヤー）"]
        fe["電気角周波数 fe <br>[Hz]"] -->|"* 2π"| we["電気角速度 ωe <br>[rad/sec]"]
    end

    %% 縦のつながり（極対数倍）
    fm -->|"* p_p (極対数)"| fe
    wm -->|"* p_p (極対数)"| we

    style N fill:#f9f,stroke:#333,stroke-width:2px
    style we fill:#9f9,stroke:#333,stroke-width:2px
    style n fill:#bbf,stroke:#333,stroke-width:1px
    style fm fill:#bbf,stroke:#333,stroke-width:1px
    style wm fill:#bbf,stroke:#333,stroke-width:1px
    style fe fill:#bbf,stroke:#333,stroke-width:1px
```


---

## 🛠 `rad/sec` の導出とつながり

忘れたときは、**「$\text{r/sec}$（1秒間に何回転するか）」から出発**して、縦と横に展開します。

### 1. 機械角速度 $\omega_m \text{ [rad/sec]}$ への変換（縦のつながり）

* **意味：** 1秒間に $n$ 回転するとき、角度（ラジアン）は1秒間にどれだけ進むか？
* **導出：** 「1回転 ＝ $360^\circ$ ＝ $2\pi \text{ rad}$」です。
したがって、1秒間の回転数 $n \text{ [r/sec]}$ に $2\pi$ をかけるだけです。

$$\omega_m = 2\pi n = 2\pi f_m \quad \text{[rad/sec]}$$



> 💡 **$\text{rpm}$ から一気にいく場合：**
> $n = \frac{N}{60}$ なので、 $\omega_m = 2\pi \times \frac{N}{60} = \frac{\pi}{30} N$ となります。
> 「$\frac{\pi}{30}$ をかける」と丸暗記するより、「分速を秒速にして（$/60$）、$2\pi$ をかける」と覚える方がド忘れしません。

### 2. 電気角速度 $\omega_e \text{ [rad/sec]}$ への変換（横のつながり）

* **意味：** モーターが物理的に動く速さ（機械角速度）に対して、中の電気信号・磁界の波はどれだけの速さ（電気角速度）で進むか？
* **導出：** 前述の通り、空間的には「極対数 $p_p$」の分だけ電気的な進みが早くなります。
そのため、機械角速度にそのまま極対数 $p_p$ をかけ算します。

$$\omega_e = p_p \times \omega_m \quad \text{[rad/sec]}$$



---

## 🧠 混乱を防ぐ「思い出しのコツ」

### 「$2\pi$」と「極対数 $p_p$」をかける順番で迷ったら？

* **縦の移動は「単位の変換」：** $\text{Hz}$ や $\text{r/sec}$（回転・周期）から $\text{rad/sec}$（ラジアン）に落とすときは、常に **$\times 2\pi$** です。これは数学的な定義なので、機械角側でも電気角側でも変わりません（$2\pi f_m = \omega_m$、 $2\pi f_e = \omega_e$）。
* **横の移動は「物理（磁石）の変換」：** 機械的な動きから電気的な動きにステップアップするときは、常に **$\times p_p$ （極対数）** です。

「周波数 $f_e$ から電気角速度 $\omega_e$ を一発で出したい！」というときは、上記のマップを思い浮かべて、「下に行ってから右に行く（$f_m \rightarrow \omega_m \rightarrow \omega_e$）」**のも**「右に行ってから下に行く（$f_m \rightarrow f_e \rightarrow \omega_e$）」のも、結局通るルート（掛ける係数）は同じになることが分かります。

$$\omega_e = 2\pi f_e = 2\pi (p_p \cdot f_m) = p_p \cdot (2\pi f_m) = p_p \cdot \omega_m$$

この十字のマップの構造が頭に入っていると、コードの実装やブロック線図のゲイン設定で「あれ、ここに $2\pi$ いるんだっけ？ $p_p$ かけるんだっけ？」と迷ったときに、一瞬でセルフチェックができるようになります。


---