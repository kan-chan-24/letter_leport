class AuthenticatedController < ApplicationController
  # ログイン後の親クラス、ログイン後のレイアウトファイルの読み込みとログイン真偽チェック
  before_action :authenticate_user!
  layout "after_login"

  helper_method :demo_notify_enabled?

  private

  # デモ通知ボタンを使えるか（環境変数で切り替え）
  def demo_notify_enabled?
    ENV["DEMO_NOTIFY_ENABLED"] == "true"
  end
end
