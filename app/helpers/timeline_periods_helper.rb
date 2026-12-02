module TimelinePeriodsHelper
  # 期間のTLを表示するURLを返す（今の期間ならグループのTL画面）
  def period_timeline_path(group, period)
    if period == group.current_period
      # /groups/:id（groups#show）
      group_path(group)
    else
      # /groups/:group_id/timeline_periods/:id
      group_timeline_period_path(group, period)
    end
  end
end
