# ログインの設定

Lista は、OpenID Connect（OIDC）のプロバイダ（IdP）1 つでログインします。パスワードは Lista では持ちません。

## ログインの決まり

- **ログインできるのは、「利用者」の画面に登録したメールアドレスの人だけです。** IdP にサインインできても、登録が無いか無効になっている人は「ログインに失敗しました。登録されていないアカウントか、無効になっています。」に戻ります
- メールアドレスは、IdP が ID トークンに入れる `email` クレームから取ります。大文字と小文字は区別しません
- `email_verified` が `false` の人は拒みます。メールアドレスを確かめていない人が、他人の登録になりすませないためです。クレームが無ければ通します
- `email` が無いとき、`LISTA_OIDC_USERNAME_AS_EMAIL=true` なら `preferred_username` をメールアドレスとして使います。**Microsoft Entra ID のときだけ** `true` にしてください。ほかの IdP では、`preferred_username` がメールアドレスとは限りません
- 氏名は `name`（無ければ `given_name`、それも無ければメールアドレスの `@` より前）から取り、ログインのたびに書き換えます
- Lista は UserInfo のエンドポイントへは問い合わせません。必要なクレームを ID トークンに入れてください
- ログアウトは Lista の側だけです。IdP のサインインは残ります

## IdP に登録する値

| 項目 | 値 |
|---|---|
| アプリの種類 | Web（機密クライアント。クライアントシークレットを使う） |
| リダイレクト URI | `<LISTA_BASE_URL>/login/oauth2/code/oidc`（例: `https://lista.example.com/login/oauth2/code/oidc`） |
| 要求するスコープ | `openid`・`email`・`profile` |
| 許可の種類 | Authorization Code |

`.env` には次の 3 つを入れます。

| 変数 | 値 |
|---|---|
| `LISTA_OIDC_ISSUER_URI` | IdP の issuer。`<issuer>/.well-known/openid-configuration` が開けて、中の `issuer` と一字一句同じであること |
| `LISTA_OIDC_CLIENT_ID` | クライアント ID |
| `LISTA_OIDC_CLIENT_SECRET` | クライアントシークレット |

ログインのボタンの文言は `LISTA_OIDC_LOGIN_LABEL` で変えられます（例: `Microsoft アカウントでログイン`）。

- Lista は起動のときに issuer へ問い合わせます。ホストから IdP へ https で出られる必要があります
- **クライアントシークレットには期限があることが多くあります。** 切れると全員がログインできなくなります。期限を控え、切れる前に作り直してください

## Microsoft Entra ID

スクリプトでまとめて登録する方法と、管理センターの画面で登録する方法があります。どちらでも同じ登録になります。

### スクリプトで登録する

[entra-register.sh](../files/entra-register.sh) は、アプリの登録・リダイレクト URI・管理者の同意・クライアントシークレットの発行までを続けて行い、`.env` に書く値を出します。Azure のサブスクリプションは要りません。

アプリを登録できて、管理者の同意も与えられる人（クラウド アプリケーション管理者など）がサインインして走らせます。同意を与えられない人が走らせたときは、管理者に開いてもらう URL が出ます。

Docker があれば、Azure CLI を入れずに使えます。スクリプトを置いたフォルダーで次を打ち、出た URL をブラウザで開いて、コードを入れてサインインします。

```bash
docker run --rm -it -v "$PWD":/work -w /work mcr.microsoft.com/azure-cli \
  sh -c 'az login --allow-no-subscriptions --use-device-code && sh entra-register.sh'
```

Azure CLI が入っていれば、次でも同じです。

```bash
az login --allow-no-subscriptions
sh entra-register.sh
```

- 始める前に、登録する組織（テナント ID）とサインインした人を出して確かめます。違っていたら `n` で止めてください。何も変わりません
- **もう一度走らせても、同じ名前の登録は増えません。** 手元で試した後に `https://lista.example.com` を足すときと、シークレットを作り直すときにも使えます。前からあるリダイレクト URI とシークレットは消しません
- **シークレットは最後に 1 度だけ画面に出ます。** `.env` に写したら、画面を消してください。期限も出るので、必ず控えてください
- 組織の条件付きアクセスがコードでのサインインを禁じていると、上の `docker run` の方法は使えません。Azure CLI を入れるか、次の画面の手順で登録してください

配布元では、Azure CLI 2.94.1 に仮の応答を返して動きを確かめました（2027-01-01）。本物のテナントへの登録は、まだ確かめていません。

### 管理センターの画面で登録する

1. Microsoft Entra 管理センターの「アプリの登録」で、新しい登録を作ります
   - サポートされるアカウントの種類: 「この組織ディレクトリのみ」
   - リダイレクト URI: 「Web」で `https://lista.example.com/login/oauth2/code/oidc`
