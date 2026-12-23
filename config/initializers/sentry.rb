Sentry.init do |config|
  # 送信先。値はコードに書かず環境変数から読む
  config.dsn = ENV["SENTRY_DSN"]

  # 本番環境だけ送信する
  config.enabled_environments = %w[production]

  # 個人情報になりうるデータは送らない
  config.data_collection.user_info = false
  config.data_collection.cookies = false
  config.data_collection.http_bodies = []
  config.data_collection.url_query_params = false
  config.data_collection.database_query_data = false
  config.data_collection.queues = false
end
