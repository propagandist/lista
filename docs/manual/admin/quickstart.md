# 最短の起動

Docker Compose で Lista を起動し、最初の利用者でログインするところまでを進めます。最初は手元の PC（`http://localhost:8080`）で試し、動いたら [リバースプロキシと https](reverse-proxy.md) で利用者が開ける形にします。

画面を見てみたいだけなら、先に [お試し版](trial.md) をどうぞ。ここから先の登録や設定は要りません。

## 1. ファイルを置く

空のフォルダーを作り、次の 3 つを置きます。

- [compose.yaml](../files/compose.yaml)
- [lista.env.example](../files/lista.env.example): 設定（`.env`）のひな形
- [setup.sh](../files/setup.sh): 質問に答えると `.env` を作り、間違いを調べるスクリプト

同梱の https の入口も使うなら、[Caddyfile](../files/Caddyfile) も置きます。最初に手元で試す間は要りません。

## 2. 質問に答えて `.env` を作る

ファイルを置いたフォルダーで、次を打ちます。

```bash
sh setup.sh
```

次の順に尋ねるので、最初は「この PC のブラウザだけ」を選んでください。

1. どこから開くか
2. IdP への登録。画面に出るリダイレクト URI を写し、Lista をアプリとして登録します。手順は [ログインの設定](oidc.md) にあります。Microsoft Entra ID なら、[entra-register.sh](../files/entra-register.sh) でまとめて登録することもできます
3. IdP の値。クライアント ID とクライアントシークレットに加え、Microsoft Entra ID ではテナント ID、Google Workspace と Entra 以外では issuer を答えます
4. 最初にログインする人のメールアドレス。この人が管理者になります。2 人目からは画面で登録します

終わると `.env` ができ、続けて間違いを調べます。`NG` と出たら、書かれた直し方のとおりに `.env` を直し、もう一度 `sh setup.sh` を打ってください。

- **`.env` があるときは、調べるだけで中身を変えません。** 設定を変えた後の確かめにも使えます
- DB のパスワードは自動で作り、`.env` に入れます。**`.env` を失うとデータを開けなくなる**ので、安全な場所に控えてください
- 調べるのは、必須の値・URL の形・IdP の設定（issuer が一致するか）・ポートの空きなどです。クライアント ID とシークレットが正しいか、リダイレクト URI が登録されているかは、ログインするまで分かりません
- スクリプトは Lista を起動しません。外への通信は、IdP の公開の設定を読みに行くことだけです。調べるのに `curl` を使います（無ければ、その項目を飛ばします）
- Linux の `sh` で動きます。配布元では、macOS と Windows では確かめていません。Windows では WSL の中で動かすか、次の方法で書いてください

## 3. スクリプトを使わないとき

2 の代わりに、ひな形を写して自分で値を入れることもできます。スクリプトで `.env` を作ったら、4 へ進んでください。

```bash
cp lista.env.example .env
chmod 600 .env
```

IdP に Lista を登録し（[ログインの設定](oidc.md)。リダイレクト URI は `http://localhost:8080/login/oauth2/code/oidc`）、必須の値を入れます。

```bash
LISTA_VERSION=<使う版>
DB_PASSWORD=<長いランダムな文字列>
LISTA_BASE_URL=http://localhost:8080
LISTA_OIDC_ISSUER_URI=<issuer の URI>
LISTA_OIDC_CLIENT_ID=<クライアント ID>
LISTA_OIDC_CLIENT_SECRET=<クライアントシークレット>
LISTA_INITIAL_ACCOUNT_EMAIL=<最初にログインする人のメールアドレス>
```

- `LISTA_VERSION` には、Releases に出ている版を入れます
- Microsoft Entra ID のときは、`LISTA_OIDC_USERNAME_AS_EMAIL=true` も入れます（[ログインの設定](oidc.md)）
- `LISTA_INITIAL_ACCOUNT_EMAIL` は、利用者が 1 人もいないときだけ使われます
- `$` や `#` を含む値は、全体を `'` で囲みます。囲まないと、値の一部が欠けることがあります
- ほかの項目は [設定の一覧](configuration.md) にあります

## 4. 起動する

```bash
docker compose up -d
docker compose logs -f webapp
```

次の 2 行がログに出れば、起動は済んでいます。`Ctrl+C` でログの表示を止めます（Lista は止まりません）。

```
Started WebApplicationKt in ... seconds
[initial-account] created: id=1
```

初めての起動では、その前に DB の表を作るログ（`Migrating schema "public" ...`）が並びます。

起動しないときは、[困ったとき](troubleshooting.md) を見てください。

## 5. ログインする

ブラウザで `http://localhost:8080/` を開き、「ログイン」を押します。IdP でサインインすると、ホームが開きます。

ログインできたら、次の順に進めます。テンプレートを登録するまでは、ホームの「はじめに」にも同じ順の入口が出ます。

1. 「利用者」の画面で、使う人のメールアドレスを登録します。**登録した人だけがログインできます**。最初の 1 人は管理者です。画面から追加した人は、役割を選ばなければ利用者になります。設定を任せる人は管理者にします（[セキュリティ上の注意](security.md) の「管理者と利用者」）
2. 「休日」の画面で、祝日と会社の休業日を登録します（[休日](../user/holidays.md)）。先に登録しておくと、定例タスクの期限が休みを避けます
3. 「テンプレート」の画面で、毎月の定例タスクを登録します。今月のシートは、ホームか月の記録を開いたときに作られます。作られた後に登録した分は、保存した直後に出る「12月にも追加する」（数字は今月）を押すと、今月にも入ります。先に動きを見たいときは、「見本のテンプレートを入れる」も使えます（[テンプレート](../user/templates.md)）
4. 通知を使うなら、[通知の設定](notifications.md) を進めます

画面の使い方は [利用者ガイド](../user/overview.md) にあります。

## 6. 利用者が開ける形にする

手元の `http://localhost:8080` は、そのホストのブラウザからしか開けません。利用者が開けるようにするには、次の 2 つが要ります。

1. [リバースプロキシと https](reverse-proxy.md) で、`https://lista.example.com` のような URL を用意する。入口がまだ無ければ、同梱のものを `.env` で有効にできます
2. IdP のリダイレクト URI に `https://lista.example.com/login/oauth2/code/oidc` を足し、`.env` の `LISTA_BASE_URL` をその URL に変える。`sh setup.sh` で間違いを調べてから、`docker compose up -d` で作り直す

## 止める・消す

```bash
docker compose stop       # 止める（データは残る）
docker compose down       # コンテナを消す（データは名前つきボリュームに残る）
docker compose down -v    # データごと消す。元に戻せません
```
