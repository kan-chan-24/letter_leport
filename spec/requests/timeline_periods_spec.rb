require "rails_helper"

RSpec.describe "TimelinePeriods", type: :request do
  let(:user)  { create(:user) }
  let(:group) { create(:group) }
  # 今の期間（グループ作成時に自動で作られる）の直前に、過去の期間を1つ作る
  let!(:past_period) do
    current = group.current_period
    create(:timeline_period, group: group,
           started_at: current.started_at - 1.week, ended_at: current.started_at)
  end

  describe "GET /groups/:group_id/timeline_periods/:id" do
    context "メンバーの場合" do
      before do
        group.add_member(user)
        sign_in user
      end

      it "過去の期間の投稿を表示できる" do
        create(:post, group: group, user: user, timeline_period: past_period, content: "過去の近況です")
        get group_timeline_period_path(group, past_period)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("過去の近況です")
      end

      it "投稿0件の過去の期間ではメッセージを表示する" do
        get group_timeline_period_path(group, past_period)
        expect(response.body).to include("この期間は誰も投稿しませんでした。")
      end

      it "今の期間のIDを指定するとグループのTL画面にリダイレクトする" do
        get group_timeline_period_path(group, group.current_period)
        expect(response).to redirect_to(group_path(group))
      end

      it "他のグループの期間IDを指定すると404になる" do
        other_period = create(:timeline_period)
        get group_timeline_period_path(group, other_period)
        expect(response).to have_http_status(:not_found)
      end
    end

    context "メンバー以外の場合" do
      before { sign_in user }

      it "個人ページにリダイレクトする" do
        get group_timeline_period_path(group, past_period)
        expect(response).to redirect_to(mypage_path)
      end
    end

    context "未ログインの場合" do
      it "ログインページにリダイレクトする" do
        get group_timeline_period_path(group, past_period)
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
