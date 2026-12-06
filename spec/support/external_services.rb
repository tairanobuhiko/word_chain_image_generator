# 外部サービス（翻訳・不適切語チェック・短縮 URL）は、リクエストとシステムのテストではいつも差しかえる（#79）
# 本物を呼ぶと、外部サービスの速さや止まり具合で、テストの時間と結果が変わるため
# 別の動き（例: 不適切語チェックが失敗する）を確かめたいときは、そのテストの中で allow し直す
module ExternalServiceStubs
  def stub_external_services
    allow(WordFilterService).to receive(:filter_words) { |words| words }
    allow(TranslationService).to receive(:translate).and_return('squirrel')
    allow(TinyUrlService).to receive(:shorten) { |url| url }
  end
end

RSpec.configure do |config|
  config.include ExternalServiceStubs
  %i[request system].each do |type|
    config.before(type:) { stub_external_services }
  end
end
