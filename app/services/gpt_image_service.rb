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
          [image_bytes, response.code, nil]
        else
          # API が 200 で返したがレスポンス構造が想定と異なる（コンテンツフィルタ等）
          Rails.logger.error("GPT-Image: 200 だが想定外のレスポンス: #{response.body.to_s[0, 500]}")
          ['', 500, nil]
        end
      elsif response.code == 429
        Rails.logger.warn('GPT-Image 1.5 のレート制限に達しました。')
        ['', response.code, nil]
      else
        Rails.logger.error("GPT-Image API error: #{response.code} - #{response.body}")
        ['', response.code, error_code(response)]
      end
    rescue Net::ReadTimeout, Net::OpenTimeout, HTTParty::Error => e
      Rails.logger.error("GPT-Image API エラー: #{e.message}")
      ['', 500, nil]
    rescue StandardError => e
      Rails.logger.error("GPT-Image 予期しないエラー: #{e.class}: #{e.message}")
      ['', 500, nil]
    end
  end

  # Azure のエラー応答から、エラーの種類（例: moderation_blocked）を取り出す。JSON でなければ nil
  def self.error_code(response)
    body = response.parsed_response
    body['error']['code'] if body.is_a?(Hash) && body['error'].is_a?(Hash)
  end
  private_class_method :error_code
end
