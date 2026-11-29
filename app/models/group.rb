class Group < ApplicationRecord
  has_many :group_members, dependent: :destroy
  has_many :users, through: :group_members
  has_many :timeline_periods, dependent: :destroy
  has_many :posts, dependent: :destroy

  has_secure_token :invite_token, on: :initialize

  # 新規グループ作成直後に「期間の作成」が実行される
  after_create :create_first_period
  # 通知頻度が変わったときだけ、今の期間の終了日時を新しい次回通知日時に合わせる
  after_update :sync_current_period_end, if: :frequency_saved_change?

  enum :interval_unit, { week: 0, month: 1 }

  # 次回通知日時が過ぎたグループを検索する時のscope（通知ジョブで使用）
  scope :notify_time_passed, -> { where(next_notify_at: ..Time.current) }

  # DBには保存しない「仮想属性」。フォームから届く通知頻度を受け取るためのもの
  attribute :frequency, :string

  # 通知頻度プリセット用の定数（週１〜年１まで）
  FREQUENCY_PRESET = {
    one_week: { interval_unit: "week", interval_count: 1, label: "週1回" },
    one_month: { interval_unit: "month", interval_count: 1, label: "月1回" },
    three_month: { interval_unit: "month", interval_count: 3, label: "3ヶ月に1回" },
    six_month: { interval_unit: "month", interval_count: 6, label: "半年に1回" },
    one_year: { interval_unit: "month", interval_count: 12, label: "年1回" }
  }.freeze

  # バリデーションの直前に、frequency を interval_unit などに変換する（空チェック前に値を入れておきたい）
  before_validation :apply_frequency_preset

  validates :name, presence: true
  validates :invite_token, presence: true, uniqueness: true
  validates :frequency, inclusion: { in: FREQUENCY_PRESET.keys.map(&:to_s), message: "を選択してください" }
  validates :interval_unit, presence: true
  validates :interval_count, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: :max_interval_count }
  validates :notify_day_of_week, presence: true, numericality: { only_integer: true, in: 0..6 }
  validates :notify_day_of_month, presence: true, numericality: { only_integer: true, in: 1..28 }
  validates :notify_hour, presence: true, numericality: { only_integer: true, in: 0..23 }
  validates :next_notify_at, presence: true

  # 仮想属性 frequency の読み出しを上書きする
  # フォームから値が来ていればその値、なければ保存済みのカラムからプリセットのキーを逆引きして返す
  def frequency
    # 新規作成時は、フォームから来た値だけを見る（逆引きしない）
    return super if new_record?

    super.presence || FREQUENCY_PRESET.find { |_key, p|
      p[:interval_unit] == interval_unit && p[:interval_count] == interval_count
    }&.first&.to_s
  end

  # 保存済みの interval_unit・interval_count から、表示用のラベル（例: "半年に1回"）を返す
  def frequency_label
    preset = FREQUENCY_PRESET.values.find do |p|
      p[:interval_unit] == interval_unit && p[:interval_count] == interval_count
    end
    preset&.dig(:label)
  end

  # グループへの新メンバー参加処理
  def add_member(user)
    # group_membersからユーザー情報を検索し、ヒットしなければ新しく作成する
    group_members.find_or_create_by(user: user) do |member|
      member.role = :member
    end
  end

  # ユーザーがホストかメンバーか判断する
  def host?(user)
    group_members.host.exists?(user: user)
  end

  # 現在の期間を取得するメソッド
  def current_period
    # 開始日時が新しい順に並べて、先頭の1件を取得する（idも降順にすることで同値でも並び替えが正常に行くようにしてる）
    timeline_periods.order(started_at: :desc, id: :desc).first
  end

  # 期間を次に進める（次回通知日時の更新と、新しい期間の作成をセットで行う）
  def start_next_period!
    # 今回の通知日時（＝新しい期間の開始日時）を、上書きする前に取っておく
    notified_at = next_notify_at

    # 次回の通知日時を計算する
    new_notify_at = NotifyAtCalculator.following_notify_at(
      previous_notify_at: next_notify_at,
      interval_unit: interval_unit,
      interval_count: interval_count
    )

    # 片方だけ成功したら困るので、まとめて保存する
    transaction do
      update!(next_notify_at: new_notify_at)
      timeline_periods.create!(started_at: notified_at, ended_at: new_notify_at)
    end
  end

  private

  def max_interval_count
    week? ? 8 : 12
  end

  # frequency（例: "six_month"）をもとに、保存用カラムの値をセットする
  def apply_frequency_preset
    preset = FREQUENCY_PRESET[frequency&.to_sym]
    return if preset.nil?

    self.interval_unit  = preset[:interval_unit]
    self.interval_count = preset[:interval_count]

    # 新規作成のとき、または頻度が変わったときだけ次回通知日時を計算し直す
    return unless new_record? || interval_unit_changed? || interval_count_changed?

    self.next_notify_at = NotifyAtCalculator.first_notify_at(
      base_time: Time.current,
      interval_unit: interval_unit,
      notify_day_of_week: notify_day_of_week,
      notify_day_of_month: notify_day_of_month,
      notify_hour: notify_hour
    )
  end

  def create_first_period
    # 期間開始時カラムに作成日時、期間終了日カラムに次回通知日時を入れる
    # これで期間開始時〜次回の通知日までを初回の投稿期間とする
    timeline_periods.create!(started_at: created_at, ended_at: next_notify_at)
  end

  # 直前の保存で、通知頻度（単位か回数）が変わったか
  def frequency_saved_change?
    # 週1→月1：単位が変化、月1→半年1回：回数が変化。どちらでもtrueを返す
    saved_change_to_interval_unit? || saved_change_to_interval_count?
  end

  def sync_current_period_end
    # 現在の期間の終了日時を、頻度更新後の次回通知日時とする
    current_period&.update!(ended_at: next_notify_at)
  end
end
