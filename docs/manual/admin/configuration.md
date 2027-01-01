# 設定の一覧

`.env` に書いて、同梱の [compose.yaml](../files/compose.yaml) から Lista へ渡す値です。変えたら `docker compose up -d` で作り直してください。

[setup.sh](../files/setup.sh) を同じフォルダーに置いて `sh setup.sh` を打つと、作り直す前に間違いを調べられます（[最短の起動](quickstart.md)）。`$` や `#` を含む値は、全体を `'` で囲んでください。

## 必須

| 変数 | 意味 |
|---|---|
| `LISTA_VERSION` | 使う版（イメージ `ghcr.io/propagandist/lista` のタグ） |
| `DB_PASSWORD` | PostgreSQL のパスワード。初めて起動したときに DB が作られます。後から変えるときは、DB の側も `ALTER ROLE` で変えます |
| `LISTA_BASE_URL` | 利用者が開く URL（末尾の `/` は付けない）。通知の本文・ntfy の通知を押したときの行き先・Outlook アドインのマニフェストに入ります |
| `LISTA_OIDC_ISSUER_URI` | ログインのプロバイダの issuer（[ログインの設定](oidc.md)） |
| `LISTA_OIDC_CLIENT_ID` | クライアント ID |
| `LISTA_OIDC_CLIENT_SECRET` | クライアントシークレット |

## 最初だけ

| 変数 | 既定 | 意味 |
|---|---|---|
| `LISTA_INITIAL_ACCOUNT_EMAIL` | 空 | 利用者が 1 人もいないときだけ、起動のときにこのメールアドレスの人を登録します。利用者がいれば何もしません。登録できたら空に戻してかまいません |

## ログイン

| 変数 | 既定 | 意味 |
|---|---|---|
| `LISTA_OIDC_LOGIN_LABEL` | `ログイン` | ログインのボタンの文言 |
| `LISTA_OIDC_USERNAME_AS_EMAIL` | `false` | `email` クレームが無いとき、`preferred_username` をメールアドレスとして使います。Microsoft Entra ID のときだけ `true` |

## https の入口

同梱の Caddy を使うときだけの設定です（[リバースプロキシと https](reverse-proxy.md)）。

| 変数 | 既定 | 意味 |
|---|---|---|
| `COMPOSE_PROFILES` | 空 | `https` を入れると、同梱の Caddy を起動します。同梱の ntfy も使うなら `https,ntfy` |
| `LISTA_HTTPS_CERT` | `auto` | 証明書の形。`auto`（公開の認証局から自動で取る）・`files`（手持ちのファイル）・`internal`（Caddy が作る社内用の認証局） |
| `LISTA_HTTPS_CERT_FILE` | 空 | `files` のときの証明書（PEM。中間証明書も続けて入れる）の場所 |
| `LISTA_HTTPS_KEY_FILE` | 空 | `files` のときの秘密鍵（PEM）の場所 |
| `LISTA_HTTPS_NTFY` | `false` | `true` にすると、同梱の ntfy も `LISTA_NTFY_PUBLIC_URL` の名前で出します |

## 通知

| 変数 | 既定 | 意味 |
|---|---|---|
| `COMPOSE_PROFILES` | 空 | `ntfy` を入れると、同梱の ntfy のサーバーを起動します。カンマ区切りで複数を書けます |
| `LISTA_NTFY_BASE_URL` | 空 | Lista が ntfy へ送るときの URL。空なら ntfy へは送らず、「自分の設定」にも出しません。同梱の ntfy なら `http://ntfy` |
| `LISTA_NTFY_PUBLIC_URL` | 空 | 利用者が購読に使う URL（https）。画面に出します。空なら `LISTA_NTFY_BASE_URL` |
| `LISTA_NTFY_TOKEN` | 空 | ntfy へ送るときのアクセストークン（`tk_` で始まる） |
| `LISTA_IPMSG_BROADCAST` | `255.255.255.255` | IP メッセンジャーの在席の確認を送るアドレス。カンマ区切りで複数。`compose.ipmsg.yaml` を重ねたときだけ使います |
| `LISTA_DB_PORT` | `15432` | `compose.ipmsg.yaml` を重ねたとき、DB をホストの 127.0.0.1 に出すポート |

## AI

| 変数 | 既定 | 意味 |
|---|---|---|
| `LISTA_AI_PROVIDER` | `anthropic` | 下書きに使う AI。`openai-compatible`（OpenAI 互換の API。ローカル LLM など）か `anthropic`（Claude API）。ほかの値なら Lista が起動しません（[AI の下書き](ai.md)） |
| `LISTA_AI_OPENAI_BASE_URL` | 空 | OpenAI 互換の API の URL。`/chat/completions` の手前までを書きます（例: Ollama なら `http://192.0.2.10:11434/v1`）。空なら AI を呼びません |
| `LISTA_AI_OPENAI_MODEL` | 空 | OpenAI 互換の API で使うモデルの名前。空なら AI を呼びません |
| `LISTA_AI_OPENAI_API_KEY` | 空 | OpenAI 互換の API が鍵を求めるときだけ入れます |
| `LISTA_AI_OPENAI_TIMEOUT` | `60s` | OpenAI 互換の API の応答を待つ時間 |
| `LISTA_AI_OPENAI_MAX_BODY_LENGTH` | `3000` | OpenAI 互換の API へ送る本文の上限（字）。モデルの文脈長に収まる値にします（[AI の下書き](ai.md)） |
| `ANTHROPIC_API_KEY` | 空 | Claude API の鍵。`LISTA_AI_PROVIDER` が `anthropic` のときに使います。空なら AI を呼びません |

## 動かし方

| 変数 | 既定 | 意味 |
|---|---|---|
| `LISTA_PORT` | `8080` | Lista を出すホストのポート（127.0.0.1 の上） |
| `LISTA_NTFY_PORT` | `2586` | 同梱の ntfy を出すホストのポート（127.0.0.1 の上） |
| `JAVA_TOOL_OPTIONS` | `-Xms128m -Xmx384m -XX:+UseSerialGC` | JVM の設定。メモリが足りなければ `-Xmx` を上げます |

## 変えられないもの

次の値は Lista の中で決まっていて、上の変数では変えられません。

| 項目 | 値 |
|---|---|
| 時刻 | 日本時間（Asia/Tokyo） |
| 画面と通知の言葉 | 日本語 |
| 朝のまとめを送る日 | 月〜金。画面の「休日」に登録した日は送りません。6:00 より前には送りません |
| 朝のまとめに載せる期限 | 期限切れ・今日・3 日後まで |
| 在席の確認 | 8〜18 時の毎時 0 分 |
| ntfy の朝のまとめ | 月〜金の 8:30〜18:30 の毎時 30 分 |
| 毎月のシートの作成 | 毎月 1 日の 0:05（逃しても、ホームなどを開いたときに作ります） |
| 添付の上限 | 1 ファイル 10 MB |
| 月の記録の PDF | 同時に作るのは 2 つまで。30 秒で打ち切ります |
| ログインのセッション | 操作が無いまま 3 時間で切れます |
| Claude API のモデル | `claude-opus-5-5` |

`LISTA_FLYWAY_IGNORE_MIGRATION_PATTERNS` は、DB の移行の検証で見逃すものを決める値です。既定（`*:future`）のままにしてください（[版上げ](upgrade.md)）。
