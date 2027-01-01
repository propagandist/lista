# データの送り先

Lista が外へ送るものの一覧です。**配布元（Lista を配っている会社）へは何も送りません。** 利用状況の送信や、更新の確認もしません。送り先はすべて、導入した組織が設定したものか、利用者のブラウザが読みに行くものです。

## サーバー（Lista のコンテナ）から送るもの

| 送り先 | いつ | 送るもの | 止め方 |
|---|---|---|---|
| ログインのプロバイダ（`LISTA_OIDC_ISSUER_URI`） | 起動のとき（設定の取得）と、ログインのたび | ログインの手続きに要る値（クライアント ID・シークレット・認可コード） | 止められません（ログインに要る） |
| AI のサーバー（`LISTA_AI_PROVIDER` で選んだもの。下を参照） | 利用者が Outlook のメールから追加画面を開いたときだけ | メールの件名・差出人の表示名（無ければメールアドレス）・受信日時・本文の先頭（OpenAI 互換の API は 3,000 字、Claude API は 30,000 字） | 選んだほうの URL か鍵を空にする |
| ntfy のサーバー（`LISTA_NTFY_BASE_URL`） | 朝のまとめ・担当の知らせ・テスト送信のとき | 通知の本文（タスク名・相手・期限・サブタスク名・担当にした人の氏名・Lista の URL） | `LISTA_NTFY_BASE_URL` を空にする |
| 各 PC の IP メッセンジャー（LAN の中・UDP 2425・暗号化なし） | 同上。在席の確認は 8〜18 時の毎時 | 通知の本文（同上）。在席の確認には Lista の名乗りだけ | ホストのネットワークで動かさない（同梱の compose の既定） |
| 公開の認証局（Let's Encrypt など。同梱の入口を `LISTA_HTTPS_CERT=auto` で使うとき） | 証明書を取るときと、更新するとき | 証明書を取る名前（例: `lista.example.com`）と、手続きに要る値。名前は公開の記録に載ります | 同梱の入口を使わないか、`LISTA_HTTPS_CERT` を `files` か `internal` にする |
| PostgreSQL | 常に | Lista のすべてのデータ | — |

- AI のサーバーは、`LISTA_AI_PROVIDER` が `openai-compatible` なら `LISTA_AI_OPENAI_BASE_URL` で設定したサーバー（組織で立てたローカル LLM など）、`anthropic` なら `api.anthropic.com`（Anthropic PBC・米国）です。組織の中に立てたサーバーを指せば、メールは組織の外へ出ません
- AI へ送るものと送らないものの詳しい区別は [AI の下書き](ai.md) にあります
- ntfy を自前で立てる場合、通知は自分のサーバーの外へ出ません。ntfy の設定で iPhone 向けの中継（`NTFY_UPSTREAM_BASE_URL`）を入れると、ntfy.sh へメッセージの ID のハッシュが渡ります。本文は渡りません。同梱の compose には入れていません
- イメージの取得（`docker compose pull`）では、`ghcr.io`（GitHub）からダウンロードします。PostgreSQL・ntfy・Caddy のイメージは Docker Hub からです
- [お試し版](trial.md) のログインは、同じ PC の中の見本のサーバー（Dex。イメージは `ghcr.io` から）で行います。外のログインのプロバイダへは繋ぎません

## 利用者のブラウザが読みに行くもの

画面は、Lista 自身とログインのプロバイダのほかへは繋ぎません。画面の見た目と操作に使う部品（Bootstrap・Bootstrap Icons・flatpickr・SortableJS）は Lista に同梱しています。

例外は Outlook のアドインです。[アドイン](outlook-addin.md)を入れた人の Outlook だけが、次の配信元から読みます。

| 配信元 | 読むもの | どこで |
|---|---|---|
| `appsforoffice.microsoft.com` | Office.js（Outlook のアドインに要る Microsoft の部品） | Outlook のアドインの中だけ |

- 読むときに、利用者の IP アドレスなどが Microsoft に伝わります。Lista のデータは送りません
- 0.15.0 までの版は、画面の部品を `cdn.jsdelivr.net` と `cdnjs.cloudflare.com` から読みます。通信を許可していたなら、版を上げた後は外せます

## Lista の中に残るもの

- 業務のデータはすべて PostgreSQL に入り、Lista が期限を決めて消すことはありません。利用者が消したタスクは、その添付ごと DB から消えます。ログインのセッションは、期限が切れると消えます
- 通知の履歴（いつ、誰へ、どの経路で送ったか）を DB に残します。ntfy のトピック名は履歴に残しません
- ログには、利用者とタスクを ID で書いています。メールアドレス・通知の本文・メールの本文・AI の下書きは出さないようにしています。ただし、思わぬ失敗のときに出る例外の詳細には、値が含まれることがあります
