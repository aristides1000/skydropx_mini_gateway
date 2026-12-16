# frozen_string_literal: true

FactoryBot.define do
  factory :tracking_event do
    shipment { nil }
    external_event_id { 'MyString' }
    status { 'MyString' }
    description { 'MyString' }
    occurred_at { '2026-12-15 18:59:05' }
    raw_payload { '' }
  end
end
