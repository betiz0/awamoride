## Deep Verification Report: unify-interactive-ui-rendering

- Verification target: c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f..c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f (uncommitted changes: yes)
- Test command: `almide check`、`almide test`、`ci/check.sh`（全体CIはU-1）
- strict validation: `openspec validate unify-interactive-ui-rendering --strict`（成功）
- Convention registry: None（no convention registry、基準からの変更なし）
- verify1 report: None（今回の引き渡しなし）
- Mode: reverification (previous report: `openspec/changes/unify-interactive-ui-rendering/d-verify1.md`)

### Verdict
FAIL + UNVERIFIED

前回のCRITICAL 5件のうち3件を解消。結果の1行化で長い質問の回答が消える問題と、画面再現の判定に問題が残る。さらに今回の表示変更は既存のモデル選択CIの2つの照合条件を満たさない。これはコードと期待値の比較による指摘で、全体CIを実行して失敗を観測したものではない。アーカイブ不可。

### Totals
| Viewpoint | Result |
|---|---|
| strict validation | 成功、終了コード0 |
| test | `almide check` 62ファイル、エラー0。`almide test` 成功237 / 失敗0（50ファイル、全てWASM）。`ci/check.sh` はU-1 |
| convention check | skipped |
| unverified | 1件（U-1） |
| requirements | 意図どおり 5 / 6（第4要件の結果表示にC-2） |
| scenarios | 挙動確認 12 / 13、実質的なテスト 6 / 13。実行可否は別集計 |
| out-of-spec changes | 挙動変更あり 1 / なし 0（C-6） |
| seams | 追加1（Decisionあり1 / なし0）、対価未実現0 |
| duplication | 新たな重複2群（W-3。前回C-1・C-4の重複は解消） |
| tasks | チェック済み9 / 9、未チェック0。2.3・3.2に不備、3.3の全体CI未検証 |
| findings | CRITICAL 3 / WARNING 4 / SPEC 0（decided 0、needs user decision 0）/ SUGGESTION 0 |

`spec-driven` の4成果物は完備。`main` とのmerge-base、HEAD、前回HEADは同一。前回も未コミットのため当時の作業ツリーとの厳密な差分は復元できない。`git diff c9b2e87d607df07010d235e1232d098db11f47964e4ae59596bf7f85a225df3f` と未追跡一覧を確認した。実装差分は `src/editor.almd`、`src/editor_test.almd`、`ci/input-box.py` の3ファイル。変更内の未追跡の計画・作業記録は実装差分に含めず、前回報告の対象・指摘箇所を再検証範囲とした。範囲外の未変更部分は前回の結論を引き継いだ。新規C-6は前回C-2・C-3の出力箇所であり、仕様外の挙動変更にも該当する。`git diff --check` 成功。

#### 前回指摘の再判定
| ID | 状態 | 今回の根拠 |
|---|---|---|
| C-1 | 解消 | `src/editor.almd:501–511,575–582` で `visible` 先頭の絞り込み後添字を使用。高さ3、選択29なら先頭29、復元行2となる。`src/editor_test.almd:333–344` は高さ3を含め16・35・80・120桁で復元行の `model-29` を検査する。 |
| C-2 | 未解消（一部改善） | `src/editor.almd:388–389,408–410,602–606` の両経路で改行・制御文字の無害化と幅制限は解消。質問だけで幅を使い切る場合、結果が識別できない。 |
| C-3 | 解消 | `src/editor.almd:546–556` は装飾前にラベル・間隔・注記の幅を配分し、選択ラベルをシアン、注記を淡色にする。別の装飾変更はC-6。 |
| C-4 | 解消 | `src/editor.almd:422–450,543–552,569–582` は番号込みの同一 `menu_row`、残り0桁では空文字、該当なしも幅制限。`src/editor_test.almd:306–354` で8・16桁を含む行幅を検査。空結果のテスト自体は35桁のみだが、旧17桁の固定文字列は消えた。 |
| C-5 | 悪化（一部改善） | `ci/input-box.py:113–137,222–232,273–314` に複数候補・回数・選択の照合が入ったが、正しい出力も拒否する。貼り付け時の行数の判定も欠落。 |
| W-1 | 解消 | `design.md:39–63` と `tasks.md:7` が既存 `frame`、各入口での寸法取得、`redraw_frame` の引数・返り値に一致。 |
| W-2 | 未解消 | `ci/input-box.py:222–232,365–369` は通常Enter後の画面、80×4での履歴と下書き復帰を比較しない。 |
| W-3 | 未解消 | `ci/input-box.py:99–110,140–183,199–219,249–295` に起動・再生と許可用応答の重複が残る。 |
| W-4 | 未解消 | `ci/input-box.py:140–146` の `entry` に値を渡す `drive` 呼び出しなし。 |
| W-5 | 未解消 | `src/editor.almd:61–76,156–165` の `listed` は引き続き総行数で決まる。 |
| S-1 | 解消 | `specs/interactive-ui-rendering/spec.md:21,53,64` が通常終了から縮小例外を参照し、継続時だけの再描画、終了時の結果・次入力、上の既存行と複製禁止を区別。既存縮小規則は `openspec/specs/terminal-input-box/spec.md:25` と `src/editor.almd:251–258` に対応する。 |
| S-2 | 解消 | `specs/interactive-ui-rendering/spec.md:40,92` が整形前の検索、先頭復帰、絞り込み後の移動、Enterで保存済み既定を変えないことを明記。`openspec/specs/model-selection/spec.md:189–209` と整合。 |

