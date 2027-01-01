#!/bin/sh
# Microsoft Entra ID に Lista を登録し、.env に書く値を出す（導入・運用ガイド: docs/manual/admin/oidc.md）
#
# 使い方: Azure CLI で、登録する組織（テナント）にサインインしてから
#   az login --allow-no-subscriptions
#   sh entra-register.sh
#
# - 登録するアプリが求める許可は、サインインした人の情報を読むこと（User.Read・委任）だけ
# - もう一度走らせても、同じ名前の登録は増やさない. URL を足すときと、シークレットを作り直すときにも使える
# - 前からある登録・リダイレクト URI・シークレットは消さない
# - シークレットは最後に 1 度だけ画面に出す. ファイルには書かない
set -u

CALLBACK=/login/oauth2/code/oidc
GRAPH=00000003-0000-0000-c000-000000000000
USER_READ=e1fe6dd8-ba31-4d61-89e7-88639da4683d

say() { printf '%s\n' "$*"; }
die() {
  printf '\n%s\n' "$*" >&2
  exit 1
}

# ask <質問> [既定]: 答えを answer に入れる
ask() {
  if [ -n "${2:-}" ]; then printf '%s [%s]: ' "$1" "$2"; else printf '%s: ' "$1"; fi
  IFS= read -r answer || die '入力が終わったので、中止しました。'
  answer=$(printf '%s\n' "$answer" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
  if [ -z "$answer" ]; then answer=${2:-}; fi
}

confirm() {
  ask "$1（y / n）" "$2"
  case $answer in [yY]*) ;; *) return 1 ;; esac
}

# az の答えを 1 行ずつの文字で受け取る. 警告は出さず、エラーだけを見せる
query() {
  output=$(az "$@" --only-show-errors -o tsv </dev/null) || return 1
  printf '%s\n' "$output" | tr -d '\r'
}

# 登録した直後は、Entra の中に行き渡るまで失敗することがある
retry() {
  tries=0
  until "$@" >/dev/null 2>&1; do
    tries=$((tries + 1))
    if [ "$tries" -ge 6 ]; then return 1; fi
    sleep "${LISTA_RETRY_SECONDS:-5}"
  done
}

find_apps() { query ad app list --filter "displayName eq '$name'" --query '[].appId'; }
app_is_found() { [ -n "$(find_apps)" ]; }

# ---- 始める前に確かめる ----

if [ $# -gt 0 ]; then die '使い方: az login --allow-no-subscriptions でサインインしてから、sh entra-register.sh を打ってください。'; fi
command -v az >/dev/null 2>&1 || die 'Azure CLI（az）がありません。入れずに使う方法が、導入・運用ガイドの「ログインの設定」にあります。'
tenant=$(query account show --query tenantId 2>/dev/null)
[ -n "$tenant" ] || die 'サインインしていません。先に az login --allow-no-subscriptions を打ってください。'

say 'Microsoft Entra ID に Lista を登録します。'
say ''
say "  サインインしている人: $(query account show --query user.name)"
say "  登録する組織（テナント ID）: $tenant"
say ''
confirm 'この組織に登録しますか' y || die '中止しました。何も変えていません。別の組織に登録するときは、az login --allow-no-subscriptions --tenant <テナント ID> でサインインし直してください。'

while :; do
  ask '利用者が開く URL（手元で試すなら http://localhost:8080）'
  case $answer in
    */) say "  末尾の / を外してください（${answer%/}）。"; continue ;;
    *[[:space:]]* | *\?* | *\#* | *@*) ;;
    https://*/* | http://localhost*/*) say '  ホスト名（とポート）までにしてください（例: https://lista.example.com）。'; continue ;;
    https://?* | http://localhost | http://localhost:[0-9]*) base_url=$answer; break ;;
  esac
  say '  https:// で始まる URL にしてください（例: https://lista.example.com）。http:// で使えるのは http://localhost だけです。'
done
while :; do
  ask 'アプリの名前（Entra の一覧に出る名前）' Lista
  case $answer in *\'* | *\"* | *\\* | *\&* | *%*) say '  記号は使えません。' ;; *) name=$answer; break ;; esac
done

# ---- 登録する（あれば使う）----

