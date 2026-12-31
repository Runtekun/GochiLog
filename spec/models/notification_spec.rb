require 'rails_helper'

RSpec.describe Notification, type: :model do
  let(:visited) { create(:user) }
  let(:visitor) { create(:user) }

  def notify(action, **attrs)
    Notification.create!(visitor: visitor, visited: visited, action: action, **attrs)
  end

  describe ".of_kind" do
    it "決めた種類ならその種類だけ、それ以外ならすべてを返す" do
      like = notify("like")
      follow = notify("follow")
      expect(Notification.of_kind("like")).to eq [ like ]
      expect(Notification.of_kind("unknown")).to contain_exactly(like, follow)
      expect(Notification.of_kind(nil)).to contain_exactly(like, follow)
    end
  end

  describe "#period_label" do
    let(:now) { Time.zone.local(2026, 12, 31, 15, 0) } # 木曜日

    it "開く前に未読だったものは「新着」" do
      notification = notify("like", created_at: now - 10.days)
      expect(notification.period_label(Set[notification.id], now)).to eq "新着"
    end

    it "今日・今週・それ以前に分ける" do
      today = notify("like", created_at: now.beginning_of_day + 1.hour)
      this_week = notify("like", created_at: now.beginning_of_week + 1.hour)
      older = notify("like", created_at: now.beginning_of_week - 1.hour)
      expect([ today, this_week, older ].map { |n| n.period_label(Set.new, now) }).to eq %w[今日 今週 それ以前]
    end
  end
end
