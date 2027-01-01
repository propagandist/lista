#!/bin/sh
# Lista の .env を作り、起動の前に設定の間違いを調べる（導入・運用ガイド: docs/manual/admin/quickstart.md）
#
# 使い方: compose.yaml と lista.env.example を置いたフォルダーで
#   sh setup.sh
#
# - .env が無ければ、質問の答えで lista.env.example を埋めて .env を作り、続けて調べる
# - .env があれば、調べるだけ. 中身は変えない（DB のパスワードを失うと、データを開けなくなるため）
# - 起動はしない. 外へ出る通信は、ログインのプロバイダの公開の設定（.well-known）を読みに行くことだけ
# - 秘密の値は画面に出さず、ほかのコマンドの引数にも渡さない
set -u

# この版の Lista を使う. 後から変えるときは .env の LISTA_VERSION を書き換える
LISTA_RELEASE=0.16.0

ENV_FILE=.env
TEMPLATE=lista.env.example
CALLBACK=/login/oauth2/code/oidc
cr=$(printf '\r')

say() { printf '%s\n' "$*"; }
die() {
  printf '\n%s\n' "$*" >&2
  exit 1
}

# ---- 入力 ----

trim() { printf '%s\n' "$1" | sed -e "s/$cr\$//" -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }

restore_terminal() { if [ -t 0 ]; then stty echo; fi; }

# ask <質問> [既定]: 答えを answer に入れる
ask() {
  if [ -n "${2:-}" ]; then printf '%s [%s]: ' "$1" "$2"; else printf '%s: ' "$1"; fi
  IFS= read -r answer || die '入力が終わったので、中止しました。.env は作っていません。'
  answer=$(trim "$answer")
  if [ -z "$answer" ]; then answer=${2:-}; fi
}

ask_required() {
  while :; do
    ask "$@"
    if [ -n "$answer" ]; then return; fi
    say '  空にはできません。'
  done
}

# 打った文字を画面に出さずに受け取る
ask_secret() {
  while :; do
    printf '%s（打った文字は表示しません）: ' "$1"
    if [ -t 0 ]; then stty -echo; fi
    IFS= read -r answer || { restore_terminal; die '入力が終わったので、中止しました。.env は作っていません。'; }
    restore_terminal
    printf '\n'
    answer=$(trim "$answer")
    case $answer in
      '') say '  空にはできません。' ;;
      *\'* | *\\*) say "  ' か \\ を含む値は、.env に正しく書けません。シークレットを作り直してください。" ;;
      *) return ;;
    esac
  done
}

# choose <最後の番号>: 1 からその番号までのどれかを answer に入れる
choose() {
  while :; do
    ask '番号' 1
    case $answer in
      [1-9]) if [ "$answer" -le "$1" ]; then return; fi ;;
    esac
    say "  1 から $1 の番号を入れてください。"
  done
}

retry() {
  ask '  入れ直しますか？（y: 入れ直す / n: この値のまま進む）' y
  case $answer in [nN]*) return 1 ;; esac
}

# ---- 調べる部品（悪いところと直し方を出して 1 を返す. よければ何も出さずに 0）----

is_port() {
  case $1 in '' | *[!0-9]* | ??????*) return 1 ;; esac
  [ "$1" -ge 1 ] && [ "$1" -le 65535 ]
}

# 127.0.0.1 のポートに誰かがいるか. 0: いる 1: いない 2: 調べられない
port_in_use() {
  command -v curl >/dev/null 2>&1 || return 2
  curl -s -o /dev/null --noproxy '*' --connect-timeout 2 --max-time 3 "http://127.0.0.1:$1/"
  # 7 は「つながらない」. ほかは、http でなくても誰かが応えている
  if [ $? -eq 7 ]; then return 1; fi
}

