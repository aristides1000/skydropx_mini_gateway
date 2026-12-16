# frozen_string_literal: true

module Api
  module V1
    class ShipmentsController < ApplicationController
      def index
        shipments = Shipment.includes(:tracking_events).order(created_at: :desc).limit(50)
        render json: shipments.as_json(include: :tracking_events), status: :ok
      end

      def create
        quote = Quote.find_by(id: shipment_params[:quote_id])
        return render json: { error: 'quote_not_found' }, status: :not_found if quote.nil?

        selected_rate = quote.rates_payload.find { |r| r['carrier'] == shipment_params[:carrier] }
        if selected_rate.nil?
          return render json: { error: 'carrier_rate_not_available' },
                        status: :unprocessable_content
        end

        shipment = Shipment.create!(
          quote: quote,
          carrier: selected_rate['carrier'],
          service_level: selected_rate['service_level'],
          price: selected_rate['price'],
          recipient_email: shipment_params[:recipient_email],
          tracking_number: "SKY-#{SecureRandom.hex(5).upcase}"
        )

        render json: shipment, status: :created
      end

      private

      def shipment_params
        params.expect(shipment: %i[quote_id carrier recipient_email])
      end
    end
  end
end
