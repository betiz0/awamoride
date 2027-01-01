## Deep Verification Report: unify-interactive-ui-rendering

- Verification target: c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f..c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f (uncommitted changes: yes)
- Test command: `almide check`、`almide test`、`sh ci/check.sh`（CIは指紋付きログを使用）
- strict validation: `openspec validate unify-interactive-ui-rendering --strict`（成功）
- Convention registry: None（no convention registry、基準からの変更なし）
- verify1 report: None
- Mode: reverification (previous report: `openspec/changes/unify-interactive-ui-rendering/d-verify2.md`)

### Verdict
FAIL + UNVERIFIED

前回のCRITICAL 3件のうち **C-2・C-6は解消、C-5は一部改善したが未解消**。通常の再描画と貼り付けの検査が空行も含めた行数を判定できず、メニューが操作ごとに1行下がる反例を受理する。製品の再描画で行の増加が再発したという判定ではない。前回未検証の入力画面PTYとモデル選択CIは同一ツリーの成功記録を確認した。CI内で実行ファイル不在のためスキップされたnautra区間だけは未検証。現時点ではアーカイブ不可。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功、終了コード0 |
| test | `almide check` 62ファイル、エラー0。`almide test` 成功241 / 失敗0（50ファイル、全てWASM）。ログ採用 `sh ci/check.sh` 成功1 / 失敗0、指紋 `9549b58a194fc621ba5c159b1f39d741dd48042c26f1989ff00e797f19c8654b`。スキップ区間はU-1 |
| convention check | skipped |
| unverified | 1件（U-1） |
| requirements | 意図どおり 6 / 6 |
| scenarios | 挙動確認 13 / 13、期待結果を十分に検査 7 / 13（下表） |
| out-of-spec changes | 挙動変更あり 0 / なし 0 |
| seams | 追加1（Decisionあり1 / なし0）、対価未実現0 |
| duplication | 新たな重複2群（基準比、W-3） |
| tasks | チェック済み9 / 9、完了条件充足8 / 9。3.2にC-5。3.3のコマンドと記録は確認済み、実行範囲はU-1参照 |
| findings | CRITICAL 1 / WARNING 4 / SPEC 0 / SUGGESTION 0 |

`spec-driven` の4成果物と未追跡の作業記録を確認。`origin/HEAD` は `origin/main`。`git merge-base HEAD main`、現在HEAD、前回HEADは上記の同一コミット。前回も未コミットのため当時の作業ツリーをHEADだけからは復元できない。`git diff c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f`、`git status --porcelain -uall` で全差分を確認し、前回の対象・指摘箇所を再検証範囲とした。`git diff --check HEAD` 成功。未変更部分は前回結論を引き継いだ。`openspec/` 内の記録は実装差分に含めなかった。

#### 前回指摘の再判定
| ID | 状態 | 今回の根拠 |
|---|---|---|
| C-2 | 解消 | `src/editor.almd:390–399,419–422,627–632` は単一行化した回答に先に幅を割り当て、残った幅に印・タイトル・区切りを収める。`src/asking.almd:43–50` の3回答とEscを35桁で表示式から再計算すると末尾は順に `Yes`、`Yes, and stop asking this session`、`No, and tell comide what to do ins…`、`declined` と区別できる。選択値は変えない。`src/editor_test.almd:414–428` と `ci/input-box.py:249–288,687` の長い質問の4終了経路を確認。 |
| C-5 | 未解消（一部改善） | `ci/input-box.py:120–159,291–310,365–443` はバナーを許容し、縮小時の保持行を分離。選択内容を11枚・2枚で照合し、貼り付けの3時点を順に比較、再生前の消去列も拒否する。正常系の成功はログで確認。残る原因は、行数比較の前に開始位置と途中の空行を失うこと。下記C-5に統合。 |
| C-6 | 解消 | `src/editor.almd:399,435–451,563–589` は質問の印と太字、選択行全体と非選択の番号、検索印と本文、無効印とラベル、注記を分けて装飾。`src/editor_test.almd:356–412` の色付きテストが成功。`ci/check.sh:1715–1723,1739–1742` の正規化を出力式にも適用し、`×  my_hyper/nope` と `Choose a model   declined` の双方に一致。既存の照合条件自体は未変更。 |
| W-2 | 未解消 | 通常Enter後の全行と履歴、80×4での履歴と下書きの往復を検査しない。 |
| W-3 | 未解消 | 保持行の処理は共通になったが、起動・フレーム再生と許可用応答の重複が残る。 |
| W-4 | 未解消 | `drive` の `entry` は全呼び出しで既定値のまま。 |
| W-5 | 未解消 | `Frame.listed` は候補の行数ではなく枠を含む総行数で決まる。 |
| 前回U-1 | 対象のCI実行記録を確認 | `suite-run.log:1,18–20` が指紋・コマンド・終了コードを満たす。前回未測の画面再現は実行済み。ログに明記されたスキップ分を今回のU-1に限定。 |

