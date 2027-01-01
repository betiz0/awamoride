# Tasks

対象の挙動は `specs/`、方式は `design.md` の Decisions を参照。

## 1. 変更前の記録

- [x] 1.1 変更前のコミットから作った `comide` を、リポジトリの外に残す。`--version` が動くことを確認する（5.2 の比較に使う）。

## 2. 設定

- [x] 2.1 `src/settings.almd` に `tools` を加え、個人のファイルと `COMIDE_SETTINGS` のファイルの和集合にする（Decision 5）。2 つのファイルの名前が重複なく合わさること、配列でない値と文字列でない要素が注記になり残りが使われることの単体テストを加え、`almide test` で通ることを確認する。
- [x] 2.2 プロジェクトのファイルの `tools` を、信頼の有無に関わらず捨てて注記を出す。信頼済み、未信頼、`tools` だけがある場合の単体テストを加え、`tools` だけでは信頼を求めないことも含めて `almide test` で確認する。
- [x] 2.3 `src/envfile.almd` で、root と作業ディレクトリの `.env` にある `COMIDE_SETTINGS` と `XDG_CONFIG_HOME` を受け取らず、断った名前を返す。`src/agent.almd` と `src/errand.almd` で名前だけを表示する（Decision 9）。`ci/check.sh` に、`.env` が `tools`、`allow`、hooks を持つファイルを指すケースを、両方の変数、会話と `errand` で加え、どれも使われないこと、同じ `.env` のほかの変数と、環境変数や個人の `golemide/.env` での指定は効くことを確認する。

## 3. 示すツールの決定

- [x] 3.1 `src/tools.almd` に既定の組、有効にできる組、対象があるときだけの組を置き、示すツールの名前と、有効だが動かせないツールの理由を決める純粋関数を加える（Decision 1・2・6）。設定なし、`cell` だけ、検索エンジンなし、`--confined`、スキルだけ、MCP だけ、知らない名前、`tools` に書かれた `read` と `skill`（知らない名前にしない）の単体テストと、`definitions_all` の全ツールがいずれか 1 つの組に入っていることのテストを加え、`almide test` で通ることを確認する。
- [x] 3.2 `definitions_without` を、示す名前を受け取る形に変え、`src/agent.almd`、`src/penned.almd`、`src/turn.almd` を同じ一覧に揃える。知らない名前は起動時に 1 回表示する。`ci/check.sh` に、設定なしの既定の方式と `--loop tools` で示されるツールがちょうど spec の組になるケースと、`map` と `web_fetch` だけが増えるケース、知らない名前が 1 回だけ表示されるケース、`--read-only` と `--plan` で `search` と `tree` が許可を求めずに結果を返すケースを加え、通ることを確認する。
- [x] 3.3 有効にしていない `solve` を `solve_reason` で表す。`cli`、`setup_of`、`setup_now`、`solve_ok_now` の判定を 1 つの関数に揃え、可否の表示を有効なときだけにする（Decision 3）。`ci/check.sh` の `solve_*` のケースで `solve` を有効にする設定を与えて既存の期待が通ることと、無効な会話で、最初の依頼、`/model`、`/resume` のどれでも可否の表示が出ず、`solve` を勧める文も出ないことを確認する。
- [x] 3.4 `turn.run_call` の入り口で、示していないツールを、理由を付けて許可の確認と hook より前に断る（Decision 4）。`ci/check.sh` に、`--yes` なしの会話で `remember` と `cell` を呼び、問いが出ず、hook も動かず、記憶のファイルが変わらず、断る返事が次の依頼に入るケースを加える。無効な `solve` への返事に 3 つの内容（Decision 4）が入るケースと、有効だが検索エンジンの無い `web_search` と、golemide が呼べないモデルでの `solve` が、問いを出さずに理由を返すケースも加え、両方の方式で通ることを確認する。
- [x] 3.5 `/status` に有効なツール、無効なツール、有効だが動かせないツールとその理由を出し、`explore` が無効なときは `/agents` にもそう出す。`ci/check.sh` で `map` だけを有効にした会話と、検索エンジンが無いまま `web_search` を有効にした会話の `/status` を確認する。

## 4. 文面