problem_of_base_url() {
  case $1 in
    */) say "末尾の / を外してください（${1%/}）。"; return 1 ;;
    *[[:space:]]*) say '空白を外してください。'; return 1 ;;
    https://?*) url_rest=${1#https://} ;;
    http://localhost | http://localhost:*) url_rest=${1#http://} ;;
    http://*) say 'https:// で始まる URL にしてください。http:// で使えるのは http://localhost だけです（ログインが続きません）。'; return 1 ;;
    *) say 'https:// で始まる URL にしてください（例: https://lista.example.com）。'; return 1 ;;
  esac
  case $url_rest in
    */* | *\?* | *\#* | *@*) say 'ホスト名（とポート）までにしてください（例: https://lista.example.com）。'; return 1 ;;
    *:*) is_port "${url_rest#*:}" || { say 'ポートの番号が正しくありません。'; return 1; } ;;
  esac
}

# IdP の公開の設定を取り、issuer が一字一句同じかを見る
problem_of_issuer() {
  case $1 in
    *[[:space:]]*) say '空白を外してください。'; return 1 ;;
    */.well-known/*) say "/.well-known より前までにしてください（${1%%/.well-known/*}）。"; return 1 ;;
    http://localhost | http://localhost[:/]* | https://localhost | https://localhost[:/]* | http://127.* | https://127.*)
      say 'localhost は使えません。Lista のコンテナの中からは、コンテナ自身を指します。利用者のブラウザとコンテナの両方から開ける名前にしてください。'
      return 1 ;;
    http://?* | https://?*) ;;
    *) say 'https:// で始まる URL にしてください。'; return 1 ;;
  esac
  command -v curl >/dev/null 2>&1 || return 0
  metadata_url=${1%/}/.well-known/openid-configuration
  metadata=$(curl -fsSL --max-time 15 "$metadata_url" 2>/dev/null)
  case $? in
    0) ;;
    6) say "名前を引けません。綴りと、このホストの DNS を確かめてください（$metadata_url）。"; return 1 ;;
    7 | 28) say "つながりません。ファイアウォールとプロキシを確かめてください（$metadata_url）。"; return 1 ;;
    22) say "IdP が設定を返しません。URL の綴り（テナント ID や realm の名前）を確かめてください（$metadata_url）。"; return 1 ;;
    35 | 51 | 58 | 60 | 77) say "証明書を確かめられません。IdP の証明書を、このホストが信頼するものにしてください（$metadata_url）。"; return 1 ;;
    *) say "IdP の設定を取れません。このホストで開けるかを確かめてください（$metadata_url）。"; return 1 ;;
  esac
  actual=$(printf '%s' "$metadata" | tr -d '\r\n' | sed -n 's/.*"issuer"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | sed 's#\\/#/#g')
  case $actual in
    "$1") ;;
    '') say "IdP の設定に issuer がありません。URL を確かめてください（$metadata_url）。"; return 1 ;;
    *'{tenantid}'*) say 'common や organizations ではなく、テナント ID（GUID）で書いてください。'; return 1 ;;
    *) say "IdP が名乗る issuer と違います。次の値にしてください（末尾の / も含めて、一字一句同じにします）: $actual"; return 1 ;;
  esac
}

is_guid() { printf '%s\n' "$1" | grep -Eq '^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$'; }

# ---- .env を作る ----

# 記号を含む値は ' で囲む（囲まないと、compose が $ や # を別の意味に読む）
entry() {
  case $2 in
    *[\$\#\"\`]*) printf "%s='%s'\n" "$1" "$2" ;;
    *) printf '%s=%s\n' "$1" "$2" ;;
  esac
}

fill_template() {
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%"$cr"}
    case $line in
      LISTA_VERSION=*) entry LISTA_VERSION "$LISTA_RELEASE" ;;
      DB_PASSWORD=*) entry DB_PASSWORD "$db_password" ;;
      LISTA_BASE_URL=*) entry LISTA_BASE_URL "$base_url" ;;
      LISTA_OIDC_ISSUER_URI=*) entry LISTA_OIDC_ISSUER_URI "$issuer" ;;
      LISTA_OIDC_CLIENT_ID=*) entry LISTA_OIDC_CLIENT_ID "$client_id" ;;
      LISTA_OIDC_CLIENT_SECRET=*) entry LISTA_OIDC_CLIENT_SECRET "$client_secret" ;;
      LISTA_OIDC_LOGIN_LABEL=*) entry LISTA_OIDC_LOGIN_LABEL "$login_label" ;;
      LISTA_OIDC_USERNAME_AS_EMAIL=*) entry LISTA_OIDC_USERNAME_AS_EMAIL "$username_as_email" ;;
      LISTA_INITIAL_ACCOUNT_EMAIL=*) entry LISTA_INITIAL_ACCOUNT_EMAIL "$initial_email" ;;
      LISTA_PORT=*) entry LISTA_PORT "$port" ;;
      COMPOSE_PROFILES=*) entry COMPOSE_PROFILES "$profiles" ;;
      LISTA_HTTPS_CERT=*) entry LISTA_HTTPS_CERT "$cert" ;;
      LISTA_HTTPS_CERT_FILE=*) entry LISTA_HTTPS_CERT_FILE "$cert_file" ;;
      LISTA_HTTPS_KEY_FILE=*) entry LISTA_HTTPS_KEY_FILE "$key_file" ;;
      *) printf '%s\n' "$line" ;;
    esac
  done <"$TEMPLATE"
}

ask_port() {
  port=8080
  while port_in_use "$port"; do
    say "  ポート $port は、ほかのソフトウェアが使っています。"
    ask_required '  代わりに使うポート（例: 18080）'
    if is_port "$answer"; then port=$answer; else say '  1 から 65535 の番号を入れてください。'; fi
  done
}

ask_file() {
  while :; do
    ask_required "$1"
    if [ -f "$answer" ]; then return; fi
    say "  ファイルがありません: $answer"
  done
}

create_env() {
  [ -f "$TEMPLATE" ] || die "$TEMPLATE がありません。compose.yaml と同じフォルダーに置いてから、もう一度実行してください。"
  if command -v docker >/dev/null 2>&1 && docker volume inspect lista_pgdata >/dev/null 2>&1; then
    die '前に動かした Lista のデータ（ボリューム lista_pgdata）が残っています。
新しい .env を作ると DB のパスワードが変わり、そのデータを開けなくなります。前の .env をこのフォルダーに戻してください。
データが要らないときだけ、docker volume rm lista_pgdata で消してから、もう一度実行してください（元に戻せません）。'
  fi

  say 'Lista の .env を作ります。[ ] の中は、何も打たずに Enter を押したときの値です。'
  say '途中でやめるときは Ctrl+C を押してください。最後まで答えるまで、何も書き込みません。'

  profiles='' cert='' cert_file='' key_file=''
  say ''
  say '■ 1/4 どこから開きますか'
  say '  1) この PC のブラウザだけ（まず手元で試す）'
  say '  2) 利用者の PC から、https の URL で'
  choose 2
  opened_from=$answer
  ask_port
  if [ "$opened_from" = 1 ]; then
    base_url=http://localhost:$port
  else
    while :; do
      ask_required '利用者が開く URL（例: https://lista.example.com）'
      base_url=$answer
      reason=$(problem_of_base_url "$base_url") || { say "  $reason"; continue; }
      case $base_url in https://*) break ;; esac
      say '  https:// で始まる URL にしてください。'
    done
    say 'https の入口（リバースプロキシ）はどうしますか'
    say '  1) 同梱の入口（Caddy）を使う'
    say '  2) すでにある入口を使う'
    choose 2
    if [ "$answer" = 1 ]; then
      profiles=https
      say '証明書はどうしますか'
      say '  1) 自動で取る（公開の名前で、インターネットからこのホストの 80 か 443 に届くとき）'
      say '  2) 手持ちの証明書のファイルを使う'
      say '  3) 社内用の認証局を作る（使う人すべての端末に、証明書を入れる作業が要ります）'
      choose 3
      case $answer in
        1) cert=auto ;;
        2)
          cert=files
          ask_file '証明書のファイル（PEM。中間証明書も続けて入れたもの）'
          cert_file=$answer
          ask_file '秘密鍵のファイル（PEM）'
          key_file=$answer
          # compose は、/ か ./ で始まらない値をボリュームの名前と読む
          case $cert_file in /* | ./* | ../*) ;; *) cert_file=./$cert_file ;; esac
          case $key_file in /* | ./* | ../*) ;; *) key_file=./$key_file ;; esac
          ;;
        3) cert=internal ;;
      esac
    fi
  fi

  say ''
  say '■ 2/4 ログインのプロバイダ（IdP）に登録する'
  say 'IdP に、Lista をアプリ（種類は Web）として登録してください。リダイレクト URI には次を写します。'
  say ''
  say "    $base_url$CALLBACK"
  say ''
  say '登録の手順は、導入・運用ガイドの「ログインの設定」にあります。'
  say 'Microsoft Entra ID なら、entra-register.sh でまとめて登録できます。'
  say ''
  say '■ 3/4 IdP の値'
  say '  1) Microsoft Entra ID'
  say '  2) Google Workspace'
  say '  3) そのほか（Keycloak など、OpenID Connect のプロバイダ）'
  choose 3
  idp=$answer
  login_label='' username_as_email=false
  while :; do
    case $idp in
      1)
        ask_required 'ディレクトリ（テナント）ID'
        is_guid "$answer" || { say '  テナント ID は、xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx の形です。アプリの「概要」にあります。'; continue; }
        issuer=https://login.microsoftonline.com/$answer/v2.0
        login_label='Microsoft アカウントでログイン' username_as_email=true
        ;;
      2) issuer=https://accounts.google.com login_label='Google でログイン' ;;
      *)
        ask_required 'issuer の URI（例: https://idp.example.com/realms/example）'
        issuer=$answer
        ;;
    esac
    say '  IdP の設定を確かめています…'
    if reason=$(problem_of_issuer "$issuer"); then break; fi
    say "  $reason"
    retry || break
  done
  ask_required 'クライアント ID'
  client_id=$answer
  while :; do
    ask_secret 'クライアントシークレット'
    client_secret=$answer
    if [ "$idp" = 1 ] && is_guid "$client_secret"; then
      say '  これは「シークレット ID」のようです。「証明書とシークレット」の「値」の列を入れてください。'
      continue
    fi
    break
  done

  say ''
  say '■ 4/4 最初にログインする人（管理者になります）'
  while :; do
    if [ "$idp" = 1 ]; then ask_required 'メールアドレス（サインインに使うユーザー名）'; else ask_required 'メールアドレス'; fi
    case $answer in
      *[[:space:]]* | *@*@*) ;;
      ?*@?*) break ;;
    esac
    say '  メールアドレスの形で入れてください（例: admin@example.com）。'
  done
  initial_email=$answer

  db_password=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom 2>/dev/null | head -c 40)
  [ "${#db_password}" -eq 40 ] || die 'DB のパスワードを作れませんでした。.env は作っていません。'

  content=$(fill_template)
  # 作っている間に .env ができていたら、上書きせずに失敗させる（set -C）
  (umask 077 && set -C && printf '%s\n' "$content" >"$ENV_FILE") 2>/dev/null ||
    die '.env を書けませんでした。フォルダーの権限と空き容量を確かめてください。'
  say ''
  say '.env を作りました（自分だけが読める権限です）。DB のパスワードは自動で作り、.env に入れました。'
  say '.env を失うとデータを開けなくなります。安全な場所に控えてください。'
}

# ---- .env を調べる ----

problems=0
ok() { say "  OK    $1"; }
note() { say "  注意  $1"; }
ng() {
  say "  NG    $1"
  problems=$((problems + 1))
}

# .env に書いたままの値（最後の行が勝つ）
raw_value() {
  found=''
  while IFS= read -r line || [ -n "$line" ]; do
    case $line in "$1="*) found=${line#*=} ;; esac
  done <"$ENV_FILE"
  trim "$found"
}

value() {
  raw=$(raw_value "$1")
  case $raw in
    \'*\') raw=${raw#\'}; raw=${raw%\'} ;;
    \"*\") raw=${raw#\"}; raw=${raw%\"} ;;
    \#*) raw='' ;;
    *) raw=${raw%%[[:space:]]#*} ;;
  esac
  trim "$raw"
}

running() { [ "$can_ask_docker" = yes ] && [ -n "$(docker compose ps -q "$1" 2>/dev/null)" ]; }

check_port() {
  port_in_use "$1"
  case $? in
    0) ng "ポート $1 は、ほかのソフトウェアが使っています。$2" ;;
    1) ok "ポート $1 は空いています" ;;
    *) note "curl が無いので、ポート $1 の空きを調べていません" ;;
  esac
}

check_env() {
  say ''
  say '設定を調べます。'
  [ -r "$ENV_FILE" ] || die '.env を読めません。.env の持ち主で実行してください。'

  if [ -n "$(find "$ENV_FILE" \( -perm -040 -o -perm -004 \) 2>/dev/null)" ]; then
    note '.env を、ほかの人も読めます。chmod 600 .env を打ってください'
  fi

  missing=''
  for key in LISTA_VERSION DB_PASSWORD LISTA_BASE_URL LISTA_OIDC_ISSUER_URI LISTA_OIDC_CLIENT_ID LISTA_OIDC_CLIENT_SECRET; do
    if [ -z "$(value "$key")" ]; then missing="$missing $key"; fi
  done
  if [ -n "$missing" ]; then ng ".env の必須の値が空です:$missing"; else ok '必須の値が入っています'; fi

  # 囲まない $ は、compose が変数と読んで値が欠ける
  broken=''
  for key in DB_PASSWORD LISTA_OIDC_CLIENT_SECRET LISTA_NTFY_TOKEN LISTA_AI_OPENAI_API_KEY ANTHROPIC_API_KEY; do
    case $(raw_value "$key") in
      \'*) ;;
      *\$*) broken="$broken $key" ;;
    esac
  done
  if [ -n "$broken" ]; then ng "\$ を含む値は、全体を ' で囲んでください:$broken"; fi

  # docker compose が動くか. 出力には .env の値が混じることがあるので、そのまま出すのは $ の間違いが無いときだけ
  can_ask_docker=no
  if ! docker compose version >/dev/null 2>&1; then
    ng 'docker compose が動きません。Docker と Docker Compose を入れてください'
  elif [ ! -f compose.yaml ]; then
    ng 'compose.yaml がありません。.env と同じフォルダーに置いてください'
  elif [ -z "$missing$broken" ]; then
    if message=$(docker compose config -q 2>&1); then
      ok 'compose.yaml を読めます'
      if docker info >/dev/null 2>&1; then
        can_ask_docker=yes
      else
        ng 'Docker につながりません。Docker が動いているかと、この利用者が Docker を使えるかを確かめてください'
      fi
    else
      ng "compose.yaml を読めません: $message"
    fi
  fi

  base_url=$(value LISTA_BASE_URL)
  port=$(value LISTA_PORT)
  port=${port:-8080}
  base_url_is_good=no
  if [ -n "$base_url" ]; then
    if reason=$(problem_of_base_url "$base_url"); then
      ok "LISTA_BASE_URL は $base_url です"
      base_url_is_good=yes
    else
      ng "LISTA_BASE_URL: $reason"
    fi
  fi
  case $base_url in
    http://localhost | http://localhost:*)
      if [ "$base_url_is_good" = yes ] && [ "$base_url" != "http://localhost:$port" ]; then
        ng "LISTA_BASE_URL と LISTA_PORT のポートが違います。LISTA_BASE_URL を http://localhost:$port にしてください"
      fi
      ;;
  esac

  if ! is_port "$port"; then
    ng 'LISTA_PORT は 1 から 65535 の番号にしてください'
  elif running webapp; then
    ok "Lista はもう動いています（ポート $port）。.env を変えたら docker compose up -d で作り直してください"
  else
    check_port "$port" '.env の LISTA_PORT を、空いている番号にしてください（http://localhost で使うなら LISTA_BASE_URL も）'
  fi

  issuer=$(value LISTA_OIDC_ISSUER_URI)
  if [ -n "$issuer" ]; then
    if ! reason=$(problem_of_issuer "$issuer"); then
      ng "LISTA_OIDC_ISSUER_URI: $reason"
    elif command -v curl >/dev/null 2>&1; then
      ok 'IdP の設定を取れて、issuer が一致します'
      if [ -n "${https_proxy:-}${HTTPS_PROXY:-}${ALL_PROXY:-}${all_proxy:-}" ]; then
        note 'このホストはプロキシを使う設定です。Lista のコンテナからは、プロキシなしで IdP に届く必要があります'
      fi
    else
      note 'curl が無いので、IdP の設定を調べていません'
    fi
  fi
  case $issuer in
    https://login.microsoftonline.com/*)
      if [ "$(value LISTA_OIDC_USERNAME_AS_EMAIL)" != true ]; then
        note 'Microsoft Entra ID では、LISTA_OIDC_USERNAME_AS_EMAIL=true にしてください。メール属性が空の人がログインできません'
      fi
      if is_guid "$(value LISTA_OIDC_CLIENT_SECRET)"; then
        ng 'LISTA_OIDC_CLIENT_SECRET が「シークレット ID」のようです。「証明書とシークレット」の「値」を入れてください'
      fi
      ;;
  esac

  if [ -z "$(value LISTA_INITIAL_ACCOUNT_EMAIL)" ]; then
    note 'LISTA_INITIAL_ACCOUNT_EMAIL が空です。初めて起動するときは、最初にログインする人のメールアドレスを入れてください'
  fi

  case ,$(value COMPOSE_PROFILES), in *,https,*) check_https ;; esac

  say ''
  if [ "$problems" -gt 0 ]; then
    say "直すところが $problems 件あります。.env を直してから、もう一度 sh setup.sh を打ってください。"
    exit 1
  fi
  say '直すところはありません。IdP のリダイレクト URI に次が登録されていることを確かめて、起動してください。'
  say ''
  say "    $base_url$CALLBACK"
  say ''
  say '    docker compose up -d'
  say ''
  say "起動したら $base_url を開きます。"
}

# 同梱の https の入口（compose.yaml の caddy）を使うときだけ
check_https() {
  if [ ! -f Caddyfile ]; then ng 'Caddyfile がありません。compose.yaml と同じフォルダーに置いてください'; fi
  if [ "$base_url_is_good" = yes ]; then
    case $base_url in
      http://*) ng '同梱の https の入口を使うときは、LISTA_BASE_URL を https:// で始まる URL にしてください' ;;
      https://*:443) ;;
      https://*:*) ng '同梱の https の入口が受けるのは 443 だけです。LISTA_BASE_URL からポートを外してください' ;;
    esac
  fi
  case $(value LISTA_HTTPS_CERT) in
    '' | auto | internal) ;;
    files)
      for key in LISTA_HTTPS_CERT_FILE LISTA_HTTPS_KEY_FILE; do
        file=$(value "$key")
        if [ -z "$file" ]; then
          ng "$key に、ファイルの場所を入れてください"
        elif [ ! -f "$file" ]; then
          ng "$key のファイルがありません: $file"
        fi
      done
      ;;
    *) ng 'LISTA_HTTPS_CERT は auto・files・internal のどれかにしてください' ;;
  esac
  if running caddy; then return; fi
  for key in 80 443; do
    check_port "$key" 'すでに https の入口があるなら、COMPOSE_PROFILES から https を外して、その入口から転送してください'
  done
  unprivileged=$(cat /proc/sys/net/ipv4/ip_unprivileged_port_start 2>/dev/null || echo 0)
  if [ "$unprivileged" -gt 80 ] && docker info --format '{{.SecurityOptions}}' 2>/dev/null | grep -q rootless; then
    note 'rootless の Docker は、そのままでは 80 と 443 を使えません。ホストの管理者の許可が要ります'
  fi
}

# ---- ここから実行 ----

if [ $# -gt 0 ]; then die '使い方: compose.yaml と lista.env.example を置いたフォルダーで、sh setup.sh を打ってください。'; fi
trap 'restore_terminal; printf "\n中止しました。\n" >&2; exit 130' INT TERM

if [ -e "$ENV_FILE" ] || [ -L "$ENV_FILE" ]; then
  say '.env があるので、調べるだけにします。中身は変えません。'
else
  create_env
fi
check_env
