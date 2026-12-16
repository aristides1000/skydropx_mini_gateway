# frozen_string_literal: true

module Security
  class HmacVerifier
    def self.valid?(raw_body:, signature_header:, secret: ENV.fetch('WEBHOOK_SECRET', 'skydropx_dev_secret'))
      return false if raw_body.blank? || signature_header.blank? || secret.blank?

      expected_digest = OpenSSL::HMAC.hexdigest('SHA256', secret, raw_body)
      provided_digest = signature_header.sub(/\Asha256=/, '')

      return false unless expected_digest.bytesize == provided_digest.bytesize

      ActiveSupport::SecurityUtils.secure_compare(expected_digest, provided_digest)
    end
  end
end
