# Proposal

## Why

接続先がモデルの応答をブロックすると、Awamoride は `the model could not be reached` と出して頼みごとを
終える。実際には届いているので、利用者はネットワークや認証を疑ってしまい、何を変えればよいか分からない。

2026-12-29 と 12-30 に、`cliproxy:gpt-6.2-sol` で同じ失敗が 3 件あった。どれも HTTP 400 で、本文は
`{"error":{"message":"Request blocked.",...,"code":"invalid_response"}}`。接続先のログでは、プロンプトの
検査は通り、生成物の検査だけがブロックしていた。

## What Changes

- 応答がブロックされた失敗を、モデルに届かない失敗と区別して表示し、次に試せること（`--effort` を下げる、
  別のモデルにする）を添える。
- `Request blocked.` の失敗は、1 回のモデル呼び出しにつき 1 度だけ、同じ内容で自動的に送り直す。
- 終わった理由に `blocked` を加え、`model_error` と分けて記録する。
- ほかの 400 は、今までどおり送り直さず `model_error` とする（利用制限と判定されたものは、今までどおり送り直す）。

対象外（この change では行わない）:

- ブロックされないように、送る内容、モデル、`--effort` を自動で変えること
- `errand` と nautra の中の実行、引き継ぎのメモを書くための呼び出し
- 依存ライブラリ almai の失敗の分類を変えること
- エラーではなく `finish_reason: content_filter` の返答として届くブロック（今までどおり、普通の返答として扱う）

## Capabilities

### New Capabilities

なし。

### Modified Capabilities

- `request-completion`: ブロックされた応答の表示と送り直しを加え、終わった理由に `blocked` を加える。

## Impact

- コード: `src/convo.almd`（失敗の見分け方と表示の文）、`src/waiting.almd` と `src/penned.almd`（送り直し）、
  `src/turn.almd` と `src/penned.almd`（終わり方）、`src/options.almd`（理由の値）。
- 記録: `~/.comide/sessions/` の `ended` に新しい値 `blocked` が入ることがある。形式は変わらない。
- 検査: `almide test` と `ci/check.sh`。
- 文書: `README.md` と `README.ja.md`。
