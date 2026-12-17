# 認証付きメディアキャッシュ

Worker のソースとルートは Workers モジュールで管理できます。秘密値は Cloudflare の Worker secrets に保存し、`preserve_binding_types` に `secret_text` を指定してデプロイ時に保持します。

認証済みのレスポンスをキャッシュするときは、認証情報ごとのキャッシュ分離と失効時の動作をアプリケーション側で検証してください。