redirect_uri=$base_url$CALLBACK
apps=$(find_apps) || die '登録の一覧を読めませんでした。上のエラーを確かめてください。何も変えていません。'
case $(printf '%s' "$apps" | grep -c .) in
  0)
    app_id=$(query ad app create --display-name "$name" --sign-in-audience AzureADMyOrg \
      --web-redirect-uris "$redirect_uri" \
      --required-resource-accesses "[{\"resourceAppId\":\"$GRAPH\",\"resourceAccess\":[{\"id\":\"$USER_READ\",\"type\":\"Scope\"}]}]" \
      --query appId)
    [ -n "$app_id" ] || die '登録できませんでした。アプリを登録できる人（アプリケーション開発者・クラウド アプリケーション管理者など）でサインインしてください。'
    say "登録しました（クライアント ID: $app_id）。"
    say '行き渡るのを待っています（1 分ほどかかることがあります）…'
    retry app_is_found || die "登録はできましたが、まだ一覧に出ません。数分おいてから、もう一度 sh entra-register.sh を打ってください（同じ名前 $name を使います）。"
    new_secret=yes
    ;;
  1)
    app_id=$apps
    say ''
    say "「$name」は、もう登録されています（クライアント ID: $app_id）。"
    uris=$(query ad app show --id "$app_id" --query 'web.redirectUris[]') || die '登録の中身を読めませんでした。何も変えていません。'
    say '今のリダイレクト URI:'
    printf '%s\n' "$uris" | sed 's/^/  /'
    say 'Lista と関係のないアプリなら、n で中止してください。'
    confirm 'この登録を Lista に使いますか' y || die '中止しました。何も変えていません。別の名前で登録してください。'
    if printf '%s\n' "$uris" | grep -qxF "$redirect_uri"; then
      say 'リダイレクト URI は、もう入っています。'
    else
      # 渡した値で置き換わるので、今あるものも一緒に渡す
      set -f
      # shellcheck disable=SC2086
      az ad app update --id "$app_id" --web-redirect-uris $uris "$redirect_uri" --only-show-errors </dev/null ||
        die 'リダイレクト URI を足せませんでした。この登録を変えられる人でサインインしてください。'
      set +f
      say "リダイレクト URI を足しました: $redirect_uri"
    fi
    new_secret=no
    say '新しいシークレットを作っても、今のものは残ります。'
    if confirm '新しいクライアントシークレットを作りますか' n; then new_secret=yes; fi
    ;;
  *)
    say "「$name」という名前の登録が、複数あります:"
    printf '%s\n' "$apps" | sed 's/^/  /'
    die 'どれを使うか決められないので、中止しました。何も変えていません。別の名前にするか、Entra の管理センターで整理してください。'
    ;;
esac

# ---- 全員の分の同意（無ければ、各自の初回のログインで同意の画面が出る）----

consent=ok
if ! az ad sp show --id "$app_id" --only-show-errors </dev/null >/dev/null 2>&1; then
  retry az ad sp create --id "$app_id" --only-show-errors || consent=failed
fi
if [ "$consent" = ok ]; then
  # 与え直すと今の同意が置き換わるので、あれば触らない
  case " $(query ad app permission list-grants --id "$app_id" --query "[?consentType=='AllPrincipals'].scope" 2>/dev/null | tr '\n' ' ') " in
    *' User.Read '*) ;;
    *) retry az ad app permission grant --id "$app_id" --api "$GRAPH" --scope openid email profile User.Read --only-show-errors || consent=failed ;;
  esac
fi

# ---- シークレット ----

if [ "$new_secret" = yes ]; then
  while :; do
    ask 'シークレットの期限（年。1 か 2）' 1
    case $answer in 1 | 2) years=$answer; break ;; esac
    say '  1 か 2 を入れてください。'
  done
  label=lista-$(date +%Y%m%d-%H%M%S)
  # --append が無いと、今のシークレットがすべて消える
  secret=$(query ad app credential reset --id "$app_id" --append --display-name "$label" --years "$years" --query password)
  [ -n "$secret" ] || die "シークレットを作れませんでした。上のエラーを確かめ、もう一度 sh entra-register.sh を打ってください（登録は済んでいます。クライアント ID: $app_id）。
組織の決まりで期限が短く制限されているときは、Entra の管理センターの「証明書とシークレット」で作ってください。"
  expires=$(query ad app credential list --id "$app_id" --query "[?displayName=='$label'].endDateTime" 2>/dev/null)
  expires=${expires%%T*}
fi

# ---- 結果 ----

say ''
if [ "$consent" = failed ]; then
  say '■ 管理者の同意を与えられませんでした'
  say '与えなくても使えますが、各自の初回のログインで同意の画面が出ます。テナントが利用者の同意を禁じていれば、ログインできません。'
  say '管理者（クラウド アプリケーション管理者など）が次を開き、「承諾」を押してください。押した後に Lista のエラーの画面へ移っても、同意は済んでいます。'
  say ''
  say "    https://login.microsoftonline.com/$tenant/adminconsent?client_id=$app_id"
  say ''
fi
say '■ .env に書く値（sh setup.sh を使うなら、テナント ID・クライアント ID・シークレットを写します）'
say ''
say "LISTA_OIDC_ISSUER_URI=https://login.microsoftonline.com/$tenant/v2.0"
say "LISTA_OIDC_CLIENT_ID=$app_id"
if [ "$new_secret" = yes ]; then say "LISTA_OIDC_CLIENT_SECRET=$secret"; fi
say 'LISTA_OIDC_USERNAME_AS_EMAIL=true'
say 'LISTA_OIDC_LOGIN_LABEL=Microsoft アカウントでログイン'
say ''
say "テナント ID: $tenant"
if [ "$new_secret" = yes ]; then
  say ''
  say "■ シークレットの期限: ${expires:-確かめられませんでした。Entra の管理センターで見てください}"
  say '切れると、全員がログインできなくなります。予定表に入れ、切れる前に sh entra-register.sh で作り直してください。'
  say 'シークレットは二度と表示できません。写したら、この画面を消してください。'
fi
