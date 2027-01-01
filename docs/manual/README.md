# Lista の使い方

Lista は、毎月決まって行う仕事（定例）と、その都度入ってくる仕事（突発）を、1 つの一覧で管理する Web アプリです。期限が近いものを目立たせ、朝のまとめと担当の知らせを IP メッセンジャーや ntfy で届けます。

## 利用者ガイド

Lista を使う人のためのガイドです。

1. [Lista のあらまし](user/overview.md)
2. [ホーム](user/home.md)
3. [タスクの操作](user/tasks.md)
4. [突発タスク](user/adhoc.md)
5. [月の記録](user/sheets.md)
6. [カレンダー](user/calendar.md)
7. [テンプレート](user/templates.md)
8. [通知の受け取り方](user/notifications.md)
9. [利用者の管理](user/accounts.md)
10. [休日](user/holidays.md)
11. [困ったとき](user/faq.md)

## 導入・運用ガイド（管理者向け）

Lista を自分の組織で動かす人のためのガイドです。

1. [まず試す（お試し版）](admin/trial.md)
2. [構成と必要なもの](admin/requirements.md)
3. [最短の起動](admin/quickstart.md)
4. [ログインの設定](admin/oidc.md)
5. [リバースプロキシと https](admin/reverse-proxy.md)
6. [通知の設定](admin/notifications.md)
7. [Outlook アドイン](admin/outlook-addin.md)
8. [AI の下書き](admin/ai.md)
9. [データの送り先](admin/data-flows.md)
10. [バックアップと復元](admin/backup.md)
11. [版上げ](admin/upgrade.md)
12. [設定の一覧](admin/configuration.md)
13. [セキュリティ上の注意](admin/security.md)
14. [困ったとき（管理者向け）](admin/troubleshooting.md)
15. [コンテナの PaaS で動かす](admin/paas.md)（配布元では動作を確かめていません）

同梱のファイル:

- [compose.trial.yaml](files/compose.trial.yaml): 設定なしで、1 台の PC の中だけで試すためのファイル
- [compose.yaml](files/compose.yaml): Lista と PostgreSQL（と、任意で ntfy・https の入口）を動かす Docker Compose のファイル
- [compose.ipmsg.yaml](files/compose.ipmsg.yaml): IP メッセンジャーの在席を使うときに重ねるファイル
- [Caddyfile](files/Caddyfile): 同梱の https の入口を使うときに、compose.yaml の隣に置くファイル
- [lista.env.example](files/lista.env.example): `.env` のひな形
- [setup.sh](files/setup.sh): 質問に答えると `.env` を作り、起動の前に設定の間違いを調べるスクリプト
- [entra-register.sh](files/entra-register.sh): Microsoft Entra ID に Lista を登録するスクリプト

このガイドは、Lista の画面の「使い方」からも開けます。