前回のSPEC残件は0件。既に解消していたC-1・C-3・C-4、W-1、S-1・S-2の結論も維持する。前回の修正対象外だったW-2〜W-5は、再検証の集計規則により未解消として計上した。

#### 実行記録の照合
`openspec/config.yaml:4–8` に従いstrict・check・testを直接実行。`ci/check.sh:78,651,1718–1723` はPython必須で、この実行環境では直接実行禁止。リポジトリ直下で指定のHEAD、対象 `tasks.md` を除いたバイナリ差分、除外後の未追跡ファイルを `sort -z` 順にした `sha256sum` 出力を連結し、SHA-256を算出した。Phase Aの差分確定後、判定直前、`openspec/changes/unify-interactive-ui-rendering/suite-run.log:1` の3値は全て `9549b58a194fc621ba5c159b1f39d741dd48042c26f1989ff00e797f19c8654b`。採用した同ログの行は次のとおり。

```text
18 Command: sh ci/check.sh
19 Exit code: 0
20 Result: all checks passed (the nautra section is skipped: no nautra on PATH or in NAUTRA; the individual PTY reproductions ran in this run: "ok: input box redraw", the /model, /thinking and permission screen replays, and the resize/paste cases)
```

`ci/check.sh:651,2201` は入力画面の再現が失敗すれば最終終了コードを非ゼロにする。`ci/input-box.py:680–687` は今回の8再現を実行する。ログの成功をこの範囲の実行証拠とし、記録にない個別成功数は推定しなかった。

#### シナリオ照合
番号は `specs/interactive-ui-rendering/spec.md` の順。挙動は製品コードの分岐、テストは期待結果を検査するかどうか。△は一部の検査が不足するもの。

