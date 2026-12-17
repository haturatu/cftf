# Cloudflare Terraform モジュール

Cloudflare の Zone とアカウントの設定を管理する Terraform モジュールです。実際の設定値、state とデプロイ手順は非公開リポジトリで管理します。

- [Zone モジュール](modules/zone/README.md): DNS、WAF、Zone 設定など。
- [アカウントセキュリティモジュール](modules/account-security/README.md): IP List と Turnstile。

## テスト

Terraform 1.15.9 を使い、本番の認証情報を設定せずに実行します。

```sh
terraform fmt -check -recursive
terraform -chdir=modules/zone init -backend=false
terraform -chdir=modules/zone test
terraform -chdir=modules/account-security init -backend=false
terraform -chdir=modules/account-security test
```

公開リポジトリへの変更は本番デプロイを起動しません。モジュールを本番に反映するときは、非公開リポジトリの定義を更新して plan を確認してください。
