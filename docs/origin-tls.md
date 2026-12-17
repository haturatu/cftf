# Cloudflare と Origin 間の TLS

Origin CA 証明書の秘密鍵と CSR は Origin 側で生成し、CSR を `origin_ca_certificates` に渡します。秘密鍵を Git や Terraform に渡さないでください。

証明書を Origin に配置し、TLS 接続を確認してから Zone の `ssl` を `strict` に変更します。Terraform state には発行済み証明書が含まれるため、非公開で保管します。
