# app/controllers/timeline_periods_controller.rb
class TimelinePeriodsController < AuthenticatedController
  # グループ用concern
  include GroupAccessible

  before_action :set_group

  def show
    # 現在の最新TL期間
    @current_period = @group.current_period
    # 現在ブラウザで見ているTL期間
    @period = @group.timeline_periods.find(params[:id])

    # 今の期間のIDが指定されたら、いつものTL画面へ
    return redirect_to group_path(@group) if @period == @current_period

    # 過去の期間であれば、その期間の投稿を一覧で取得する
    @posts = @period.posts.includes(:user).order(created_at: :desc)
  end
end
