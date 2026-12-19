# 監査ログ

[← 操作マニュアル目次](README.md)

## 32. 監査ログ


**操作動画**: [16-audit-logs.mp4](videos/16-audit-logs.mp4)

システムで行われた操作（監査ログ画面自身の閲覧を除く、画面・API・バッチ・Webhook送信）の記録です。サイドバーの「システム > 監査ログ」から開きます。

![PostgreSQL監査ログ一覧](images/31-audit-logs.png)
![DynamoDB監査ログ一覧](images/31-audit-logs-dynamodb.png)
![Elasticsearch監査ログ一覧](images/31-audit-logs-elasticsearch.png)

- PostgreSQL・DynamoDB・Elasticsearchの3つのメニューから、保存先ごとの監査ログを検索できます。どの画面も同じ監査ログ項目を表示します
- PostgreSQL画面では日付範囲・機能・経路で絞り込めます。DynamoDB画面ではキー設計に合わせて機能または操作ユーザーID（どちらか一方）と日付範囲を指定し、新しい順に検索します。Elasticsearch画面では全文検索に日付範囲・機能・経路を組み合わせられます
- 一覧には、日時・経路（画面 / API / バッチ / Webhook）・機能・操作・対象・操作ユーザー・IPアドレス・結果（成功 / 失敗）・変更内容（変更前 → 変更後）が表示されます。ログイン・ログアウト、セッション期限切れ、認証リンク・確認コードの発行、支払いテストの実行も記録されます（パスワードや確認コード自体は記録されません）
- バリデーションエラーなどで失敗した操作も、結果=失敗として残ります
- バッチ処理の行からは、バッチ詳細画面へリンクで辿れます。対象ごとの成否や理由はバッチ詳細で確認してください
- 監査ログ画面自身の閲覧は記録されません。ログは自動では消えません
- 保存先が未設定または接続できないときは、該当する画面に案内が表示されます。検索結果が0件の場合とは区別されます
- 監査ログは PostgreSQL に記録され、設定時は Elasticsearch と DynamoDB にも非同期で複製されます。Elasticsearchは `AUDIT_LOG_ELASTICSEARCH_URL`、DynamoDBは `AUDIT_LOG_DYNAMODB_TABLE` と `AUDIT_LOG_DYNAMODB_REGION` で設定します。外部保存に失敗しても操作は止まりません
