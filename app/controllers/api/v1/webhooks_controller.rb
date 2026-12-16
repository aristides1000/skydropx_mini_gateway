# frozen_string_literal: true

module Api
  module V1
    class WebhooksController < ApplicationController
      def tracking
        return render json: { error: 'invalid_signature' }, status: :unauthorized unless valid_signature?

        payload = JSON.parse(request.raw_post)
        shipment = Shipment.find_by(tracking_number: payload['tracking_number'])
        return render json: { error: 'shipment_not_found' }, status: :not_found if shipment.nil?

        process_event(shipment, payload)
      rescue JSON::ParserError, KeyError => e
        render json: { error: 'malformed_payload', detail: e.message }, status: :bad_request
      end

      private

      def valid_signature?
        Security::HmacVerifier.valid?(
          raw_body: request.raw_post,
          signature_header: request.headers['X-Webhook-Signature']
        )
      end

      def process_event(shipment, payload)
        event_id = payload.fetch('event_id')
        if TrackingEvent.exists?(external_event_id: event_id)
          return render json: { status: 'already_processed' },
                        status: :ok
        end

        event = TrackingEvent.create!(
          shipment: shipment,
          external_event_id: event_id,
          status: payload.fetch('status'),
          description: payload['description'],
          occurred_at: payload['occurred_at'] || Time.current,
          raw_payload: payload
        )

        ProcessTrackingEventJob.perform_later(event.id)
        render json: { status: 'accepted', event_id: event.external_event_id }, status: :accepted
      rescue ActiveRecord::RecordNotUnique
        render json: { status: 'already_processed' }, status: :ok
      end
    end
  end
end
