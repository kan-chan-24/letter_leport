require "rails_helper"

RSpec.describe "パスワード再設定", type: :request do
  let!(:user) { create(:user) }

  describe "POST /users/password（再設定メールの申請）" do
    context "登録済みのメールアドレスの場合" do
      it "本人に再設定メールが1通送られ、ログイン画面に移動する" do
        expect {
          post user_password_path, params: { user: { email: user.email } }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        expect(ActionMailer::Base.deliveries.last.to).to eq([ user.email ])
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "登録されていないメールアドレスの場合" do
      it "メールは送られず、エラーになる" do
        expect {
          post user_password_path, params: { user: { email: "unknown@example.com" } }
        }.not_to change { ActionMailer::Base.deliveries.count }

        expect(response).to have_http_status(422)
      end
    end
  end

  describe "PUT /users/password（新しいパスワードの保存）" do
    # 再設定メールを送り、メールに載る元のトークンを受け取る
    let!(:token) { user.send_reset_password_instructions }

    # 再設定画面から送る値
    let(:reset_params) do
      {
        user: {
          reset_password_token: token,
          password: "newpassword",
          password_confirmation: "newpassword"
        }
      }
    end

    context "正しいトークンの場合" do
      it "パスワードが変更される" do
        put user_password_path, params: reset_params

        expect(response).to have_http_status(:redirect)
        expect(user.reload.valid_password?("newpassword")).to be true
      end
    end

    context "確認用パスワードが一致しない場合" do
      it "パスワードは変更されない" do
        reset_params[:user][:password_confirmation] = "different"
        put user_password_path, params: reset_params

        expect(response).to have_http_status(422)
        expect(user.reload.valid_password?("newpassword")).to be false
      end
    end

    context "トークンが正しくない場合" do
      it "パスワードは変更されず、リンクが無効だと表示される" do
        reset_params[:user][:reset_password_token] = "invalid_token"
        put user_password_path, params: reset_params

        expect(response.body).to include("再設定用のリンクは無効です")
        expect(user.reload.valid_password?("newpassword")).to be false
      end
    end

    context "トークンの期限が切れている場合" do
      it "パスワードは変更されず、期限切れだと表示される" do
        # 申請した日時を、期限の6時間より前にずらす
        user.update_columns(reset_password_sent_at: 7.hours.ago)
        put user_password_path, params: reset_params

        expect(response.body).to include("再設定用のリンクは期限切れです")
        expect(user.reload.valid_password?("newpassword")).to be false
      end
    end
  end
end