2. 「証明書とシークレット」でクライアントシークレットを作り、値を控えます（画面を離れると二度と表示されません）
3. 「API のアクセス許可」は既定の `User.Read`（委任）だけで足ります。アプリケーションの許可は付けません。**管理者の同意を与えてください。** 与えないと、各自の初回のログインで同意の画面が出ます。テナントが利用者の同意を禁じていれば、その人はログインできません
4. `.env` に入れます

   ```bash
   LISTA_OIDC_ISSUER_URI=https://login.microsoftonline.com/<テナント ID（GUID）>/v2.0
   LISTA_OIDC_CLIENT_ID=<アプリケーション（クライアント）ID>
   LISTA_OIDC_CLIENT_SECRET=<クライアントシークレットの値>
   LISTA_OIDC_USERNAME_AS_EMAIL=true
   LISTA_OIDC_LOGIN_LABEL=Microsoft アカウントでログイン
   ```

### 共通の注意

- issuer はテナント ID（GUID）で書きます。`common`・`organizations`・ドメイン名では起動に失敗します
- Entra は `localhost` 以外の `http://` のリダイレクト URI を受け付けません。利用者が開く URL は https にしてください
- メール属性が空のメンバーは `email` クレームが出ません。そのため `LISTA_OIDC_USERNAME_AS_EMAIL=true` で UPN（`preferred_username`）を使います。「利用者」の画面には UPN を登録してください

## Google Workspace

Google Cloud のコンソールで、Lista を OAuth のクライアントとして登録します。画面の名前は英語の表記で書いています。日本語の画面では訳されていることがあります。

1. [Google Cloud のコンソール](https://console.cloud.google.com/) に、会社の Google Workspace のアカウントでサインインし、Lista 用のプロジェクトを作ります。プロジェクトは会社の組織の下に作ってください
2. 「Google Auth Platform」を開き、アプリの名前と連絡先を入れます
3. 「Audience」（利用者の範囲）は「Internal」を選びます。会社の Google Workspace の人だけがサインインできます
4. 「Clients」で「Create client」を押します
   - Application type: Web application
   - Authorized redirect URIs: `https://lista.example.com/login/oauth2/code/oidc`（手元で試すなら `http://localhost:8080/login/oauth2/code/oidc` も足す）
5. 出てきたクライアント ID とクライアントシークレットを控えます。**シークレットの全体は、作ったときにしか表示されません**
6. `.env` に入れます。`sh setup.sh` なら、「Google Workspace」を選んで 5 の値を答えるだけです

   ```bash
   LISTA_OIDC_ISSUER_URI=https://accounts.google.com
   LISTA_OIDC_CLIENT_ID=<クライアント ID>
   LISTA_OIDC_CLIENT_SECRET=<クライアントシークレット>
   LISTA_OIDC_LOGIN_LABEL=Google でログイン
   ```

- **Google が受け付けるリダイレクト URI は、`localhost` を除いて https だけです。** IP アドレスと、`lista.local` のような公開されていない種類の名前も登録できません。会社のドメインの名前（例: `lista.example.com`）なら、社内の DNS だけで引ける名前でも登録できます
- 登録や変更が効くまで、5 分から数時間かかることがあります
- 「利用者」の画面には、Google アカウントのメインのメールアドレスを登録してください。別名（エイリアス）では一致しません
- `LISTA_OIDC_USERNAME_AS_EMAIL` は `false` のままにします
- **6 か月使われなかったクライアントは、Google が自動で消すことがあります。** 消す前に通知が届きます

Google の文書に沿って書いた手順です。配布元では、Google の公開の設定と issuer が合うことまで確かめました（2027-01-01）。実際のログインは、まだ確かめていません。

## Keycloak の例

1. realm を作り、その中にクライアントを作ります
   - Client authentication: On（機密クライアント）
   - Standard flow: On
   - Valid redirect URIs: `https://lista.example.com/login/oauth2/code/oidc`
2. 「Credentials」のクライアントシークレットを控えます
3. 利用者にはメールアドレスを入れ、「Email verified」をオンにします（オフだと Lista が拒みます）
4. `.env` に入れます

   ```bash
   LISTA_OIDC_ISSUER_URI=https://<Keycloak のホスト>/realms/<realm>
   LISTA_OIDC_CLIENT_ID=<クライアント ID>
   LISTA_OIDC_CLIENT_SECRET=<クライアントシークレット>
   ```

- Keycloak のホスト名の設定（`--hostname`）で、issuer の URL が決まります。Lista のコンテナから見た URL と、利用者のブラウザから見た URL が同じになるようにしてください。違うと、起動時の issuer の照合か、ログインのどちらかで失敗します
