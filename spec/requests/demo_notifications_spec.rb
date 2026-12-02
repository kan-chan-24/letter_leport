require "rails_helper"

RSpec.describe "デモ通知", type: :request do
  let(:host)   { create(:user) }
  let(:member) { create(:user) }
  let(:group)  { create(:group, next_notify_at: 1.week.from_now) }

  # ↓ group_settings_spec.rb のホスト・メンバーの作り方に合わせて書き換える
  before do
    create(:group_member, group: group, user: host, role: :host)
    create(:group_member, group: group, user: member, role: :member)
  end

  # 環境変数をテストの中だけ差し替える
  def stub_demo_env(value)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("DEMO_NOTIFY_ENABLED").and_return(value)
  end

  describe "POST /groups/:group_id/demo_notification" do
    context "デモ通知が有効なとき" do
      before { stub_demo_env("true") }

      context "ホストの場合" do
        before { sign_in host }

        it "次回通知日時が今になり、定期通知ジョブが登録される" do
          expect {
            post group_demo_notification_path(group)
          }.to have_enqueued_job(GroupNotificationJob)

          expect(group.reload.next_notify_at).to be_within(1.minute).of(Time.current)
          expect(response).to redirect_to(edit_group_path(group))
        end
      end

      context "ホスト以外のメンバーの場合" do
        before { sign_in member }

        it "実行できず、グループのTLへ戻される" do
          expect {
            post group_demo_notification_path(group)
          }.not_to have_enqueued_job(GroupNotificationJob)

          expect(response).to redirect_to(group_path(group))
        end
      end

      context "ログインしていない場合" do
        it "ログイン画面へ戻される" do
          post group_demo_notification_path(group)
          expect(response).to redirect_to(new_user_session_path)
        end
      end
    end

    context "デモ通知が無効なとき" do
      before do
        stub_demo_env(nil)
        sign_in host
      end

      it "ホストでも実行できず、404が返る" do
        expect {
          post group_demo_notification_path(group)
        }.not_to have_enqueued_job(GroupNotificationJob)

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
