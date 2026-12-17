# ニュースサイトのキャッシュ

Zone モジュールの `news_cache` にホスト名と言語を渡すと、公開ページのキャッシュルールと追跡パラメーターの除去ルールを有効にできます。

```hcl
news_cache = {
  hostname = "news.example.invalid"
  locales  = ["en", "ja"]
}
```

既存の同じ Phase のルールは保持して統合します。エントリーポイントが既に存在する場合は、対応する ID を指定してから plan を確認します。
