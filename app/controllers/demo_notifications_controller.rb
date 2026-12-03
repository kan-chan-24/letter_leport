class DemoNotificationsController < AuthenticatedController
  # グループ用concern
  include GroupAccessible

  # デモ通知が有効なときだけ使える（環境変数で切り替え）
  before_action :ensure_demo_enabled
  # 自分が参加しているグループか確認
  before_action :set_group
  # ホストのみ実行できる
  before_action :require_host

  # 連打防止：1グループにつき1時間に3回まで
  rate_limit to: 3, within: 1.hour,
             by: -> { params[:group_id] },
             with: -> { redirect_to edit_group_path(params[:group_id]), alert: "デモ通知は1時間に3回までです", status: :see_other },
             only: :create

  def create
    # 次回通知日時を今にして、いつもの定期通知ジョブに処理を任せる
    @group.update!(next_notify_at: Time.current)
    GroupNotificationJob.perform_later
    redirect_to edit_group_path(@group), notice: "通知を送りました。数分以内にメールが届きます", status: :see_other
  end

  private

  def ensure_demo_enabled
    head :not_found unless demo_notify_enabled?
  end
end
