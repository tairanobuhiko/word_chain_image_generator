require 'rails_helper'

# マイページのスコアの履歴（#5）。本人が自分のページを見たときだけ出す
RSpec.describe 'マイページのスコアの履歴', type: :request do
  let(:user) { FactoryBot.create(:user) }

  def create_score(owner, points:, created_at:)
    owner.scores.create!(points:, stars: 1, word_count: 3, char_count: 9, fast_word_count: 0, miss_count: 0,
                         created_at:)
  end

  def history
    Nokogiri::HTML(response.body).at_css('#score-history')
  end

  it '本人が自分のページを見ると、自分の最高点と、新しい順の履歴（10 件まで）が出る' do
    create_score(user, points: 1500, created_at: 3.days.ago)
    11.times { |i| create_score(user, points: 100 + i, created_at: (20 - i).hours.ago) }
    create_score(FactoryBot.create(:user), points: 9999, created_at: 1.hour.ago)
    sign_in user
    get user_path(user)

    expect(history.at_css('.score-best').text).to include('1500点')
    rows = history.css('.score-history-row .score-history-points').map(&:text)
    expect(rows.size).to eq 10
    expect(rows.first).to eq '110点'
  end

  it 'まだスコアがないときは、まだないと出る' do
    sign_in user
    get user_path(user)
    expect(history.text).to include('まだスコアはないよ')
  end

  it 'ほかの人のページでは、履歴を出さない' do
    create_score(user, points: 1500, created_at: 1.day.ago)
    sign_in FactoryBot.create(:user)
    get user_path(user)
    expect(history).to be_nil
  end

  it 'ログインしていない人には、履歴を出さない' do
    create_score(user, points: 1500, created_at: 1.day.ago)
    get user_path(user)
    expect(history).to be_nil
  end
end
