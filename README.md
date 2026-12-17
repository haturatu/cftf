# Cloudflare Terraform モジュール

Cloudflare のリソースとデプロイ手順を再利用する Terraform モジュール集です。本番の構成、state キー、認証情報は非公開の運用リポジトリで管理します。

- `modules/zone`: DNS、Zone 設定、WAF、キャッシュなど。
- `modules/workers`, `modules/r2`, `modules/f2b`, `modules/ads`: 各サービスのリソース。
- `modules/account-security`: IP List と Turnstile。
- `bootstrap/backend`: state 用 R2 バケットの作成と復旧。
- `.github/workflows/deploy.yml`: 明示的な plan と手動 apply を伴う再利用可能なデプロイ。

モジュールとワークフローを利用するときは、検証済みのコミット SHA に固定してください。Zone の `free-standard` プロファイルは既存の設定キーを `profile_key_prefix` で維持します。`rate_limit`、`free_managed_waf`、`sdk_cache`、`news_cache` は Zone 内で組み合わせ、同一 Phase のルールを１つのエントリーポイントにまとめます。

## テスト

Terraform 1.15.9 を使い、本番の認証情報を設定せずに実行します。

```sh
python3 -m pip install -r requirements.txt
python3 -m unittest discover -s tests -v
terraform fmt -check -recursive
for root in modules/zone modules/account-security modules/workers modules/r2 modules/f2b modules/ads bootstrap/backend; do
  terraform -chdir="$root" init -backend=false -input=false
  terraform -chdir="$root" test
done
```

公開リポジトリへの変更は本番デプロイを起動しません。
