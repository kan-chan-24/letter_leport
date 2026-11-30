class GroupNotificationJob < ApplicationJob
  queue_as :default

  def perform
    # 通知日時を過ぎたグループだけ取得（検索条件はscope）
    Group.includes(:users).notify_time_passed.find_each do |group|
      # 期間を次に進める（次回通知日時を更新し、次の投稿期間レコードを生成する）
      group.start_next_period!

      # 保存が成功してから、メンバー全員へ近況報告を促すメールを送る
      group.users.each do |user|
        NotificationMailer.with(user: user, group: group).report_reminder.deliver_later
      end
    end
  end
end
