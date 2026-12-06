# ハンバーガーメニューを開け閉めする（システムテスト用）
# メニューは 0.4 秒かけて横から滑り込む（hamburger.css の transition）。動いている途中にスイッチなどを押すと、
# 押し損ねることがある（CI で効果音の OFF が押し損ねて落ちた）。開き切る・閉じ切るまで待ってから次に進む
module MenuHelpers
  def open_menu
    find('#js-hamburger').click
    wait_for_menu { |left, _right| left.zero? }
  end

  def close_menu
    find('#js-hamburger').click
    wait_for_menu { |_left, right| right <= 0 }
  end

  private

  def wait_for_menu
    Timeout.timeout(Capybara.default_max_wait_time) do
      loop do
        rect = page.evaluate_script(<<~JS)
          (() => { const r = document.querySelector('.js-nav-area').getBoundingClientRect(); return [r.left, r.right]; })()
        JS
        break if yield(*rect)

        sleep 0.05
      end
    end
  end
end

RSpec.configure do |config|
  config.include MenuHelpers, type: :system
end
