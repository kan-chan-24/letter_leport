require "rails_helper"

RSpec.describe TimelinePeriod, type: :model do
  describe "バリデーション" do
    it "開始日時と終了日時があれば有効" do
      expect(build(:timeline_period)).to be_valid
    end

    it "開始日時がなければ無効" do
      expect(build(:timeline_period, started_at: nil)).to be_invalid
    end

    it "終了日時がなければ無効" do
      expect(build(:timeline_period, ended_at: nil)).to be_invalid
    end
  end

  describe "#posted_by?" do
    let(:period) { create(:timeline_period) }
    let(:user) { create(:user) }

    it "その期間に投稿していれば true" do
      create(:post, user: user, group: period.group, timeline_period: period)
      expect(period.posted_by?(user)).to be true
    end

    it "その期間に投稿していなければ false" do
      expect(period.posted_by?(user)).to be false
    end

    it "別の期間に投稿していても、この期間は false" do
      other_period = create(:timeline_period, group: period.group)
      create(:post, user: user, group: period.group, timeline_period: other_period)
      expect(period.posted_by?(user)).to be false
    end
  end

  describe "#active?" do
    it "終了日時が未来なら true" do
      period = build(:timeline_period, started_at: 1.day.ago, ended_at: 1.day.from_now)
      expect(period.active?).to be true
    end

    it "終了日時が過去なら false" do
      period = build(:timeline_period, started_at: 2.days.ago, ended_at: 1.day.ago)
      expect(period.active?).to be false
    end
  end

  describe "#heading_label" do
    let(:group) { create(:group) }

    def period_starting(time)
      build(:timeline_period, group: group, started_at: time, ended_at: time + 7.days)
    end

    context "週1のとき" do
      before { group.update!(frequency: "one_week") }

      it "月をまたぐ週は開始日の月で数える" do
        expect(period_starting(Time.zone.local(2026, 10, 27)).heading_label).to eq "10月4週目"
      end

      it "29日以降に始まる週は5週目になる" do
        expect(period_starting(Time.zone.local(2026, 11, 29)).heading_label).to eq "11月5週目"
      end
    end

    context "月1のとき" do
      before { group.update!(frequency: "one_month") }

      it { expect(period_starting(Time.zone.local(2026, 11, 1)).heading_label).to eq "11月" }
    end

    context "3ヶ月に1回のとき" do
      before { group.update!(frequency: "three_month") }

      it "年をまたいでも月の範囲で表示する" do
        expect(period_starting(Time.zone.local(2026, 11, 1)).heading_label).to eq "11月〜1月"
      end
    end
  end

  describe "#postable_by?" do
    let(:group) { create(:group) }
    let(:period) { group.current_period } # グループ作成時に自動で作られる最初の期間
    let(:user) { create(:user) }

    it "期間が有効で、まだ投稿していなければ true" do
      expect(period.postable_by?(user)).to be true
    end

    it "すでに投稿していれば false" do
      create(:post, user: user, group: group, timeline_period: period)

      expect(period.postable_by?(user)).to be false
    end

    it "期間が終わっていれば false" do
      period.update_column(:ended_at, 1.day.ago)

      expect(period.postable_by?(user)).to be false
    end
  end

  describe "集計用のメソッド" do
    let(:group) { create(:group) }
    let(:period) { group.current_period }
    let(:user_a) { create(:user) }
    let(:user_b) { create(:user) }
    # 1期間1人1投稿なので、投稿者を分けておく
    let!(:post_a) { create(:post, user: user_a, group: group, timeline_period: period) }
    let!(:post_b) { create(:post, user: user_b, group: group, timeline_period: period) }

    before do
      create(:reaction, user: user_a, post: post_b, stamp: :thumbs_up)
      create(:reaction, user: user_b, post: post_b, stamp: :thumbs_up)
      create(:reaction, user: user_b, post: post_a, stamp: :thumbs_up)
    end
    # 👍の数：post_a → 1、post_b → 2

    describe ".counts_for" do
      it "投稿ごと・スタンプごとに数える" do
        result = Reaction.counts_for([ post_a, post_b ])

        expect(result).to eq(
          [ post_a.id, "thumbs_up" ] => 1,
          [ post_b.id, "thumbs_up" ] => 2
        )
      end

      it "渡した投稿の分だけを数える" do
        result = Reaction.counts_for(post_a)

        expect(result).to eq([ post_a.id, "thumbs_up" ] => 1)
      end
    end

    describe ".pressed_by" do
      it "そのユーザーが押したリアクションだけを返す" do
        result = Reaction.pressed_by(user_a, [ post_a, post_b ])

        # user_a は post_b にだけ押している
        expect(result.keys).to eq [ [ post_b.id, "thumbs_up" ] ]
      end
    end
  end

  describe "#previous_period / #next_period" do
    let(:group) { create(:group) }
    let!(:first)  { create(:timeline_period, group: group, started_at: 3.months.ago, ended_at: 2.months.ago) }
    let!(:second) { create(:timeline_period, group: group, started_at: 2.months.ago, ended_at: 1.month.ago) }
    let!(:third) { group.current_period }

    it "1つ前の期間を返す" do
      expect(second.previous_period).to eq first
    end

    it "1つ後の期間を返す" do
      expect(second.next_period).to eq third
    end

    it "最初の期間ではprevious_periodがnil" do
      expect(first.previous_period).to be_nil
    end

    it "最後の期間ではnext_periodがnil" do
      expect(third.next_period).to be_nil
    end

    it "他のグループの期間は含まない" do
      create(:timeline_period, started_at: 10.weeks.ago, ended_at: 9.weeks.ago)
      expect(second.previous_period).to eq first
    end
  end
end
