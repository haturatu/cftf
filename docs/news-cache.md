# ニュースサイトのキャッシュ

Alleycat の公開ニュースサイトでは、Zone の非公開設定に `news_cache` を追加すると、公開 URL の Cache Rules と追跡パラメータを除去する URL Rewrite Rule が有効になります。

```json
{
  "news_cache": {
    "hostname": "news.example.invalid",
    "locales": ["en", "ja", "zh-cn"]
  }
}
```

`hostname` はその Zone に属するサブドメインです。`locales` はサイトで有効な言語の URL に合わせます。既存の Cache Rules や URL Rewrite Rules を `rulesets` で管理している場合は、同じエントリーポイントにニュース用ルールが追加されます。新しいエントリーポイントを作成した後は、次のリビジョンで Cloudflare が返した ID を `cache_ruleset_id` または `rewrite_ruleset_id` に記録します。

オリジンの `Cache-Control` がキャッシュの有効期間を指定します。公開パスの GET と HEAD が対象です。追跡パラメータを除去したあともクエリが残る場合や、認証ヘッダーが付く場合は Cloudflare のキャッシュを経由しません。

反映後は、同じ公開 URL に繰り返しアクセスし、`CF-Cache-Status` と `Cache-Control` を確認します。言語の選択、検索、テーマのプレビュー、404 の URL も確認します。