| # | シナリオ | 挙動 | テスト | 根拠 |
|---|---|---|---|---|
| 1 | 5画面を開く | ○ | ○ | `src/editor.almd:128–178,266–278,409–412,618–621`、`ci/input-box.py:469–479,291–362`。共通の出力経路と初回の枠・タイトル・ガイドを確認。 |
| 2 | 5画面を閉じる | ○ | △ | `src/editor.almd:166–170,419–422,627–632` で行単位消去後に結果へ戻る。長い質問はC-2解消。通常決定後の残像はW-2。 |
| 3 | 長いガイド | ○ | ○ | `src/editor.almd:90–91,606`、`src/editor_test.almd:298–304,328–345`。ガイド本体は79桁で、旧字下げ込み81桁。35桁を含む幅制限と折り返し制御を検査。 |
| 4 | 縮小後の上下 | ○ | △ | `src/editor.almd:251–258,618–622` は縮小時に旧offsetを使わず次回は新Position。`ci/input-box.py:365–393` の2選択は正しいが空行の増加を検出しない（C-5）。 |
| 5 | 制御文字を含む貼り付け | ○ | △ | `src/term.almd:194–222`、`src/editor.almd:509–518,538–550,581–589`、`src/textbox.almd:99–105`。元の本文で絞り込み、表示だけ整形。`ci/input-box.py:396–443` の3時点の内容は一致するが、空行を含む描画行数はC-5。 |
| 6 | 80桁で10操作 | ○ | △ | `src/editor.almd:81–91,251–270,613–625` で同じ領域を置換。`ci/input-box.py:291–310` は11枚の選択順を検査するがC-5。 |
| 7 | 会話の上でEnter | ○ | △ | `src/editor.almd:548–556,627–632`、`src/agent.almd:995–1005`。通常決定後の会話と画面の比較はW-2。 |
| 8 | 縮小直後終了 | ○ | ○ | `src/editor.almd:627–631` は再計測後に消去して結果表示。`ci/input-box.py:183–194,211–222` がEsc時の保持行・結果・旧ガイド消去を検査。 |
| 9 | 1行で末尾 | ○ | ○ | `src/editor.almd:523–533,590–595`、`src/editor_test.almd:82–100,328–345` が選択と復元行を検査。 |
| 10 | 2行で0件 | ○ | ○ | `src/editor.almd:594–598`、`src/editor_test.almd:347–353` が該当なしと高さ上限を検査。 |
| 11 | 80×4で候補なし | ○ | △ | `src/editor.almd:61–76,156–165,316–318`、`src/editor_test.almd:269–270`。非表示は検査するがキー接続はW-2。 |
| 12 | モデルのキー | ○ | ○ | `src/editor_test.almd:34–71,82–100`、`src/agent.almd:974–981,999–1004`、`ci/check.sh:1725–1742`。Tab不変、Enterと保存、取消を区別。 |
| 13 | 入力欄のキー | ○ | ○ | `src/editor.almd:309–369`、`src/editor_test.almd:8–22,103–112,147–174` が補完、履歴、送信を検査。 |

タスク1.1〜1.3は共通出力・幅配分・寸法取得、2.1〜2.3はキー接続・結果行・縮小直後の終了、3.1は旧4関数の削除、3.3は検査実行とログを確認した。3.2はチェック済みだが、明示された物理行の増加を検出する比較が欠ける。実行環境を変えても同じ誤受理が起き、残確認の例外a・bを満たさない。`tasks.md:21–23` はチェックボックス外。基準との差分にテスト削除、skip追加、既存期待値の緩和なし。偽応答は描画対象を置き換えない。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | fork元の入力欄と選択画面の共通レンダラー | fork-source change | `src/editor.almd:90–91,266–278,409–412,618–621`、`src/editor_test.almd:289–447` | Decision 1: 共通の静的 `Frame` と動的レンダラー | None | None |

`import-comide` にあるエディタとそのテストを一体で集計。既存 `Frame`・`Position` を使い、3入口の消去・折り返し制御・復元を集約。Decision 2〜4どおり各描画で同じ寸法を共有し、終了時は読取後に別途再計測する。`term.dimensions` が非正の寸法を補い、制御文字を表示前に無害化し、折り返し抑制と解除は同じ出力内で行う。キー読取は同期的で、永続化・外部依存・公開抽象型・新しい登録口・依存方向の追加なし。Decision 5の純粋キー処理に差分なし。専用重複検査は見当たらず、追加関数と主要識別子を既存コードと照合。`ui.result_line` はツール成否表示で別の役割。PTY関連の重複はW-3。

### Findings

