# frozen_string_literal: true

module Carriers
  class FedexAdapter < BaseAdapter
    BASE_URL = ENV.fetch('FEDEX_API_URL', 'https://api.fedex.mock')

    def fetch_rate(origin_zip:, destination_zip:, billable_weight_kg:)
      safe_request('Fedex') do
        response = http_client(BASE_URL).post('/rates', {
                                                origin: origin_zip,
                                                destination: destination_zip,
                                                weight: billable_weight_kg
                                              })
        return nil unless response.success?

        {
          carrier: 'Fedex',
          service_level: response.body.fetch('service', 'Terrestre'),
          price: BigDecimal(response.body.fetch('price').to_s).round(2).to_f,
          estimated_days: response.body.fetch('days', 5).to_i
        }
      end
    end
  end
end