- [x] 4.1 `src/penned.almd` と `src/agent.almd` の本文から、示していないツールへの言及を外す。対象は使い分けの箇条書き、`permitted` の見るだけの会話での案内、`toolchains`、`--loop tools` の本文とする。設定なしの本文に、有効にできるツールの名前が使い方の案内として現れない単体テストを加え、`almide test` で通ることを確認する。
- [x] 4.2 `solve` と `write` の説明を直し、`write` の説明の置換を無くす。`web_search` と `web_fetch` が互いに触れる文を、両方を示すときだけ入れる（Decision 7）。`solve` を有効にした本文に「The default way to change code」が無く、`write` の説明が `solve` に触れないことと、`web_search` だけ、`web_fetch` だけ、両方の 3 通りの説明と `--loop tools` の本文を単体テストで確認する。
- [x] 4.3 `context_for` の画像の案内を、`look` が無効なときは見る手段が無いと伝える文にする。`look` が有効な場合と無効な場合を `ci/check.sh` で確認する。
- [x] 4.4 落ちている改行を補う（Decision 8）。すべてのツールを有効にした本文で、各ツールと各箇条書きが行の先頭から始まる単体テストを加え、`almide test` で通ることを確認する。
- [x] 4.5 設定なしの対話の固定文が、プロジェクトのパスを除いて 8,000 字以内である単体テストを `src/penned.almd` に加える。本文のほかの箇所に現れない文字列を root とし、それを取り除いた長さを、`someone` を真にして測る。長さの違う 2 つの root で結果が同じになることも確かめる。`almide test` で通ることを確認する。
- [x] 4.6 `README.md` と `README.ja.md` のツール、設定、Web 検索、記憶、`explore` の節と、`docs/cells.md` に、既定のツール、`tools` の書き方、全部を有効にする例を書く。設定の節に、プロジェクトの `.env` にある `COMIDE_SETTINGS` と `XDG_CONFIG_HOME` は使わないことと移し先を書く。`--help` の `solve` と `look` の説明に、`tools` で有効にしたときだけ使えることを加える。README の設定例をそのまま使い、有効にできるツールがどれも `/status` で無効とされないこと（環境に無いものは、理由付きで動かせないと出る）を確認する。

## 5. 全体の確認

- [x] 5.1 既定で無効になったツールを使う既存のケース（`ci/check.sh` の `remember`、`reference`、`look`、`ci/cells-check.sh`）に設定を与える。`almide check`、`almide test`、`ci/check.sh` がすべて通ることを確認する。
- [x] 5.2 利用者に費用の了解と `KEYS` を求めてから、1.1 の版と新しい版で `bench/convo/convo.py run` を同じモデルで実行し、`score` の結果を並べて示す。通った数、返答の回数、読めなかった返答、費用を利用者が見て、そのまま進める、既定の組を見直す、revert するのいずれかを決め、その決定を記録する。
- [x] 5.3 偽のモデルで変更後の最初のリクエストを採取し、変更前の 14,056 字との差を記録する。`openspec validate slim-default-tools --strict` が通ることを確認する。

## 6. 検証の指摘への対応

- [x] 6.1 `src/envfile.almd` で、プロジェクトの `.env` にある `HOME` と、Decision 11 の変数を断る。`ci/tools-check.sh` に、`HOME` の無い環境の会話と `errand`、root と違う作業ディレクトリの `.env`、プログラムを指す変数のケースを加え、環境変数では動き `.env` では動かないことを確認する。
- [x] 6.2 助手の会話に `explore` を示さない。単体テストと `ci/tools-check.sh` で確認する。
- [x] 6.3 `--help` のツール名が `CHOSEN` と同じである単体テストを加え、呼べない `solve` を断る文の区切りを直す。
- [x] 6.4 `bench/tb2` で `solve` を有効にする（Decision 12）。`ci/bench-check.sh` と、組み立てたコマンドが設定を渡すことを確認する。
- [x] 6.5 README と成果物を合わせ、`almide check`、`almide test`、`ci/check.sh` の全節、`openspec validate slim-default-tools --strict` が通ることを確認する。

## 記録

- 5.3（2026-12-31、偽のモデル、`-p`、設定とスキルの無い環境、同じマシンで採取）: 最初のリクエストの system は、変更前（`a98be49`）が 14,011 字、変更後が 7,735 字で、6,276 字の減少。design.md の 14,056 字に対しては 6,321 字の減少。変更前の値が 14,056 字と違うのは、プロジェクトのパスとディレクトリの内容が採取した環境で違うため。
- 5.2 の計測（2026-12-31、`longcat/LongCat-2.6-Flash-Preview`、既定の思考レベル、12 問を各 1 回、両版を同時に実行）:

  | | 変更前 `a98be49` | 変更後 |
  | --- | --- | --- |
  | 通った数 | 12/12 | 12/12 |
  | 返答の回数 | 86 | 100 |
  | 読めなかった返答 | 11 | 8 |
  | 入力トークン（うちキャッシュ） | 461.0k（338.8k） | 408.8k（316.9k） |
  | 出力トークン | 32.1k | 49.4k |
  | 費用 | 不明（モデルの定義に単価が無く、$0 と記録される） | 同左 |

  計測したマシンに `hew` が無く、`read` と `tree` は両版とも失敗し、モデルはターミナルで読んだ。読むツールが働く環境での比較にはなっていない。

  利用者の決定（2026-12-31）: 結果を見たうえで、このまま進める。
