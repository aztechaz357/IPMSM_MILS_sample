# ControlStudy_0003 — IPMSM MILS シミュレーション

埋込磁石同期モータ (IPMSM) のベクトル制御を題材にした MILS
(Model-In-the-Loop Simulation) モデルです。`models/MILS.slx` に実装され、
プラント（モータ・インバータ・センサ）と制御（マルチレートタスク）を含みます。

`MILS.slx` は **コード（`src/blocks/*.m`）+ 配線（`src/wiring_data.m`）+ 構築スクリプト
（`src/build_mils.m`）から自動生成**される成果物です。`.slx` を直接編集する必要はなく、
これらの `.m` から再現できます。

## MILS.slx の作成手順（クイックスタート）

**前提**: MATLAB + Simulink（R2025b で作成・確認。Stateflow ライセンスは不要）。

1. このプロジェクトフォルダを MATLAB で開く（カレントフォルダにする）。
2. コマンドウィンドウで次を実行する:

   ```matlab
   make_mils
   ```

   これだけで `src/blocks/*.m`（各ブロックのコード）と `src/wiring_data.m`（配線）から
   `models/MILS.slx` が**丸ごと生成**され、モデルが開きます（既存 `.slx` は不要）。

3. シミュレーションを実行する:

   ```matlab
   main
   ```

   実行後、Plant 内の Scope に 相電流 / 速度 / トルク が表示されます。

> コマンドラインから一括で行う場合:
> ```
> matlab -batch "make_mils"          % 生成のみ
> matlab -batch "make_mils; main"    % 生成 + シミュレーション
> ```

その他のデモ: `run_demo`（結果図出力）, `run_fault_demo`（U相アーム故障）,
`run_sensor_demo`（電流センサ誤差）。

## モデル構成 (`models/MILS.slx`)

```
SystemControl ──Trigger──> Control ──(Data Store Memory)──> Plant
   (タスクトリガ生成)        (マルチレート制御)               (プラント模擬)
        ▲                                                       │
        └──────────────── Command (指令プロファイル) ───────────┘
```

タスク間・プラント間の信号はすべて **Data Store Memory** で受け渡します
（ルート階層に `ds_*` を定義）。制御・物理ロジックは **MATLAB Function**
ブロックで実装しています。

主要ブロック（Data Store Memory / 各サブシステム / 各タスク / Data Store Read・Write /
Constant）には日本語の説明(`Description`)を付与し、ブロック注釈 `%<Description>` で
ダイアグラム上に表示しています。Data Store Memory はサブシステムと重ならないよう、
ダイアグラム下部にグリッド配置しています（レイアウト: `results/mils_layout.png`）。

### Plant（プラントモデル）
| ブロック | 役割 |
|---|---|
| インバータ模擬 | デューティ + 三角波キャリア比較で相電圧を生成（実PWM）。各脚を上/下スイッチで個別モデル化し **U相アーム故障**を注入可能 |
| モータモデル_状態方程式 / _出力 | IPMSM の dq 連続系状態方程式（積分器で id, iq, ω, θ を積分） |
| 電流センサ模擬 | 相電流計測。ゲイン誤差・オフセット誤差・ホワイトノイズ・AD量子化を設定可能（ADC相当の離散サンプル Tc で動作） |
| 位置センサ模擬 | 電気角の量子化（レゾルバ模擬）+ 速度 |

### Control（マルチレートタスク）
| タスク | 周期 | ブロック | 役割 |
|---|---|---|---|
| Task_Carrier | 1/fc (=500µs) | 電流制御器 + PWM信号作成器 | dq電流PI+非干渉化（電流指令→電圧指令）→ デューティ生成 |
| Task_One_ms | 1ms | トルク指令_電流指令変換 | id=0 制御でトルク指令→電流指令 |
| Task_Five_ms | 5ms | 速度指令_トルク指令変換 | 速度PI制御（速度指令→トルク指令） |
| Task_Ten_ms | 10ms | 速度指令生成 | 速度指令のレートリミッタ（加速度制限） |