#### CRITICAL
- **[C-5] 保持行の後ろの空行を全て除くため、再描画のたびに行が増えても検査を通る（未解消）**
  - Location: `ci/input-box.py:138–159,295–310,375–393,403–443`、`openspec/changes/unify-interactive-ui-rendering/tasks.md:18`
  - Evidence: `current_screen` は末尾の未使用領域だけでなく、保持行直後と画面内の空行も `if line.strip()` で除去する。303・387・411行の比較も両辺で同じ空行を除くため、開始位置や行間を検証できない。TypeScriptで同じ比較式に、保持15行の後ろに空行を0〜10行入れ、5候補の選択を指定順に変えた全11枚を与えた。タイトル位置が添字15→25、履歴が0→9行でも全11枚が一致した。貼り付け直後の4行も検索と該当なしの間に空行を挟んだ5行と区別できなかった。これは検査式の反例であり、実PTYの不具合を観測したものではない。前回のバナー誤拒否、終了後の二重計数、別時点の部分一致は解消している。
  - Unmet condition: タスク3.2の「行が増えない」「描画行数が変わらない」は、保持行を除いた同じ論理位置から所定の行が連続することを判定できなければならない。
  - Fix target: Implementation
  - Recommendation: 非空行の抽出を、保持行末を起点に末尾の未使用行だけを除く比較に置き換える。保持行の完全一致、縮小前から残る上側の行、結果と次入力の区別、選択順、生の消去列検査は維持する。通常11枚、縮小後2枚、貼り付け直後・削除後・下移動後について、正しい画面は受理し、先頭または途中に空行を追加した画面は拒否する回帰検査を同じ比較に通す（rule 2）。

#### WARNING
- **[W-2] 通常Enter後の残像と候補非表示時の履歴往復を検査していない**
  - Location: `ci/input-box.py:291–310,494–498`、`ci/check.sh:1725–1729`
  - Evidence: 通常のモデル操作はEscで終わり、EnterのCIはモデル名と状態の照合だけ。80×4は上移動後の `fix it` を照合せず下移動も送らない。
  - Fix target: Implementation
  - Recommendation: 既存の画面再現で通常Enter後の会話順・残存行と、80×4で上移動後の履歴・下移動後の下書きを照合する（rule 2）。

- **[W-3] PTYの起動・再生と許可用応答の重複が残る**
  - Location: `ci/input-box.py:99–110,162–180,197–208,225–239,334–348,371–383,446–455`
  - Evidence: `capture` と `drive` が環境と起動を別々に定義する。通常・縮小時でフレーム境界の処理を重ね、許可用の同じ2応答も2か所で作る。保持行の共通化ではこれらは解消していない。
  - Fix target: Implementation
  - Recommendation: 既存の起動とフレーム再生に共通部分を寄せ、許可用の2応答を同じ定義から使う（rule 4）。

- **[W-4] `drive` の履歴指定が未使用**
  - Location: `ci/input-box.py:162–168,214,237,274,294,316,346,368,400`
  - Evidence: 全呼び出しで `entry` が既定の空タプルのため、履歴ファイル作成分岐を通らない。
  - Fix target: Implementation
  - Recommendation: `drive` の `entry` と専用分岐を削除する（rule 4）。

- **[W-5] 折り返した本文を表示中のスラッシュ候補と誤認する境界が残る**
  - Location: `src/editor.almd:61–76,156–165,339–344`、`src/textbox.almd:130–136`、`src/agent.almd:105–106`
  - Evidence: 8桁×5行で `/m` は本文幅2を使い切りカーソル用の2行目を作る。枠2・本文2・状態1で候補0でも総行数が4を超え、上下キーが候補処理に渡る。明示された80×4では発生しない。基準からの既存判定だが、`openspec/specs/terminal-input-box/spec.md:202` と今回のdeltaの文は同一ではなく、前回と同じく除外条件には該当しない。
  - Fix target: Implementation
  - Recommendation: `Frame.listed` を実際に追加した候補行の有無で決め、純粋キー関数は変更しない（rule 2）。

#### SPEC
なし。

#### SUGGESTION
なし。

### Findings Not Counted
なし（0件）。

