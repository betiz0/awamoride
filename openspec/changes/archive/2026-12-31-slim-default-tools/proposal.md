# Proposal

## Why

既定の会話が最初に送る固定文は 14,056 字あり、同じ条件の pi 1.12.0（system とツール定義で 5,300 字）の約 2.6 倍になる。その 48% はツール一覧で、使えないツールの説明や、互いに矛盾する `solve` の説明も含む。

最終的には、モデルの返答そのものを Almide のセルにする（REPL 化）方針である。その前に、いつも示すツールを pi と同じく少数に絞り、残りは利用者が選んで有効にする形へ変える。

## What Changes

- **BREAKING** 既定で示すツールを、ターミナルと `read`、`search`、`tree`、`edit`、`write` に絞る。`outline`、`map`、`look`、`solve`、`explore`、`web_search`、`web_fetch`、`remember`、`cell`、`reference` は、設定で有効にしたときだけ示し、実行する。
- 個人の設定ファイルに `tools` を加え、有効にするツールの名前を並べられるようにする。プロジェクトの設定ファイルの `tools` は、信頼済みでも使わない。
- `skill` はスキルがあるときだけ、`mcp_tools`、`mcp_describe`、`mcp_call` は MCP サーバーがあるときだけ示す。
- 示していないツールをモデルが呼んだときは、許可を求めずに断り、理由を伝える。
- 示していないツールを勧める文を、プロンプト、ツールの説明、ツールの結果、`@` で名指した画像の案内から除く。
- **BREAKING** プロジェクトと作業ディレクトリの `.env` にある `COMIDE_SETTINGS`、`XDG_CONFIG_HOME`、`HOME` を使わない。取得したリポジトリが、`.env` で自分の設定ファイルを個人の設定として読ませ、ツール、`allow` ルール、hooks を有効にできる穴を塞ぐ。会話と `comide errand` の両方に効く。
- **BREAKING** 同じ `.env` にある、動かすプログラムを指す変数（`COMIDE_RUNNER`、`COMIDE_GOLEMIDE` など）と、`bash` や `git` にファイルを読み込ませる変数（`BASH_ENV`、`LD_PRELOAD`、`GIT_*` など）を使わない。今は、`--read-only` で会話を始めただけで、プロジェクトの中のプログラムが確認なしに動く。
- `solve` の説明の矛盾と、見出しや箇条書きの前で改行が落ちている箇所を直す。
- 既定の固定文に、プロジェクトのパスを除いて 8,000 字の上限を設け、テストで守る。
- `--loop tools` にも同じツールの選び方を適用する。

JSON で返答する形式とその説明（`errand` と共有する土台）は変えない。`cell` の中から comide のツールを呼ぶことと、返答をセルにすることは、別の変更で扱う。

## Capabilities

### New Capabilities

- `tool-offering`: 会話のモデルにどのツールを示すか、利用者がどう増やすか、固定文の大きさをどこまでに抑えるかを定める。

### Modified Capabilities

- `model-selection`: `solve` を示す条件に、設定で有効にしていることを加える。

## Impact

- プロンプトとツールの定義: `src/penned.almd`、`src/agent.almd`、`src/tools.almd`、`src/turn.almd`、`src/toolkit.almd`（`Setup`）
- 設定の読み込み: `src/settings.almd`、`src/envfile.almd`、その呼び出し元の `src/agent.almd` と `src/errand.almd`
- テスト: 各モジュールの単体テスト、`ci/check.sh`、`ci/cells-check.sh`
- 文書: `README.md`、`README.ja.md`、`docs/cells.md`、`--help` の説明（`src/agent.almd` の `CHAT_USAGE`）
- 利用者への影響: 設定を加えるまで、Web 検索、記憶の追加、`solve` への委譲、画像の確認、`explore` は使えない。前に残した記憶は、これまでどおり読み込まれる。プロジェクトの `.env` で設定ファイルを指定していた場合は、環境変数か `~/.config/golemide/.env` に移す必要がある。
- プロジェクトの `.env` にあるこれらの変数は、ターミナルのコマンドにも渡らなくなる（例: `GIT_AUTHOR_NAME`、`NODE_OPTIONS`）。必要なら環境変数か `~/.config/golemide/.env` に移す。
- 計測: `bench/tb2` の `comide` は `solve` 用のモデルを渡すので、`bench/tb2/settings.json` で `solve` を有効にして続ける。`outline` や `map` などほかのツールは有効にしないので、この変更より前の結果とは条件が違う。
- 外部依存は増えない。`comide errand` と nautra の中で動く agent（`src/enclosed.almd`）のプロンプトは変わらない。
