# しりとりのスコア（#5）。画面から打った記録を受け取り、点数を計算して返す
# ログインしている人の分だけ保存する（ゲストは全員で 1 つのユーザーなので、人ごとの履歴にならない）
class ScoresController < ApplicationController
  MAX_WORD_SECONDS = 3600 # 1 単語に 1 時間より長くはかからない
  MAX_MISS_COUNT = 1000

  def create
    metrics = score_metrics
    return render json: { error: 'スコアの記録が正しくありません' }, status: :bad_request unless metrics

    saved = current_user.present?
    Score.record(user: current_user, **metrics) if saved
    render json: Score.calculate(**metrics).except(:fast_word_count).merge(saved:, guest: !saved)
  end

  private

  # 打った記録を確かめて返す。正しくなければ nil
  def score_metrics
    word_count, char_count, miss_count = params.values_at(:word_count, :char_count, :miss_count)
    word_seconds = params[:word_seconds]
    return unless [word_count, char_count, miss_count].all?(Integer) && word_seconds.is_a?(Array)
    return unless valid_counts?(word_count, char_count, miss_count) && valid_seconds?(word_seconds, word_count)

    { word_count:, char_count:, word_seconds:, miss_count: }
  end

  # 単語の数と文字の数は、しりとりの決まり（GamesController の単語の数と長さの上限）を超えない
  def valid_counts?(word_count, char_count, miss_count)
    word_count.between?(1, GamesController::MAX_WORDS) &&
      char_count.between?(word_count, word_count * GamesController::MAX_WORD_LENGTH) &&
      miss_count.between?(0, MAX_MISS_COUNT)
  end

  # 単語ごとの秒数は、分かった単語の分だけ送られてくる（単語の数より多くはない）
  # Rails は受け取った配列の中の null を取り除く（deep munge）ので、分からない単語は数に入らない
  def valid_seconds?(word_seconds, word_count)
    word_seconds.size <= word_count &&
      word_seconds.all? { |seconds| seconds.is_a?(Integer) && seconds.between?(0, MAX_WORD_SECONDS) }
  end
end