### Unverified Items
- **[U-1] `sh ci/check.sh` のnautra区間（`--confined` のPTYを含む）**
  - Reason: `suite-run.log:18–20` はコマンド全体の終了コード0と同時に、nautra不在によるスキップを明記する。`ci/check.sh:2068–2074,2121–2125,2159–2168,2198–2201` は実行ファイルがないとこの区間を通らず成功できる。今回も `command -v nautra` と `printenv NAUTRA` はともに終了コード1。ログ22行の総括だけで未実行区間を成功とはしなかった。通常の `input box redraw` とは別の検査である。
  - Needs: Pythonを実行でき、nautraをPATHまたは `NAUTRA` で指定できる環境で、修正後の同一ツリーの `sh ci/check.sh` を実行し、当該区間の実行結果を指紋付き `suite-run.log` に記録する。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準とした。`src/editor.almd` の5画面の共通出力、寸法追従、行単位消去、結果行、旧経路削除はDecision 1〜4、キーの維持はDecision 5に対応。`src/editor_test.almd` の寸法・強調・終了値の検査はタスク1.1〜2.3、`ci/input-box.py` の再現は2.3・3.2に対応する。今回、対応先のない製品挙動変更は確認しなかった。

### Comparison with verify1
今回引き渡されたのは前回の深い検証 `d-verify2.md` のみ。通常のverify1との比較は省略した。

### Failure Patterns
終了時の結果表示だけ整形を通らない | review, apply | 結果の幅を先に確保し長い質問でも各回答と取消しが区別できることを確認する。 | C-2
キー送信を再描画結果の確認と取り違える | propose, review, apply | 保持行末を基準に空行を含む画面の位置と行数を操作ごとに比較する。 | C-5
幅調整で既存の強調を落とす | review, apply | 幅配分後も元の装飾単位を保ち色付き出力を既存の正規化と期待値で照合する。 | C-6

### Next Steps
- FAIL: C-5だけをapplyで修正し、この報告を指定して再検証する。
- UNVERIFIED: U-1の実行環境で修正後のCIを確認し、指紋付きログを添えて再検証する。現時点ではアーカイブしない。

### Fix Instructions
~~~text
/skill:openspec-apply-change unify-interactive-ui-rendering
深い検証のうち以下だけを修正する。以下に記載していない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-5] ci/input-box.py:138–159,295–310,375–393,403–443: 非空行への変換が描画の開始位置と行間を失わせ、空行が操作ごとに増えても一致する。保持行の直後から末尾の未使用行だけを除き、先頭・途中の空行を残した連続行を比較する。元の保持行との完全一致、バナーと縮小時の上側既存行の許容、終了と操作中の区別、選択順と生の消去列の検査を維持する。通常の初回＋10操作、縮小後の2操作、貼り付け直後・削除後・下移動後を回帰対象とし、同じ比較で正常な画面を受理し、保持行直後または画面途中に余分な空行が入った画面を拒否することを検査する。修正前は異常画面を受理して失敗し、修正後は通ること（rule 2）。

## Not Fixing
- Next candidates: W-2, W-3, W-4, W-5

## When done
- openspec validate unify-interactive-ui-rendering --strict、almide check、almide test、sh ci/check.sh を実行し、項目ごとの変更ファイルと結果を報告する。
- U-1を含む全体CIは他の変更を終えた後、Pythonとnautraを使える環境で実行する。実行前後にリポジトリ直下で次の指紋を計算する。以下の計算に含まれる読み取りだけを末尾のgit禁止の例外とする。
change=unify-interactive-ui-rendering; { git rev-parse HEAD; git diff HEAD --binary -- ":(exclude)openspec/changes/$change/tasks.md"; git ls-files -z --others --exclude-standard | grep -zv -e 'suite-run\.log$' -e '/verify[0-9]*\.md$' -e '/d-verify[0-9]*\.md$' | grep -zvxF "openspec/changes/$change/tasks.md" | sort -z | xargs -0 -r sha256sum; } | sha256sum
- 前後の指紋が一致した場合だけ openspec/changes/unify-interactive-ui-rendering/suite-run.log の先頭行に指紋、後続行に実行コマンド、終了コード、入力画面PTYとnautra区間の実行結果を記録する。
- 上記の例外以外のgit操作、openspec archive、openspec sync は行わない。
~~~