# 広告配信の Cloudflare 設定

既存ゾーンに管理用と配信用のプロキシ DNS、所有者を 1 人に限定した Access アプリケーション、公開画像用の R2 バケットを追加します。R2 の公開先はカスタムドメインです。

`account_id`、`zone_id`、`zone_name`、`admin_email`、`origin_addresses` は非公開の変数ファイルで指定します。`origin_addresses` には Nginx から WireGuard 経由でアプリの両ポートに到達できる入口だけを登録してください。管理側のオリジンで Access の JWT を検証するため、`terraform output -raw access_audience` の値をアプリに設定します。

スタックは独立したステートを使用します。共有のリモートステートを構成するまで、作業用の非公開ディレクトリに保管してください。

```sh
terraform init -backend-config="path=/secure/adpls/terraform.tfstate"
terraform plan -var-file=/secure/adpls/cloudflare.tfvars.json -out=/secure/adpls/adpls.tfplan
terraform apply /secure/adpls/adpls.tfplan
```

配信や管理の動的レスポンスはアプリが `Cache-Control: no-store` を返します。既存ゾーンでキャッシュルールを追加する場合はこの指定を維持してください。

## 広告主向けの入口

[adpls](https://github.com/haturatu/adpls) の広告主向けポータルは `advertise.<zone>` を使います。先に `advertiser_create_turnstile` を有効にして専用ウィジェットを作成します。出力したサイトキーとシークレットを hm50 の広告主設定に渡します。シークレットを Git や CI ログに出力しないでください。

OCI と ConoHa の Nginx で公開ポートの仮想ホストと TLS を検証してから、`advertiser_publish_dns` を有効にします。広告主ポータルは管理用 Cloudflare Access と別の認証を使います。

送信元の DNS は、ConoHa の Postfix から送信するドメインの SPF・DKIM・DMARC を確認してから `advertiser_sender_dns` で管理します。DKIM には公開鍵だけを指定します。既存の SPF・DMARC レコードと同名で重複しないよう、既存レコードをインポートしてから変更します。