上表の計画ファイルは `openspec/changes/unify-interactive-ui-rendering/` 起点。前回の修正指示で対象外だったW-2〜W-5も、再検証の集計規則に従い残件として数えた。

#### シナリオ照合
番号はdeltaの出現順。○は条件から期待結果までの確認、△は不足または反例。テスト欄は検査内容の評価で、未実行のPTYの成功を意味しない。

| # | シナリオ | 挙動 | テスト | 根拠 |
|---|---|---|---|---|
| 1 | 5画面を開く | ○ | △ | `src/editor.almd:128–178,266–278,397–401,592–596` の3入口に集約。全画面のうちモデル用の判定が起動バナーを残像と誤認する。 |
| 2 | 5画面を閉じる | △ | △ | `src/editor.almd:166–170,408–410,602–606` で消去。長い許可質問で選択結果が残らない（C-2）。W-2も参照。 |
| 3 | 80桁超のガイド | ○ | ○ | `src/editor.almd:90–91,581` で折り返し抑制と幅制限。現ガイド本文は79桁で、旧字下げ込み81桁と異なる。`src/editor_test.almd:298–304,333–343` で折り返し制御と35・80桁を含む各行の上限を検査。 |
| 4 | 縮小後の上下 | ○ | △ | `src/editor.almd:251–258,593–596` は縮小後に旧offsetを使わず、次回は新Positionを使う。終了後まで数えるC-5。 |
| 5 | 貼り付け | ○ | △ | `src/term.almd:194–222` → `src/editor.almd:487–496,516–526,560–564`。検索値は表示整形しない。`src/textbox.almd:99–105` で表示だけ空白化。C-5。 |
| 6 | 80桁で10操作 | ○ | △ | `src/editor.almd:81–91,251–270,592–599` で前の範囲を置換。`ci/input-box.py:124,228–232` は11画面を要求するがC-5。 |
| 7 | 会話の上でEnter | ○ | △ | `src/editor.almd:527–532,602–607` が行単位消去後に安全なラベルを表示。`src/agent.almd:995–1005` で選択値を適用。画面・履歴の比較はW-2。 |
| 8 | 縮小直後終了 | ○ | ○ | `src/editor.almd:602–606` でキー読取後に再計測し再描画しない。`ci/input-box.py:186–196` はEsc時の会話順・結果・ガイド消去を検査。 |
| 9 | 1行で末尾 | ○ | ○ | `src/editor.almd:501–511,565–570` と `src/editor_test.almd:82–100,328–345` が末尾の選択行を確認。 |
| 10 | 2行で0件 | ○ | ○ | `src/editor.almd:569–573`、`src/editor_test.almd:347–353` が該当なしと高さ上限を検査。 |
| 11 | 80×4で候補なし | ○ | △ | `src/editor.almd:61–76,156–165,317–318` と `src/editor_test.almd:269–270` で非表示。キー接続はW-2。 |
| 12 | モデルのキー | ○ | ○ | `src/editor_test.almd:34–71,82–100` でTab不変、取消、Enterと保存を区別。`src/agent.almd:974–981,999–1004` は保存時のみ既定を書き込む。CI表示比較は別途C-6。 |
| 13 | 入力欄のキー | ○ | ○ | `src/editor.almd:309–369`、`src/editor_test.almd:8–22,103–112,147–174` で補完・履歴・送信を検査。 |

