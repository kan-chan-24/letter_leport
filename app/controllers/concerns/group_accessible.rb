module GroupAccessible
  extend ActiveSupport::Concern

  private

  # 自分が参加しているグループだけを探す（未参加なら個人ページへ）
  def set_group
    @group = current_user.groups.find_by(id: group_id_param)
    redirect_to mypage_path, alert: "このグループにはアクセスできません" unless @group
  end

  # ホストでなければグループのTLへ戻す
  def require_host
    return if @group.host?(current_user)

    redirect_to group_path(@group), alert: "この操作はホストのみ行えます", status: :see_other
  end

  # URLのどこにグループのidがあるか（ネストしたルーティングでは :group_id）
  def group_id_param
    params[:group_id]
  end
end
