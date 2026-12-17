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

配信用ホストの `/v1/ads` だけに、Cloudflare が算出する地域コードを付与します。このスタックは対象ゾーンの `http_request_late_transform` を管理します。対象ゾーンでこのフェーズを既に使っている場合は、同じルールセットに統合してください。