タスク1.1〜1.3、2.1〜2.2、3.1は共通出力・寸法・表示範囲・キー処理・旧関数削除を確認。2.3はC-2、3.2はC-5。いずれも実行環境だけを変えても不備が残り、残確認の例外a・bに該当しない。3.3の全体CI再実行はU-1に計上し、成功とはしない。`tasks.md:21–23` はチェックボックス外。base比較でテスト削除、skip、既存期待値の緩和なし。モデル応答の代役は描画対象を置換しない。各再描画は入力読取と同期し、消去・出力は同一寸法、折り返し解除は同一出力内。終了の計測は別操作。キー関数、外部依存、永続化、会話・待機処理には差分なし。

### Seams
| # | Seam | Kind | Location | Matching Decision | Related convention ID | Finding |
|---|---|---|---|---|---|---|
| N-1 | fork元の入力欄と選択画面の共通レンダラー | fork-source change | `src/editor.almd:90–91,266–278,397–401,592–596`、`src/editor_test.almd:289–372` | Decision 1: 共通の静的 `Frame` と動的レンダラー（Decision 2〜4で寸法・組み立て・終了を規定） | None | None |

`import-comide` にあるエディタとテストを一体で集計。`Frame`、`Position` を再利用し、3入口の消去・折り返し制御・復元を集約した。新規の公開抽象型・依存方向・外部依存・登録口なし。専用重複検査は見当たらず、追加関数と主要識別子で既存処理を照合。`ui.result_line` はツールの成否表示で、選択結果とは別の役割。画面再現の重複はW-3。

### Findings

#### CRITICAL
- **[C-2] 長い許可質問では結果部分が丸ごと省略される（前回から未解消）**
  - Location: `src/editor.almd:388–389,408–410,602–606`、`src/ui.almd:64–73`、`src/turn.almd:381–383`、`src/asking.almd:43–50`
  - Evidence: `result_line` は質問の後ろに回答を足して全体の先頭だけを残す。35桁で `Run this command to check the change?` を開くと、Yes、継続許可、拒否、Escのどれでも `  ⎿ Run this command to check the …` になる。`wipe` 後なので選択行もない。改行・ESCの除去と1行化は正しく、問題は出力のどこにも回答が残らない点。タスク2.3と前回の「結果を識別できる1行」を満たさない。
  - Unmet condition: 質問が長くても、終了行から実際の選択・取消しを識別できなければならない。
  - Fix target: Implementation
  - Recommendation: `result_line` で単一行化した結果の表示幅を先に確保し、残りに接頭辞・質問・区切りを収める。結果自体が長いときだけ結果も切り詰め、選択値は変更しない（rule 2）。

- **[C-5] 画面再現が正常なバナー・縮小後の残存行を拒否し、貼り付け直後の行数も照合しない（前回より悪化）**
  - Location: `ci/input-box.py:94–96,120–137,172–183,222–232,273–314,551–557`、`src/agent.almd:513–524`、`src/ui.almd:82–91`、`src/editor.almd:251–258,578–582`、`openspec/changes/unify-interactive-ui-rendering/tasks.md:18`
  - Evidence: `drive` はモード列だけを除いて起動バナーも渡す。`Screen` は画面外の上端も履歴に保持する。バナーの先頭は `╭` なので、`assert_menu` の全履歴・全画面に `╭` が一つもないという条件は初回から偽になる。さらに縮小前の選択行は添字2で、縮小すると旧タイトル・検索行はカーソルより上に残る。Esc後の次入力にも旧タイトルがあり、291行の条件は操作中2枚だけでなく終了後も拾う。該当する行列に同じ述語をTypeScriptで適用して、バナー判定が偽、縮小後の抽出が3枚になることを確認した（PTY実行ではない）。貼り付けも `any` で別々の時点の部分文字列を探すため、直後に余分な行が増えたり選択順が逆でも区別できない。313行は生出力ではなく再生後の行を調べている。`Screen.feed` 自体は未対応の `ESC[2J` を拒否するが、それは検索本文・表示行数の確認にはならない。
  - Unmet condition: タスク3.2の再現は、許された既存行と現在の描画領域を分け、正常な出力を受理した上で、各操作の欠落・残像・貼り付け後の誤選択を検出できなければならない。
  - Fix target: Implementation
  - Recommendation: 起動時から保持すべき行と縮小時にカーソルより上に残った行を固定して比較し、その後ろの現画面だけで初回＋10操作・縮小後2操作・終了を判別する。貼り付け直後、削除後、下移動後の検索表示・候補全行・選択を順に比較し、再生前の `data` でも貼り付けた消去列の非出力を検査する（rule 2）。

