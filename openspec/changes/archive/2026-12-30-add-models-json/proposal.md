# Proposal

## Why

Awamoride で接続先を足すには `NAME_BASE_URL` と `NAME_API_KEY` を環境変数で渡すしかなく、
サンプリング設定や思考レベルの対応はモデルごとに書けない。`/model` も名前を打って切り替えるだけで、
選べるモデルの一覧も既定の保存も無い。pi と同じ形式の `models.json` を読めるようにし、pi で使って
いるモデル定義と選び方をそのまま使えるようにする。

## What Changes

- `~/.awamoride/agent/models.json` を pi の `models.json` と同じ形式で読む。プロジェクトの中の同名
  ファイルは読まない（`apiKey` に任意のコマンドを書けるため）。
- `models.json` のモデルを `プロバイダ/モデル` の名前で `--model` と `/model` から使えるようにする。
  `api` が `openai-completions` のものと `openai-responses` のものを同列に扱う。
- `/model` を、絞り込みと既定の保存ができる一覧にする。
- `/thinking` を加え、思考レベルを会話の途中で変えられるようにする。
- `--list-models` を加える。
- 既定のモデルと思考レベルを `~/.awamoride/agent/settings.json` に、pi と同じキー名で保存する。
- `/resume` と `--continue` / `--resume` で、その会話のモデルと思考レベルも戻す。**BREAKING**: 今は
  起動時のモデル（`--model`、無ければ `cf:glm-5.3`）で続く。`--model` を付ければ今までどおり
  そのモデルで続く。
- `solve` は、golemide が呼べないモデルでは出さず、会話のモデルが直接編集する。
  `COMIDE_SOLVE_MODEL` があれば、そのモデルで `solve` を実行する。
- `solve` と `explore` の既定のモデルが、`/model` での切り替えに追従するようにする（今は起動時の
  モデルのまま変わらない）。
- `cf:glm-5.3` などの今のモデル名と環境変数は、そのまま使える。

対象外（この change では行わない）:

- pi の内蔵カタログ、`/login`、サブスクリプションでの認証（`openai-codex`、`xai` など）
- `openai-completions` と `openai-responses` 以外の `api`
- モデルを定義しない上書き（`baseUrl` だけの内蔵プロバイダの変更、`modelOverrides` など）
- `/scoped-models`、Ctrl+P での巡回、`enabledModels`
- `cost` による費用の計算
- nautra の中で動く `src/enclosed.almd` での `models.json` の利用

## Capabilities

### New Capabilities

- `model-selection`: `models.json` によるモデルの定義、モデルと思考レベルの選択・保存・復元、定義した
  設定のリクエストへの反映、認証情報の扱い、`solve` を使えるモデルの条件。

### Modified Capabilities

なし。

## Impact

- コード（新規）: `models.json` と `settings.json` の読み取りと解決、Responses API の変換、定義した
  モデルへの送信。
- コード（改修）: `src/model.almd`、`src/talk.almd`、`src/agent.almd`、`src/errand.almd`、
  `src/editor.almd`、`src/sessions.almd`、`src/handover.almd`、`src/solving.almd`、`src/tools.almd`、
  `src/penned.almd`、`src/turn.almd`、`src/watch.almd`、`src/confined.almd`。
- 設定: `~/.awamoride/agent/`。`scripts/install.sh --uninstall` は `versions` とリンクだけを消し、
  `~/.awamoride` は空のときだけ消すので、このディレクトリは残る。
- 依存: 増やさない。`almai` v0.6.0 と golemide は変更しない。
- 検査: `almide test` と `ci/check.sh`。`ci/fake-model.py` に Responses API の応答を足す。
- 文書: `README.md` と `README.ja.md`。