### Command
速度指令（0.05s に **1000 r/min** ステップ）と負荷トルク（0.5s に 2 N·m ステップ）の
プロファイルを生成します。速度は人間が指定しやすい回転速度 **N [r/min]** で与え、
`command_gen` 内で 回転速度[r/s]・機械角周波数 fm[Hz]・電気角周波数 fe[Hz]・
機械角速度 ωm[rad/s]・電気角速度 ωe[rad/s] を算出します（出力は機械角速度指令 ωm [rad/s]）。

## ファイル構成
| ファイル | 内容 |
|---|---|
| `src/parameter.m` | モータ諸元・制御ゲイン・サンプル時間（`mils_prm` ベクトルに集約） |
| `make_mils.m` | **エントリ**（プロジェクト直下）：パス設定→`build_mils`→モデルを開く |
| `src/build_mils.m` | 空モデルから MILS.slx を丸ごと自動生成するスクリプト（スケルトン＋中身） |
| `src/export_blocks.m` | 逆方向：MILS.slx 内の Function コードを `src/blocks/*.m` へ書き戻す |
| `src/export_wiring.m` | 逆方向：MILS.slx の全結線を `src/wiring_data.m` へ書き戻す |
| `src/wiring_data.m` | 全結線データ（`build_mils` が読み込み、`export_wiring` が生成） |
| `src/configuration.m` | ソルバ設定（ode4 固定ステップ, dt=1µs） |
| `src/run_verify.m` | ビルド→短時間 sim で速度追従を確認 |
| `src/run_demo.m` | ビルド→0.6s sim→結果図を `results/mils_result.png` に保存 |
| `src/run_fault_demo.m` | U相アーム故障（健全/上アーム/下アーム）を比較し `results/mils_fault.png` に保存 |
| `src/run_sensor_demo.m` | 電流センサ誤差（理想 vs 誤差あり）を比較し `results/sensor_error.png` に保存 |
| `src/main.m` | **実行エントリ**：モデルを開き sim 実行→Plant の Scope を表示 |
| `src/blocks/*.m` | 各 MATLAB Function ブロックのソース（`build_mils.m` が読み込んで埋め込む） |

## 使い方

### シミュレーションを実行する（基本）

`src/main.m` を実行するだけで、モデルを開き→パラメータ／ソルバ設定→シミュレーション
実行まで行います。実行後（実行中）、**Plant 内の Scope** に 相電流・速度・トルク が
表示されます。

```matlab
% プロジェクトルートで
addpath('src');
main
```

### モデルを（再）構築する

最も簡単なのはプロジェクト直下で `make_mils` を実行することです（上記クイックスタート）。
中核の `build_mils.m` は **空の新規モデル(`new_system`)から MILS.slx を丸ごと自動生成**
します（タスクトリガ生成器・4サブシステム・triggered タスク・全配線・プラント・制御・
指令・Data Store・注釈まで）。**既存の MILS.slx は不要** で、MATLAB+Simulink があれば
バージョンに依存せず再生成できます。各 Function のソースは `src/blocks/*.m`、配線は
`src/wiring_data.m` にあり、編集後は再構築すると反映されます。

```matlab
make_mils                        % 推奨: パス設定込みで生成して開く
% または個別に:
addpath('src');
build_mils('models/MILS.slx');   % 空モデルから MILS.slx を生成
```

### 結果図を出力する

```
matlab -batch "addpath('src'); run_demo"
```

### GUI で編集した内容を .m に書き戻す（逆方向）

通常は `.m → .slx`（`build_mils`）ですが、Simulink GUI で編集した内容のうち
**コード**と**配線**は `.m` に書き戻せます（`.slx → .m`）。これにより往復
（`.m → .slx → GUI編集 → .m → .slx`）が可能です。

