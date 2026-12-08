# 単語を足すたびに、辞書にあることばかを返す（#113）
class WordsController < ApplicationController
  def check
    render json: { exists: WordDictionary.include?(params[:word]) }
  end
end
