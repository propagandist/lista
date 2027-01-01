# リバースプロキシと https

利用者は Lista を https で開きます。Lista の前に、https の入口（リバースプロキシ）を置いてください。用意のしかたは 2 つです。

| いまの状況 | 進め方 |
|---|---|
| 入口がまだ無い | [同梱の入口を使う](#同梱の入口を使う)。`.env` に書くだけで、Lista と一緒に立ちます |
| 入口がすでにある（nginx・NAS の機能・会社のロードバランサーなど） | [自分のリバースプロキシを使う](#自分のリバースプロキシを使う) |

## https が要る理由

- Lista のログインの Cookie には、常に `Secure` を付けています。ブラウザは、`localhost` 以外の `http://` ではこの Cookie を送りません。http のままだと、ログインしても画面に戻るたびにログインを繰り返します
- 多くの IdP は、`localhost` 以外の `http://` をリダイレクト URI に登録させません（Microsoft Entra ID もそうです）
- Outlook のアドインは https のページしか開けません

証明書は、利用者のブラウザが信頼するものにしてください。社内だけで使う場合も同じです。

## 同梱の入口を使う

同梱の compose には、https の入口として [Caddy](https://caddyserver.com/) を入れてあります。`.env` で有効にするまでは起動しません。

### 1. 名前を決める

利用者が開く名前（例: `lista.example.com`）を決め、その名前で Docker のホストに届くように、DNS に登録します。ホストの 80 と 443 を使うので、ほかのソフトウェアが使っていないことと、ファイアウォールで許可していることを確かめてください。

rootless の Docker は、そのままでは 80 と 443 を使えません。ホストの管理者が、1024 未満のポートを許可する必要があります（Docker の文書の「Exposing privileged ports」）。

### 2. 証明書の形を選ぶ

| `LISTA_HTTPS_CERT` | 向いている場合 | 要るもの |
|---|---|---|
| `auto`（既定） | 名前が公開の DNS にあり、インターネットからホストの 80 か 443 に届く | ありません。無料の認証局（Let's Encrypt など）から自動で取り、更新もします |
| `files` | 会社で買った証明書や、ほかの方法で取った証明書がある | 証明書と秘密鍵のファイル。期限の前に、自分で差し替えます |
| `internal` | 上のどちらも無く、社内だけで使う | 使う人すべての端末に、下のルート証明書を入れる作業 |

- **社内だけの名前では、`auto` は使えません。** 認証局が外からホストに届くかを確かめるためです。`auto` のためだけに、社内のホストをインターネットへ開けることは勧めません。会社のドメインがあるなら、DNS のレコードで確かめる方式（DNS-01）で証明書を取り、`files` で渡す方法があります。外から届かなくても取れます
- `auto` で取った証明書の名前は、公開の記録（Certificate Transparency）に載り、誰でも見られます
- `internal` でルート証明書を入れていない端末では、ブラウザに警告が出ます。通信ができないのではなく、相手が本物かを確かめられないという意味です。警告を無視して使い続ける運用にはしないでください

### 3. ファイルを置いて、`.env` に書く

[Caddyfile](../files/Caddyfile) を、`compose.yaml` と同じフォルダーに置きます。中身は書き換えません。`.env` には次を書きます。

```bash
LISTA_BASE_URL=https://lista.example.com
COMPOSE_PROFILES=https
LISTA_HTTPS_CERT=auto
```

`files` のときは、証明書と秘密鍵の場所も書きます（PEM 形式）。証明書のファイルには、中間証明書も続けて入れてください。

```bash
LISTA_HTTPS_CERT=files
LISTA_HTTPS_CERT_FILE=/etc/ssl/lista/fullchain.pem
LISTA_HTTPS_KEY_FILE=/etc/ssl/lista/privkey.pem
```

### 4. 起動する

IdP のリダイレクト URI に `https://lista.example.com/login/oauth2/code/oidc` を足してから、設定を調べて起動します（[setup.sh](../files/setup.sh) が無ければ、1 行目は飛ばせます）。

```bash
sh setup.sh
docker compose up -d
docker compose logs caddy
```

ログに `"level":"error"` の行が続かなければ、下の「確かめ方」に進みます。Lista が起動し終わるまでの間だけは、`connection refused` の行が出ます。

### `internal` のルート証明書を配る

次のコマンドで取り出した `lista-root.crt` を、使う人の端末に「信頼されたルート証明機関」として入れます。

```bash
docker compose exec -T caddy cat /data/caddy/pki/authorities/local/root.crt > lista-root.crt
```

- **秘密鍵（`root.key`）は取り出さないでください。** 持っている人は、ルート証明書を入れた端末を、どのサイトにでもなりすまして騙せます。同じ理由で、Docker のホストに入れる人を絞ってください
- Caddy のデータ（ボリューム `caddy`）を消すと、別の認証局に作り直されます。配り直しになるので、`docker compose down -v` を打たないでください
- Firefox や iPhone・Android は、端末ごとに別の手順が要ることがあります

### 続けて使うために

- `files` の証明書を差し替えたら、`docker compose restart caddy` で読み込みます
- 同梱の ntfy も同じ入口から出せます。`.env` に次を書き、ntfy の名前も DNS に登録します。`files` の証明書は、両方の名前で使えるものにしてください（[通知の設定](notifications.md)）

  ```bash
  COMPOSE_PROFILES=https,ntfy
  LISTA_HTTPS_NTFY=true
  LISTA_NTFY_PUBLIC_URL=https://ntfy.example.com
  ```

配布元では、`files` でログインできること、`internal` で Lista と ntfy が https で開けることを確かめました（2026-12-31。Caddy 2.11.9）。`auto` は、テスト用の認証局から取れることまで確かめました。公開の認証局から取るところは、まだ確かめていません。

## 自分のリバースプロキシを使う

同梱の入口は使わず、`.env` の `COMPOSE_PROFILES` に `https` を入れないでください。

### リバースプロキシに求めること

| 項目 | 値 |
|---|---|
| 受ける側 | `https://lista.example.com`（443） |
| 転送先 | `http://127.0.0.1:8080`（`.env` の `LISTA_PORT` を変えたらそのポート） |
| 渡すヘッダー | `X-Forwarded-Proto`（`https`）と、`Host` か `X-Forwarded-Host`（利用者が開いたホスト名） |
| アップロードの上限 | 11 MB 以上（添付は 1 ファイル 10 MB まで） |

- Lista は `X-Forwarded-*` を見て、ログインの戻り先（リダイレクト URI）を組み立てます。渡さないと、戻り先が `http://127.0.0.1:8080/...` になり、IdP がログインを拒みます
- **8080 を LAN やインターネットへ出さないでください。** Lista は `X-Forwarded-*` を誰から届いたものでも信じます。8080 に直接届くと、https を通らずに使われ、ヘッダーも偽れます。同梱の compose は `127.0.0.1` にだけ出しています
- WebSocket の設定は、Lista には要りません。ntfy をリバースプロキシの後ろに置くときは要ります（[通知の設定](notifications.md)）

### 設定の例

どちらも、証明書の取得と更新はリバースプロキシ側の仕組みで行う前提です。配布元では、どちらの例でもログインの戻り先が https で組み立てられることを確かめました（2026-11-11。Caddy 2.10・nginx 1.29）。

#### Caddy

```
lista.example.com {
    reverse_proxy 127.0.0.1:8080
}
```

Caddy は `X-Forwarded-Proto` と `X-Forwarded-Host` を自分で付けます。

#### nginx

```nginx
server {
    listen 443 ssl;
    server_name lista.example.com;
    ssl_certificate     /etc/ssl/lista.example.com/fullchain.pem;
    ssl_certificate_key /etc/ssl/lista.example.com/privkey.pem;

    client_max_body_size 11m;

    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }
}
```

443 以外のポートで受けるときは、`Host $host` を `Host $http_host` にしてください。`$host` はポートを含まないので、ログインの戻り先からポートが落ちます。

### 変えたあとにすること

1. `.env` の `LISTA_BASE_URL` を、利用者が開く URL（例: `https://lista.example.com`）にします。通知の本文と、Outlook アドインのマニフェストに入る URL です
2. IdP のリダイレクト URI に `https://lista.example.com/login/oauth2/code/oidc` を足します
3. `docker compose up -d` で作り直します

## 確かめ方

- `curl https://lista.example.com/actuator/health` が `{"status":"UP"}` を返します（`-k` なしで通ること）
- ブラウザでログインでき、ホームが開きます
- LAN の別の PC から `http://<ホストの IP>:8080/` に繋がらないこと
