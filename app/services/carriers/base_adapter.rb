# frozen_string_literal: true

module Carriers
  class BaseAdapter
    OPEN_TIMEOUT = 2
    READ_TIMEOUT = 3

    def fetch_rate(origin_zip:, destination_zip:, billable_weight_kg:)
      raise NotImplementedError
    end

    protected

    def http_client(base_url)
      Faraday.new(url: base_url) do |f|
        f.options.open_timeout = OPEN_TIMEOUT
        f.options.timeout = READ_TIMEOUT
        f.request :json
        f.response :json
      end
    end

    def safe_request(carrier_name)
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      result = yield
      log_carrier_call(carrier_name, 'ok', started_at)
      result
    rescue Faraday::TimeoutError, Faraday::ConnectionFailed, Faraday::ClientError => e
      log_carrier_call(carrier_name, 'error', started_at, e.class.name)
      nil
    end

    private

    def log_carrier_call(carrier, status, started_at, error_class = nil)
      duration_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round(2)
      Rails.logger.info({
        event: 'carrier_quote_call',
        request_id: Current.request_id,
        carrier: carrier,
        status: status,
        duration_ms: duration_ms,
        error: error_class
      }.compact.to_json)
    end
  end
end
