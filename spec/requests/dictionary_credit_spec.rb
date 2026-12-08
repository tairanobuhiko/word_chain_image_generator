require 'rails_helper'

# しりとりのことばを確かめる辞書（#113、#124）の出典を、利用規約のページに書く
# JMdict は、使うサイトに出典と、EDRDG のサイト・決まりへのリンクを書く決まり（https://www.edrdg.org/edrdg/licence.html）
RSpec.describe '使っている辞書の出典', type: :request do
  before { get games_term_of_service_path }

  it 'JMdict の出典と、EDRDG・決まり・JMdict のページへのリンクがある' do
    expect(response.body).to include('JMdict')
    expect(response.body).to include('Electronic Dictionary Research and Development Group')
    expect(response.body).to include('href="https://www.edrdg.org/"')
    expect(response.body).to include('href="https://www.edrdg.org/edrdg/licence.html"')
    expect(response.body).to include('href="https://www.edrdg.org/wiki/index.php/JMdict-EDICT_Dictionary_Project"')
  end

  it 'SudachiDict と IPAdic の出典と、決まりがある' do
    expect(response.body).to include('href="https://github.com/WorksApplications/SudachiDict"')
    expect(response.body).to include('Apache License 2.0')
    expect(response.body).to include('IPAdic')
    expect(response.body).to include('Nara Institute of Science and Technology')
  end
end
