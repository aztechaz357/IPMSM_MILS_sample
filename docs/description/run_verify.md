ご提示いただいた `run_verify.m` は、構築したMILSモデルが「エラーなく正常に動くか」「制御が破綻していないか」を最短時間でチェックするための自動クイック検証（スモークテスト）用スクリプトです。

これまでのデモスクリプト群とは異なり、グラフ画像などの重い出力を一切行わず、**コンソール上の数値だけで素早くモデルの健全性を確認できる**のが特徴です。

---

## 1. 処理フローと検証サイクル（図示）

このスクリプトが実行する一連のステップをGraphvizで視覚化します。

```dot
digraph VerifyWorkflow {
    fontname="Helvetica,Arial,sans-serif"
    node [fontname="Helvetica,Arial,sans-serif", fontsize=10, shape=box, style=filled, fillcolor="#F8F9F9"]
    edge [fontname="Helvetica,Arial,sans-serif", fontsize=9]
    rankdir=TB;

    Start [label="run_verify() 実行開始\n(コマンドラインやCI環境からの呼び出し)", fillcolor="#34495E", fontcolor=white];
    InitPrm [label="【Step 1】パラメータ展開\n(parameter.m を base WS で評価)", fillcolor="#AED6F1"];
    BuildMdl [label="【Step 2】モデルの自動構築\n(build_mils によるクリーンビルド)", fillcolor="#AED6F1"];
    ConfigSolv [label="【Step 3】超短時間シミュレーション設定\n(StopTime を 0.2 秒に制限して高速化)", fillcolor="#D5F5E3"];
    AddProbe [label="【Step 4】速度プローブの動的配置\n(ds_omega_m ➔ omega_log)", fillcolor="#FCF3CF"];
    RunSim [label="【Step 5】シミュレーション実行\n(out = sim(mdl))", fillcolor="#FADBD8"];
    CalcVal [label="【Step 6】結果データの抽出\n(最終速度と最大速度を自動計算)", fillcolor="#FCF3CF"];
    PrintCons [label="【Step 7】コンソールへの結果出力\n(成否確認用の数値をテキスト表示)", fillcolor="#EBDEF0"];
    End [label="検証完了", fillcolor="#34495E", fontcolor=white];

    Start -> InitPrm -> BuildMdl -> ConfigSolv -> AddProbe -> RunSim -> CalcVal -> PrintCons -> End;
}

```

---

## 2. 各処理のポイント解説

### ① 0.2秒の超短時間シミュレーション

* **処理**: `'StopTime', '0.2'`
* **解説**: 目的は「モデルが壊れていないかの検証」であるため、わざわざ長時間のシミュレーションを行う必要がありません。時間を **0.2秒** という極めて短い時間に絞ることで、数秒でテストが終わり、開発のテンポを崩さない設計になっています。

### ② 必要最低限（速度のみ）のピンポイントロギング

* **処理**: `DataStoreName`, `'ds_omega_m'` ➔ `VariableName`, `'omega_log'`
* **解説**: 今回は電流やトルクのデータは無視し、制御の最終結果である「モータの実速度（`ds_omega_m`）」だけを狙い撃ちでロギングしています。メモリ消費を最小限に抑え、処理を徹底的に軽量化しています。

### ③ アサーション（合否判定）の準備となる数値出力

* **処理**: `fprintf('omega_m(final) = %.3f rad/s\n', w(end));`
* **解説**: ターゲットとする目標速度「100.0 rad/s」に対して、最終速度（`w(end)`）と、オーバーシュートの指標となる最大速度（`max(w)`）をテキストで出力します。これにより、グラフを見なくても「無事に加速できているな」「発散していないな」が即座に判断できます。

---

## 3. 他のデモスクリプトとの役割の違い

今回の一連のスクリプト群は、目的別に完璧に使い分けられるように設計されています。

| スクリプト名 | シミュレーション時間 | 出力形式 | 主な用途 |
| --- | --- | --- | --- |
| **`run_demo.m`** | 0.6秒 | 3段構成のPNG画像 | 基本的な動作確認と、手軽なレポート作成 |
| **`run_fault_demo.m`** | 0.6秒 × 3回 | 3行2列のマトリクスPNG画像 | 異常時（故障注入）の挙動比較・設計検証 |
| **`run_verify.m`** | **0.2秒** | **コンソールテキストのみ** | コード変更時の**バグチェック（スモークテスト）** |

---

## 💡 エキスパートガイド

この `run_verify.m` のような軽量スクリプトがあると、例えば「モデルのブロック配置ロジック（`build_mils.m`）を少し書き換えた」とか「制御ゲインの計算式を調整した」という時に、**一瞬でシステム全体が壊れていないかテストできる**ため非常に重宝します。

もし今後、この環境をGitなどのリポジトリで管理されるのであれば、このスクリプトの最後に「もし最終速度が目標値から大きく外れていたらエラー（`error()`）を出す」という一文を追加するだけで、**完全自動のCI/CD（テスト自動化）環境**へアップグレードできますが、そのような自動判定の組み込みに興味はありますか？