```matlab
export_blocks    % 各 MATLAB Function のコードを src/blocks/*.m へ書き戻す
export_wiring    % モデルの全結線を src/wiring_data.m へ書き戻す
```

- `export_blocks` の出力名は各ブロックの**関数名**（例 `inverter.m`）。`build_mils` の
  読み込み名と一致するため、そのまま再ビルドできます。
- `export_wiring` は全ポート結線を `wiring_data.m`（`{親システム, 源, 源ポート,
  先, 先ポート種別, 先ポート}` の表）として出力。`build_mils` はこのデータから配線します。

> **往復のルール**
> | GUI での変更 | `.m` への逆反映 | 反映スクリプト |
> |---|---|---|
> | Function の**コード** | ✅ | `export_blocks` |
> | **配線（結線）** | ✅ | `export_wiring` |
> | ブロックの追加・削除・位置・パラメータ・サブシステム構成 | ❌ | `build_mils.m` を手編集 |
>
> ブロック自体の追加・削除や位置は `build_mils.m`（設計図）で管理します。GUI で
> ブロックを増やした場合は、`build_mils.m` にブロック生成を追記し、`export_wiring` で
> 配線を、`export_blocks` でコードを書き戻してから再ビルドしてください。
>
> ワークフロー全体:
> ```
> .m --build_mils--> .slx --(GUIで編集)--> .slx --export_blocks/export_wiring--> .m --build_mils--> .slx
> ```

## 動作確認結果
- 速度指令 100 rad/s に追従（最大オーバーシュート約9%）
- 0.5s の負荷トルク 2 N·m を電流制御で除去（Te≈2 N·m, iq≈3.4 A で釣り合い）
- 結果図: `results/mils_result.png`

> ゲイン調整は `src/parameter.m` の `wc_i`（電流ループ帯域）, `wc_s`（速度ループ帯域）
> で行えます。

## インバータ故障シミュレーション

インバータ模擬は各脚を **上スイッチ Su・下スイッチ Sl** で個別にモデル化しており、
U相のアーム故障を注入できます。両スイッチ開放（フローティング）時は相電流の向きから
還流ダイオードの導通方向を判定して脚電圧を決定します。

`src/parameter.m` で設定します:

```matlab
fault.U_upper = 0;    % U相 上アーム  0:健全 1:オープン故障 2:ショート故障
fault.U_lower = 0;    % U相 下アーム  0:健全 1:オープン故障 2:ショート故障
fault.time    = 0.30; % 故障発生時刻 [s]
```

健全／上アームオープン／下アームオープンの比較は次で実行します:

```
matlab -batch "addpath('src'); run_fault_demo"
```

オープンスイッチ故障では、故障相電流が片方向に欠損して **トルク脈動・速度脈動**が
発生します（`results/mils_fault.png`）。ショート故障（mode=2）も同様に選択できます。

## 電流センサ誤差モデル

電流センサ模擬では、以下4つの誤差を `src/parameter.m` で設定できます（ADC相当の
離散サンプル周期 `Tc` で動作）。

```matlab
cs.gain     = 1.00;   % ゲイン誤差 (1.0=誤差なし、例 1.02 で +2%)
cs.offset   = 0.0;    % オフセット誤差 [A]
cs.noise    = 0.0;    % ホワイトノイズ 標準偏差 [A] (0=なし)
cs.adc_fs   = 50;     % AD変換 フルスケール ±[A]
cs.adc_bits = 12;     % AD変換 分解能 [bit] (0以下で量子化なし)
```

計測値は `imeas = gain*i + offset + ノイズ`、その後 AD分解能で量子化し
フルスケール `±adc_fs` で飽和します。理想／誤差ありの比較は次で実行します:

```
matlab -batch "addpath('src'); run_sensor_demo"
```

ゲイン・オフセット・ノイズ・量子化段差が計測電流に現れ、制御ループにも伝播する
様子が確認できます（`results/sensor_error.png`）。
