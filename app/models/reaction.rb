class Reaction < ApplicationRecord
  belongs_to :user
  belongs_to :post

  enum :stamp, { thumbs_up: 0 }, validate: true

  # user_id-post_id-stampの種類の3つの組み合わせがユニークであること=「一人一投稿1スタンプにつき1回まで」
  validates :user_id, uniqueness: { scope: [ :post_id, :stamp ] }

  # 投稿ごと・スタンプごとの👍の数（例：{ [投稿id, "thumbs_up"] => 3 }）
  def self.counts_for(posts)
    where(post: posts).group(:post_id, :stamp).count
  end

  # そのユーザーが押したリアクション（例：{ [投稿id, "thumbs_up"] => リアクション }）
  def self.pressed_by(user, posts)
    where(user: user, post: posts).index_by { |r| [ r.post_id, r.stamp ] }
  end
end
