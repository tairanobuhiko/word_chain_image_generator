# 「ん」で終わったときのゲーム終了のポップアップの中を操作する（システムテスト用）
# ポップアップの中身は、大きさ 0 から 0.1 秒待って 0.1 秒かけてふくらむ（style.css の popUp）。ふくらむ途中にボタンを押すと、
# 押し損ねることがある（CI で「画像生成」を押し損ね、画像生成の依頼が送られずに落ちた）。ふくらみ終わるまで待ってから操作する
module GameOverHelpers
  def within_game_over_popup(&)
    Timeout.timeout(Capybara.default_max_wait_time) do
      sleep 0.05 until popup_fully_shown?
    end
    within('#game-over-content', &)
  end

  private

  def popup_fully_shown?
    page.evaluate_script(<<~JS)
      (() => {
        const content = document.getElementById('game-over-content');
        const transform = getComputedStyle(content).transform;
        return content.offsetParent !== null && (transform === 'none' || transform === 'matrix(1, 0, 0, 1, 0, 0)');
      })()
    JS
  end
end

RSpec.configure do |config|
  config.include GameOverHelpers, type: :system
end
