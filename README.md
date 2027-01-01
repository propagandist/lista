# lista

毎月くり返す事務作業を、テンプレートから月ごとのチェックシートにして、チームで消し込む Web アプリ（配布用のコンテナイメージ）。

## これは何か

勤怠の締め・請求書の発行・給与の振込のように、毎月決まった時期に来る作業を、テンプレートから月ごとに自動で作ります。担当者・期限・サブタスク（1 階層）・メモ・添付を、チームの全員が同じ画面で見て消し込めます。月に属さない突発の作業も同じ一覧に並び、月の記録は PDF で残せます。

このリポジトリにあるのは、コンテナで動かすための compose とマニュアルだけです。ソースコードは公開していません。イメージは `ghcr.io/propagandist/lista` から取得します（`linux/amd64`・`linux/arm64`）。

できることと導入の流れは、[Lista ご案内（PDF・15 ページ）](https://github.com/propagandist/lista/releases/download/0.16.0/lista-guide-0.16.0.pdf) にまとめてあります。導入を検討する人に、そのまま渡せます。

## なぜ作ったか

PROPAGANDIST 株式会社 の社内では、毎月の事務作業を 1 枚の Excel で管理していました。毎月シートを手で複製し、月末・月初の期限を目で探していました。Excel は 1 人が手元で持つ前提なので、誰が担当で、いつ誰が済ませたかを共有できません。突発の作業は表に入らず、毎月の作業と混ざっていました。

- **汎用のタスク管理（スプレッドシート・チャットのタスク機能など）を選ばなかった**: 「毎月くり返す作業を、月ごとの記録として残す」形を持たず、結局テンプレートの複製を人が続けることになるため
- **定例と突発を 1 つの一覧にした**: 担当・チェック・通知の扱いを 1 本にし、「今やるべきもの」を期限で区切って 1 画面に出すため
- **自分たちのサーバーの中で動かす前提にした**: 事務作業の件名や取引先名を、社外のサービスへ預けずに済ませるため

社内で使っているものを、同じ悩みを持つ組織にも使ってもらえるよう、イメージを配っています。

## 使い方

### まず試す

Docker（Compose 2.23.1 以上）だけで試せます。ログインのプロバイダへの登録も、設定も要りません。

```sh
git clone https://github.com/propagandist/lista.git
cd lista
docker compose -f compose.trial.yaml up -d --wait
```

同じ PC のブラウザで http://localhost:8080 を開き、「お試し版にログイン」を押して、パスワードに `lista` と入れます。ホームの「見本のテンプレートを入れる」を押すと、今月の仕事が並びます。

**お試し版は、動かした PC の中だけで使うものです。** パスワードが公開されているので、本番には使わないでください。消し方と、うまくいかないときの見方は [まず試す（お試し版）](docs/manual/admin/trial.md) にあります。

### 自分の組織で使う

用意するものは、Docker（Compose v2）と、OpenID Connect のログインのプロバイダ（Microsoft Entra ID・Google Workspace・Keycloak など）です。Lista はパスワードを持たず、ログインをプロバイダに任せます。

お試し版が動いているときは、先に `docker compose -f compose.trial.yaml stop` で止めてください（同じポートを使います）。

1. 次のとおり打ち、質問に答えます。途中で、プロバイダに Lista を登録するところがあります（[ログインの設定](docs/manual/admin/oidc.md)）。終わると設定のファイル（`.env`）ができ、間違いが無いかも調べます

```sh
git clone https://github.com/propagandist/lista.git
cd lista   # お試し版で clone 済みなら、ここから
sh setup.sh
```

2. 起動します

```sh
docker compose up -d
docker compose logs -f webapp   # 「Started WebApplicationKt」が出れば起動済み
```

3. 同じマシンのブラウザで http://localhost:8080/ を開き、質問で答えた「最初にログインする人」でログインします

スクリプトを使わず、`lista.env.example` を写して自分で書くこともできます（[最短の起動](docs/manual/admin/quickstart.md)）。

**ほかの人の PC から使うときは、https の入口が要ります。** `localhost` 以外の http ではログインできません。入口が無ければ、同梱の Caddy を `.env` で有効にできます。すでに nginx や NAS の機能などがあれば、それを使えます（[リバースプロキシと https](docs/manual/admin/reverse-proxy.md)）。

詳しい手順はマニュアルにあります。

- [導入・運用ガイド](docs/manual/README.md): お試し版・最短の起動・ログインの設定・リバースプロキシ・通知（IP メッセンジャー・ntfy）・Outlook アドイン・バックアップ・版上げ・困ったとき
- [利用者ガイド](docs/manual/user/overview.md): 画面の使い方

同じマニュアルは、動いている Lista の「使い方」からも読めます。

## 外へ送るもの

**Lista は、配布元（PROPAGANDIST 株式会社）へは何も送りません。** 利用状況の送信や、更新の確認もしません。送り先は、導入した組織が設定したものか、利用者のブラウザが読みに行くものだけです。一覧は [データの送り先](docs/manual/admin/data-flows.md) にあります。

| 送り先 | いつ | 送るもの |
|---|---|---|
| ログインのプロバイダ（`LISTA_OIDC_ISSUER_URI`） | 起動のときとログインのたび | ログインの手続きに要る値 |
| AI のサーバー（`LISTA_AI_PROVIDER` で選んだもの。OpenAI 互換の API を持つローカル LLM などか、Claude API の `api.anthropic.com`（Anthropic PBC・米国）） | AI を設定し、Outlook のメールから追加画面を開いたときだけ | メールの件名・差出人の表示名（無ければメールアドレス）・受信日時・本文の先頭（OpenAI 互換の API は既定 3,000 字、Claude API は 30,000 字）。宛先・CC・添付ファイルは送りません。設定が空なら何も送りません |
| ntfy のサーバー（`LISTA_NTFY_BASE_URL`） | 設定したときだけ。朝のまとめ・担当の知らせ | 通知の本文（タスク名・相手・期限など） |
| 同じ LAN の IP メッセンジャー | 設定したときだけ（同梱の compose の既定では送りません） | 通知の本文と、在席の確認 |
| 公開の認証局（Let's Encrypt など） | 同梱の https の入口を使い、証明書を自動で取る設定のときだけ | 証明書を取る名前（例: `lista.example.com`）と、手続きに要る値。名前は公開の記録に載ります |

利用者のブラウザが繋ぐのは、Lista とログインのプロバイダだけです。画面の部品は Lista に同梱しています。例外は Outlook アドインで、`appsforoffice.microsoft.com` から Microsoft の部品を読みます。業務のデータは送りません。

## 技術スタック

- アプリ: Kotlin・Spring Boot 4・Thymeleaf・jOOQ・Flyway（Java 25 の JRE で動く）
- DB: PostgreSQL 18
- ログイン: OpenID Connect（Spring Security の OAuth2 Client）
- PDF: Typst（日本語フォントは BIZ UDPGothic）
- AI: OpenAI 互換の API（ローカル LLM など）か、Claude API（Anthropic の Java SDK）
- イメージ: `eclipse-temurin:25-jre-noble`（Ubuntu 24.04）の上に、実行可能 jar と Typst の CLI を置いている

画面・通知・マニュアルは日本語だけです。時刻は日本時間（`Asia/Tokyo`）で扱います。

## ライセンス / 位置づけ

PROPAGANDIST 株式会社 が社内で使っている Lista を、コンテナイメージとして配っているものです。オープンソースではありません。

- イメージとこのリポジトリのファイルは、[LICENSE](LICENSE) の条件で使えます。自分の組織の中でなら、商用を含めて無償で使えます。組織の外への再配布はできません
- イメージに含まれる第三者のソフトウェアは、それぞれのライセンスに従います。一覧は [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) にあります
- 版ごとの確かめの手順は [docs/release-check.md](docs/release-check.md) にあります
- Issue は受け付けますが、対応は保証しません
