ご提示いただいた `run_demo.m` は、**MILS環境の構築、シミュレーションの実行、データの自動回収、そして結果グラフの画像保存までを「完全にノンストップかつ全自動」で行うためのデモ・バッチ実行用スクリプト**です。

コメントにある通り、`matlab -batch "addpath('src'); run_demo"` のようにコマンドラインからGUI（画面）を開かずに実行できる設計になっており、**CI/CD（自動テスト環境）や大量のパラメータスイープ実験**にそのまま組み込める非常に実用的なコードです。

このスクリプト全体の処理の流れと、裏で行われているSimulinkモデルへの動的アプローチについて解説します。

---

## 1. 処理フローとモデルへの動的変更（図示）

このスクリプトが実行する一連のステップと、途中でSimulinkモデルへ動的に追加される「ロギング用ブロック（プローブ）」の構造をGraphvizで視覚化します。

```dot
digraph RunDemoWorkflow {
    fontname="Helvetica,Arial,sans-serif"
    node [fontname="Helvetica,Arial,sans-serif", fontsize=10, shape=box, style=filled, fillcolor="#F8F9F9"]
    edge [fontname="Helvetica,Arial,sans-serif", fontsize=9]
    rankdir=TB;

    // 処理フロー
    subgraph cluster_flow {
        label = "run_demo() 実行フロー";
        color = "#34495E";
        style = dashed;
        
        Step1 [label="1. パラメータのロード\n(parameter.m をベースWSで評価)", fillcolor="#AED6F1"];
        Step2 [label="2. モデルの自動構築\n(build_mils の呼び出し)", fillcolor="#AED6F1"];
        Step3 [label="3. ソルバー・時間の再設定\n(固定ステップ、0.6秒終了に上書き)", fillcolor="#AED6F1"];
        Step4 [label="4. ロギングプローブの動的配置\n(DSR と To Workspace ブロックの挿入)", fillcolor="#FCF3CF"];
        Step5 [label="5. シミュレーション実行\n(out = sim(mdl))", fillcolor="#D5F5E3"];
        Step6 [label="6. グラフプロット & 画像保存\n(Visible off の figure から PNG 出力)", fillcolor="#EBDEF0"];
        
        Step1 -> Step2 -> Step3 -> Step4 -> Step5 -> Step6;
    }

    // 動的配置されるブロックのイメージ
    subgraph cluster_model_change {
        label = "モデルに追加されるロギングプローブ (計5組)";
        color = "#E67E22";
        style = dashed;
        
        DSM [label="Data Store Memory\n(例: ds_omega_m)", shape=cds, fillcolor="#FCF3CF"];
        DSR [label="Data Store Read\n(p_log_w)", fillcolor="#FADBD8"];
        ToWS [label="To Workspace\n(tw_log_w)", fillcolor="#FADBD8"];
        
        DSM -> DSR [style=dotted, label=" 読み出し"];
        DSR -> ToWS [label=" 信号線 (1e-4s周期サンプリング)"];
    }
    
    Step4 -> DSR [lhead=cluster_model_change, color="#E67E22", style=bold];
}

```

---

## 2. 各フェーズの詳しい解説と「プロの技」

このスクリプトには、Simulinkをスクリプト制御するうえでの優れたテクニックがいくつも散りばめられています。

### ① 安全なパラメータ展開

* **処理**: `evalin('base', ...)`
* **解説**: `parameter.m` を現在の関数内ではなく、MATLABの「ベースワークスペース（共通エリア）」で実行させています。これにより、Simulinkモデルがいつでもパラメータを参照できる状態を確実に作り出しています。

### ② ロギングプローブの動的追加（ここが一番秀逸です）

* **処理**: `add_block` と `add_line` をループで処理
* **解説**: モデル（`MILS.slx`）の内部構造を汚すことなく、**データの監視カメラ（プローブ）を外付けで自動配線**しています。
* 共有メモリ（Data Store Memory）からデータを吸い出す `Data Store Read` と、それをMATLAB側に配列として保存する `To Workspace` ブロックのペアを、座標をずらしながら（`y = y + 40`）5つ自動生成しています。既にブロックが存在する場合は二重に作らない安全設計（`isempty(find_system(...))`）になっています。

### ③ バックグラウンドでのグラフ生成と保存

* **処理**: `f = figure(..., 'Visible','off');` と `exportgraphics`
* **解説**: `Visible`, `'off'` にすることで、**画面上に一切グラフのウィンドウをポップアップさせずに**裏でグラフを描画しています。サーバーやPCのバックグラウンドで処理を実行させる（バッチ処理）ための定石です。
* 保存には古い `saveas` ではなく、R2020a以降推奨の `exportgraphics` を使用して高解像度（120 dpi）で美しいPNG画像として出力しています。

---

## 3. シミュレーション結果の確認ポイント

このデモを実行すると、モータの速度（$\omega$）、三相電流（$i_{uvw}$）、発生トルク（$T_e$）の3段プロットが出力されます。

前回の `parameter.m` の設定を引き継いでいる場合、**0.10秒時点でU相の上アームがオープン故障**する設定になっています。そのため、保存された画像（`mils_result.png`）を観察すると、以下のような挙動が見て取れるはずです。

* **0.0 ～ 0.1秒**: 指令値通りに綺麗にモータ速度が立ち上がり、電流・トルクも安定。
* **0.1秒以降**: 故障注入によりU相の電流が正の方向に振れなくなる（または遮断される）ため、三相のバランスが崩れ、**トルク（$T_e$）に激しい脈動（ガタつき）が発生**し、実速度も影響を受ける。

---

## 💡 エキスパートガイド

このスクリプトによって「モデル構築 ➔ 実験 ➔ レポート用画像出力」という開発サイクルが1秒も手動操作を挟まずに完了するようになりました。

今後この環境をさらに発展させるにあたり、今回はシミュレーション時間を `0.6秒` に短縮していますが、**故障発生（0.1秒）の前後で制御器の挙動やモータの挙動を拡大して詳細に分析したい部分などはありますか？** 必要であれば、特定の時間枠をクローズアップして画像保存するようなスクリプトの拡張方法も提案できます！