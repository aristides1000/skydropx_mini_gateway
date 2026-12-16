# frozen_string_literal: true

require 'rails_helper'
require 'webmock/rspec'

RSpec.describe 'Skydropx Mini Gateway API', type: :request do
  before do
    stub_request(:post, 'https://api.estafeta.mock/rates')
      .to_return(status: 200, body: { service: 'Terrestre', price: '136.19',
                                      days: 5 }.to_json, headers: { 'Content-Type' => 'application/json' })

    stub_request(:post, 'https://api.fedex.mock/rates')
      .to_return(status: 200, body: { service: 'Standard Overnight', price: '150.30',
                                      days: 1 }.to_json, headers: { 'Content-Type' => 'application/json' })

    # Simulamos que DHL falla por Timeout: el sistema debe sobrevivir (Fan-in resiliente)
    stub_request(:post, 'https://api.dhl.mock/rates').to_timeout
  end

  describe 'POST /api/v1/quotes (Fan-out / Fan-in con tolerancia a fallos)' do
    it 'devuelve tarifas ordenadas por precio aunque una paquetería haga timeout' do
      post '/api/v1/quotes', params: {
        quote: {
          origin_zip: '44100',
          destination_zip: '64000',
          length_cm: 10,
          width_cm: 10,
          height_cm: 10,
          weight_kg: 1,
          sort_by: 'cheapest'
        }
      }, as: :json

      expect(response).to have_http_status(:created)
      body = response.parsed_body
      expect(body['rates_payload'].size).to eq(2)
      expect(body['rates_payload'].first['carrier']).to eq('Estafeta')
      expect(response.headers['X-Request-Id']).to be_present
    end
  end

  describe 'POST /api/v1/webhooks/tracking (HMAC + Idempotencia)' do
    let!(:quote) do
      Quote.create!(
        origin_zip: '44100', destination_zip: '64000',
        weight_kg: 1, volumetric_weight_kg: 0.2, billable_weight_kg: 1,
        rates_payload: [{ 'carrier' => 'Estafeta', 'service_level' => 'Terrestre', 'price' => 136.19 }]
      )
    end

    let!(:shipment) do
      Shipment.create!(
        quote: quote, carrier: 'Estafeta', service_level: 'Terrestre',
        tracking_number: 'SKY-ABC12', recipient_email: 'cliente@tienda.com', price: 136.19
      )
    end

    let(:payload) do
      {
        event_id: 'evt_unique_9001',
        tracking_number: 'SKY-ABC12',
        status: 'in_transit',
        description: 'Paquete en ruta hacia destino'
      }.to_json
    end

    let(:valid_signature) do
      "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', 'skydropx_dev_secret', payload)}"
    end

    it 'rechaza peticiones con firma HMAC inválida' do
      post '/api/v1/webhooks/tracking',
           params: payload,
           headers: { 'CONTENT_TYPE' => 'application/json', 'X-Webhook-Signature' => 'sha256=invalida' }

      expect(response).to have_http_status(:unauthorized)
    end

    it 'procesa el evento una sola vez y responde 200 OK en duplicados (idempotencia)' do
      expect do
        post '/api/v1/webhooks/tracking',
             params: payload,
             headers: { 'CONTENT_TYPE' => 'application/json', 'X-Webhook-Signature' => valid_signature }
      end.to change(TrackingEvent, :count).by(1)

      expect(response).to have_http_status(:accepted)

      # Reenvío duplicado del mismo webhook
      expect do
        post '/api/v1/webhooks/tracking',
             params: payload,
             headers: { 'CONTENT_TYPE' => 'application/json', 'X-Webhook-Signature' => valid_signature }
      end.not_to change(TrackingEvent, :count)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['status']).to eq('already_processed')
    end
  end
end