- **[C-6] 幅制限に不要な装飾の変更が既存の `/model` 回帰検査と衝突する**
  - Location: `src/editor.almd:388–389,424–429,436–437,543–556,561–564`、基準 `src/editor.almd:404,414–421,510–519,542–545`、`ci/check.sh:1715–1723,1739–1742`、`src/ui.almd:23–27`
  - Evidence: 幅に余裕のある色付き端末でも、無効印とラベルを別々に淡色化せず `×my_hyper/nope` を一括装飾し、結果の太字タイトルと淡色の回答を一括で淡色化する。`pdrive` はANSI列ごとに空白1個へ置き換える。出力式と同じ色列にこの正規化を適用すると、基準では `×  my_hyper/nope` と `Choose a model   declined` がともに一致し、現在は `×my_hyper/nope` と `Choose a model declined` でともに不一致。`has` は不一致を失敗に数える。メニューの質問・未選択本文、検索欄の印と本文の強調も基準と異なる。Decision 3は装飾を幅計算後に移すもので、強調の変更を求めていない。前回C-3の選択色・注記の回復とは別の仕様外の挙動変更である。
  - Unmet condition: 幅調整が不要な表示部分では、幅計算を装飾前に行いつつ、従来の強調と表示区分を維持しなければならない。
  - Fix target: Implementation
  - Recommendation: 幅制限後の文字列に、基準と同じ単位で装飾を戻す。無効印とラベルは別々の淡色、結果は接頭辞の淡色・太字タイトル・素の区切り・淡色の回答に分け、質問・未選択肢・検索欄も元の強調範囲に戻す。既存の `ci/check.sh` の期待値は緩めない（rule 1）。

#### WARNING
- **[W-2] 通常決定後の残像と候補非表示時の履歴移動の検査不足**
  - Location: `ci/input-box.py:222–232,365–369`、`ci/check.sh:1725–1729`
  - Evidence: モデル選択はEsc終了で、通常Enter後の全行・履歴を比較しない。80×4は上移動後の `fix it` を確認せず下キーも送らない。
  - Fix target: Implementation
  - Recommendation: 既存の再現でEnter決定後の会話順と残存行、80×4で上移動後の履歴と下移動後の下書きを照合する（rule 2）。

- **[W-3] PTY起動・再生と許可用応答の重複が残る**
  - Location: `ci/input-box.py:99–110,140–183,199–219,249–295,317–326`
  - Evidence: `capture` と `drive` が環境と起動を、通常と縮小がフレーム境界処理を別々に定義する。許可用2応答も2か所にある。片側だけの修正で再生対象や応答が異なる余地がある。現在の誤判定はC-5に集約した。
  - Fix target: Implementation
  - Recommendation: 既存の起動・再生手順に共通部分を寄せ、許可用応答は同じ定義を参照する（rule 4）。

- **[W-4] `drive` の履歴指定が未使用**
  - Location: `ci/input-box.py:140–146,189,211,225,238,261,276,302`
  - Evidence: 全呼び出しで `entry` は既定の空タプルであり、履歴ファイル作成分岐を使っていない。
  - Fix target: Implementation
  - Recommendation: `drive` の `entry` と専用分岐を削除する（rule 4）。

- **[W-5] 折り返した本文を表示中のスラッシュ候補と判定する境界が残る**
  - Location: `src/editor.almd:61–76,156–165,339–344`、`src/textbox.almd:130–136`、`src/agent.almd:105–106`
  - Evidence: 8桁×5行の `/m` は本文幅2でカーソル用に2行目を作る。枠2・本文2・状態1で候補0だが総行数が4を超え、上下が候補へ渡る。明示の80×4では起きない。前回同様、baseからの既存判定で今回のキー変更ではないが、同文の主仕様があるという除外条件は満たさない。
  - Fix target: Implementation
  - Recommendation: `Frame.listed` を実際に追加した候補行の有無から決め、純粋キー関数は変えない（rule 2）。

#### SPEC
なし。前回の2件は解消。

