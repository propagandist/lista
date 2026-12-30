# まず試す（お試し版）

Lista がどんなものかを、設定なしで試せます。要るのは Docker だけで、ログインのプロバイダへの登録も、https も、`.env` も要りません。

**お試し版は、動かした PC の中だけで使うものです。本番には使わないでください。** ログインのパスワードが公開されているためです。ほかの PC からは開けないようにしてあります。

## 始める

1. Docker を動かします。Docker Compose は 2.23.1 以上が要ります（`docker compose version` で分かります）
2. 空のフォルダーに [compose.trial.yaml](../files/compose.trial.yaml) を置き、そのフォルダーで次を打ちます

   ```bash
   docker compose -f compose.trial.yaml up -d --wait
   ```

   初めてのときは、イメージの取得に時間がかかります。コマンドが終わったら、使える状態です

3. 同じ PC のブラウザで `http://localhost:8080` を開き、「お試し版にログイン」を押します
4. メールアドレスは入っているので、パスワードに `lista` と入れて「ログイン」を押します

| 人 | メールアドレス | パスワード |
|---|---|---|
| 見本 管理者 | `admin@example.com` | `lista` |
| 見本 利用者 | `user@example.com` | `lista` |

## 試してみること

1. ホームの「はじめに」で「見本のテンプレートを入れる」を押します。今月の仕事が並ぶので、チェックを付けてみてください（[ホーム](../user/home.md)）
2. 「設定」の「テンプレート」で「追加」を押し、自分の仕事を 1 つ登録します。保存した直後に出る「12月にも追加する」（数字は今月）を押すと、今月の仕事としても並びます（[テンプレート](../user/templates.md)）
3. 「設定」の「利用者」で、`user@example.com` を役割「利用者」で追加します。ログアウトして `user@example.com` でログインし直すと、管理者でない人の見え方が分かります（[利用者の管理](../user/accounts.md)）

「見本 利用者」は、3 で追加するまでログインできません。Lista は、登録した人だけを通すためです。

通知（IP メッセンジャー・ntfy）と Outlook アドインは、お試し版では使えません。

## 止める・消す

```bash
docker compose -f compose.trial.yaml stop       # 止める（データは残る。始めるときと同じコマンドで続きから使える）
docker compose -f compose.trial.yaml down -v    # 入れたデータごと消す。元に戻せません
```

PC を再起動すると止まります。続けて使うときは、始めるときと同じコマンドを打ってください。

お試し版は、本番用の `compose.yaml` とは名前もデータの置き場所も別です。上のコマンドで、本番のデータが消えることはありません。

## うまくいかないとき

- **`port is already allocated` や `address already in use` と出る**: 8080 か 5556 を、ほかのアプリが使っています。`compose.trial.yaml` と同じフォルダーに `.env` という名前のファイルを作り、空いている番号を書いて、始めるコマンドを打ち直します。開く URL は `http://localhost:18080` になります

  ```bash
  LISTA_TRIAL_PORT=18080
  LISTA_TRIAL_LOGIN_PORT=15556
  ```

- **`content` について `Additional property content is not allowed` などと出る**: Docker Compose が古いので、2.23.1 以上に上げてください
- **離れたサーバーで動かし、手元の PC で開きたい**: サーバーのポートは開けず、手元の PC で次を打ったまま、手元のブラウザで `http://localhost:8080` を開きます

  ```bash
  ssh -L 8080:localhost:8080 -L 5556:localhost:5556 <サーバー>
  ```

## 本番で使うとき

お試し版は、本番に切り替えられません。入れたデータも移りません。[構成と必要なもの](requirements.md) を見て、[最短の起動](quickstart.md) から始めてください。
