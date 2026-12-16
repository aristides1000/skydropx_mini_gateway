# frozen_string_literal: true

class ProcessTrackingEventJob < ApplicationJob
  queue_as :default
  retry_on StandardError, wait: :polynomially_longer, attempts: 5

  def perform(tracking_event_id)
    event = TrackingEvent.includes(:shipment).find_by(id: tracking_event_id)
    return if event.nil?

    shipment = event.shipment
    return unless Shipment::ALLOWED_STATUSES.include?(event.status)

    ActiveRecord::Base.transaction do
      shipment.update!(status: event.status)
    end

    ShipmentMailer.status_updated(shipment, event).deliver_later
  end
end