#### SUGGESTION
なし。

### Findings Not Counted
なし（0件）。

### Unverified Items
- **[U-1] `ci/check.sh` 全体（`ci/input-box.py` のPTY再現、モデル選択・完了・待機の回帰を含む）**
  - Reason: `ci/check.sh:78,651,1718–1723` などがPythonを必ず実行する。この環境では対象プロジェクトを含めPython実行禁止のため起動不可。`suite-run.log` はなく、前回報告や作業記録も代用していない。Phase A直後と判定直前の指紋はともに `93cdc9c723039c35db71a0e47a8dc87502250e679872fdd3b4599ffd44183504`。
  - Needs: Python実行可能な環境で修正後の同一ツリーの `ci/check.sh` を実行し、再計算した指紋を先頭行、コマンドと終了コードを後続行に記した `openspec/changes/unify-interactive-ui-rendering/suite-run.log`。

### Intent Comparison
no intent.md。`proposal.md` の Why / What Changes を基準とした。5画面の共通出力、寸法追従、行単位消去、結果行、旧経路削除はDecision 1〜4、純粋キー処理の維持はDecision 5、画面再現はタスク2.3・3.2に対応する。表示の強調範囲を変える差分はC-6に計上した。

### Comparison with verify1
今回の入力で指定されたのは前回の深い検証 `d-verify1.md` のみ。通常のverify1との比較は省略した。

### Failure Patterns
表示範囲とカーソル復元位置を別々に計算する | review, apply | 実際に切り出した範囲の先頭を復元位置の計算にも使い最小高さで選択行の内容まで照合する。 | C-1
終了時の結果表示だけ整形を通らない | review, apply | 消去後に残す行も単一行化し質問が長くても回答を識別できる幅を先に残す。 | C-2
幅調整で既存の強調を落とす | review, apply | 装飾前に表示幅を配分し色付きの選択ラベルと注記を変更前と比較する。 | C-3
固定部分を表示幅に含めない | review, apply | 接頭辞と可変桁の番号を含む行全体を現在幅に収め残り幅ゼロで文字を追加しない。 | C-4
キー送信を再描画結果の確認と取り違える | propose, review, apply | 識別可能な複数候補を使い操作ごとの画面数と選択行と保持すべき履歴を比較する。 | C-5

### Next Steps
- FAIL: 以下の3件だけをapplyで修正し、この報告を前回レポートとして再検証する。
- UNVERIFIED: 修正後の全体CIを実行可能な環境で確認し、指紋付き `suite-run.log` を対象変更に置いて再検証する。現時点ではアーカイブしない。

### Fix Instructions
~~~text
/skill:openspec-apply-change unify-interactive-ui-rendering
深い検証のうち以下だけを修正する。記載していない修正・リファクタリング・テスト追加は行わない。intent.md は変更しない。

## Fix implementation
- [C-2] src/editor.almd:388–389,408–410,602–606: 長い質問で回答が消える。単一行化した選択結果・取消しの幅を先に確保し、残りに接頭辞・質問・区切りを収める。結果自体が長いときだけ結果も切り詰め、選択値は変えない（rule 2）。
- [C-5] ci/input-box.py:94–96,120–137,222–232,273–314: バナーと縮小時にカーソルより上に残る既存行を保持対象として固定・比較し、その後ろの現画面だけで初回＋10操作、縮小後2操作、終了を区別する。貼り付け直後・削除後・下移動後の検索表示、候補全行、選択を順に比較し、再生前のdataでも貼り付けた消去列がないことを確認する（rule 2）。
- [C-6] src/editor.almd:388–389,424–429,436–437,543–556,561–564: 幅制限した後に従来の単位で装飾を戻す。無効印とラベルは別々の淡色、結果は淡色の接頭辞・太字タイトル・素の区切り・淡色の回答に分け、質問・未選択肢・検索欄も元の強調範囲に戻す。ci/check.sh:1740,1742 の期待値は緩めない（rule 1）。

## Not Fixing
- Next candidates: W-2, W-3, W-4, W-5

## When done
- openspec validate unify-interactive-ui-rendering --strict、almide check、almide test、ci/check.sh を実行し、各項目の変更ファイルと結果を報告する。Python禁止環境では全体CIを実行せず、実行可能な環境の指紋付きsuite-run.logで補う。
- git操作、openspec archive、openspec sync は行わない。
~~~