# frozen_string_literal: true

class RequestObservabilityMiddleware
  def initialize(app)
    @app = app
  end

  def call(env)
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    Current.request_id = env['HTTP_X_REQUEST_ID'] || SecureRandom.uuid

    status, headers, body = @app.call(env)
    duration_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round(2)

    headers['X-Request-Id'] = Current.request_id
    headers['X-Response-Time-Ms'] = duration_ms.to_s

    Rails.logger.info({
      event: 'http_request_completed',
      request_id: Current.request_id,
      method: env['REQUEST_METHOD'],
      path: env['PATH_INFO'],
      status: status,
      duration_ms: duration_ms
    }.to_json)

    [status, headers, body]
  ensure
    Current.reset
  end
end
