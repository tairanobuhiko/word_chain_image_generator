require 'rails_helper'

RSpec.describe '指のガイドの割り当て', type: :request do
  # ホームポジション（左手の人差し指が F、右手の人差し指が J）を基準にした、キーと指の割り当て（#66）
  let(:expected_fingers) do
    {
      'left-pinky' => %w[1 q a z shift],
      'left-ring' => %w[2 w s x],
      'left-middle' => %w[3 e d c],
      'left-index' => %w[4 5 r t f g v b],
      'right-index' => %w[6 7 y u h j n m],
      'right-middle' => %w[8 i k ,],
      'right-ring' => %w[9 o l .],
      'right-pinky' => %w[0 - = p [ ] \\ ; : / backspace enter shift],
      'thumb' => %w[space]
    }
  end

  before do
    get games_index_path
  end

  let(:keys) { Nokogiri::HTML(response.body).css('#keyboard-layout .key') }

  it '画面のキーボードのすべてのキーに、押す指が書いてある' do
    expect(keys).not_to be_empty
    expect(keys.map { |key| key['data-finger'] }).to all(be_present)
  end

  it 'キーごとの指が、ホームポジションを基準にした割り当てと同じになる' do
    actual = keys.group_by { |key| key['data-finger'] }.transform_values { |group| group.map { |key| key['data-key'] } }
    expect(actual.transform_values(&:sort)).to eq(expected_fingers.transform_values(&:sort))
  end

  it '左の shift は左手の小指、右の shift は右手の小指で押す' do
    shifts = keys.select { |key| key['data-key'] == 'shift' }
    expect(shifts.map { |key| key['data-finger'] }).to eq %w[left-pinky right-pinky]
  end

  it '手の絵に、左右の指 8 本と親指がある' do
    fingers = Nokogiri::HTML(response.body).css('#finger-guide [data-finger]').map { |finger| finger['data-finger'] }
    expect(fingers.uniq.sort).to eq expected_fingers.keys.sort
  end

  it '指の長さは、中指がいちばん長く、小指がいちばん短い' do
    heights = Nokogiri::HTML(response.body).css('#finger-guide .finger-guide-hand--left [data-finger]')
                      .to_h { |finger| [finger['data-finger'], finger['height'].to_f] }
    expect(heights['left-middle']).to be > heights['left-ring']
    expect(heights['left-middle']).to be > heights['left-index']
    expect([heights['left-ring'], heights['left-index']].min).to be > heights['left-pinky']
  end
end
