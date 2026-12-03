require 'httparty'
require 'base64'

class GptImageService
  ENDPOINT = ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')
  HEADERS = {
    'api-key' => ENV.fetch('AZURE_OPENAI_IMAGE_API_KEY'),
    'Content-Type' => 'application/json'
  }.freeze
  TIMEOUT_SECONDS = 120

  def self.query(prompt)
    payload = {
      prompt:,
      n: 1,
      size: '1024x1024',
      quality: 'medium',
      output_format: 'jpeg'
    }

    begin
      response = HTTParty.post(ENDPOINT, body: payload.to_json, headers: HEADERS, timeout: TIMEOUT_SECONDS)
      if response.code == 200
        data = response.parsed_response.is_a?(Hash) ? response.parsed_response['data'] : nil
        if data.is_a?(Array) && data.first.is_a?(Hash) && data.first['b64_json']
          image_bytes = Base64.decode64(data.first['b64_json'])
          [image_bytes, response.code]
        else
          # API が 200 で返したがレスポンス構造が想定と異なる（コンテンツフィルタ等）
          Rails.logger.error("GPT-Image: 200 だが想定外のレスポンス: #{response.body.to_s[0, 500]}")
          ['', 500]
        end
      elsif response.code == 429
        Rails.logger.warn('GPT-Image 1.5 のレート制限に達しました。')
        ['', response.code]
      else
        Rails.logger.error("GPT-Image API error: #{response.code} - #{response.body}")
        ['', response.code]
      end
    rescue Net::ReadTimeout, Net::OpenTimeout, HTTParty::Error => e
      Rails.logger.error("GPT-Image API エラー: #{e.message}")
      ['', 500]
    rescue StandardError => e
      Rails.logger.error("GPT-Image 予期しないエラー: #{e.class}: #{e.message}")
      ['', 500]
    end
  end
end
