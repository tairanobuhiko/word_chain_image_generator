require 'rails_helper'

RSpec.describe GenerationLimit do
  include ActiveSupport::Testing::TimeHelpers

  let(:guest) { FactoryBot.create(:user, :guest) }
  let(:user) { FactoryBot.create(:user) }
  let(:ip_hash) { described_class.hash_ip('203.0.113.5') }

  # 画像の添付なしで、画像生成の記録をまとめて作る（50 件でも速く作れるように）
  def create_records(count, user:, http_status: 200, ip_hash: nil, created_at: Time.current)
    rows = Array.new(count) do
      { user_id: user.id, word_chain: 'りす,すいか', prompt: 'squirrel', http_status:,
        generate_model: 'gpt-image-1.5', ip_hash:, created_at:, updated_at: created_at }
    end
    ImageGenerate.insert_all(rows)
  end

  describe '.hash_ip' do
    it '同じ IP アドレスからは同じ値、違う IP アドレスからは違う値になり、元の IP アドレスを含まない' do
      expect(described_class.hash_ip('203.0.113.5')).to eq(ip_hash)
      expect(described_class.hash_ip('203.0.113.6')).not_to eq(ip_hash)
      expect(ip_hash).not_to include('203.0.113.5')
    end
  end

  describe '.reached' do
    context 'ゲスト（IP アドレスごとに 1 日 3 回）' do
      it '同じ IP アドレスで 2 回までなら、まだ作れる' do
        create_records(2, user: guest, ip_hash:)
        expect(described_class.reached(user: guest, ip_hash:)).to be_nil
      end

      it '同じ IP アドレスで 3 回作ると、上限に達する' do
        create_records(3, user: guest, ip_hash:)
        expect(described_class.reached(user: guest, ip_hash:)).to eq(:guest)
      end

      it '違う IP アドレスのゲストは、まだ作れる' do
        create_records(3, user: guest, ip_hash:)
        expect(described_class.reached(user: guest, ip_hash: described_class.hash_ip('203.0.113.6'))).to be_nil
      end

      it '生成中の記録は、回数に数える（連打や同時の依頼で上限を超えないように）' do
        create_records(3, user: guest, ip_hash:, http_status: ImageGenerate::PROCESSING_STATUS)
        expect(described_class.reached(user: guest, ip_hash:)).to eq(:guest)
      end
    end

    context '失敗した生成（#59）' do
      it 'Azure の安全チェックやエラーで失敗した生成は、回数に数えない' do
        create_records(2, user: guest, ip_hash:, http_status: 400)
        create_records(2, user: guest, ip_hash:, http_status: 500)
        create_records(2, user: guest, ip_hash:)
        expect(described_class.reached(user: guest, ip_hash:)).to be_nil
      end
    end

    context 'ログインしているユーザー（1 人 1 日 10 回）' do
      it '9 回までなら、まだ作れる' do
        create_records(9, user:)
        expect(described_class.reached(user:, ip_hash:)).to be_nil
      end

      it '10 回作ると、上限に達する' do
        create_records(10, user:)
        expect(described_class.reached(user:, ip_hash:)).to eq(:user)
      end

      it '管理者は、10 回を超えても作れる' do
        admin = FactoryBot.create(:user, admin: true)
        create_records(10, user: admin)
        expect(described_class.reached(user: admin, ip_hash:)).to be_nil
      end
    end

    context 'サイト全体（1 日 50 枚）' do
      it '全員で 50 枚作ると、管理者も含めて上限に達する' do
        create_records(50, user: FactoryBot.create(:user))
        expect(described_class.reached(user:, ip_hash:)).to eq(:site)
        expect(described_class.reached(user: FactoryBot.create(:user, admin: true), ip_hash:)).to eq(:site)
      end
    end

    context '日付の切り替わり' do
      it '日本時間の 0 時を過ぎると、前の日の回数は数えない' do
        travel_to Time.zone.parse('2026-12-05 23:59:00') do
          create_records(3, user: guest, ip_hash:)
          create_records(50, user:)
        end
        travel_to Time.zone.parse('2026-12-06 00:00:30') do
          expect(described_class.reached(user: guest, ip_hash:)).to be_nil
        end
      end

      it '日本時間の 0 時より前なら、同じ日として数える' do
        travel_to Time.zone.parse('2026-12-05 00:00:30') do
          create_records(3, user: guest, ip_hash:)
        end
        travel_to Time.zone.parse('2026-12-05 23:59:00') do
          expect(described_class.reached(user: guest, ip_hash:)).to eq(:guest)
        end
      end
    end
  end
end
