# frozen_string_literal: true

module Quoting
  class ConcurrentQuoter
    VOLUMETRIC_DIVISOR = BigDecimal('5000')

    def initialize(adapters: default_adapters)
      @adapters = adapters
    end

    def call(origin_zip:, destination_zip:, length_cm:, width_cm:, height_cm:, weight_kg:, sort_by: 'cheapest')
      return nil if origin_zip.blank? || destination_zip.blank?

      physical_weight = BigDecimal(weight_kg.to_s)
      volume_cm3 = BigDecimal(length_cm.to_s) * BigDecimal(width_cm.to_s) * BigDecimal(height_cm.to_s)
      volumetric_weight = volume_cm3 / VOLUMETRIC_DIVISOR
      billable_weight = [physical_weight, volumetric_weight].max.round(2)

      # FAN-OUT: dispara un hilo concurrente por paquetería (libera GVL en I/O de red)
      threads = @adapters.map do |adapter|
        Thread.new do
          adapter.fetch_rate(
            origin_zip: origin_zip,
            destination_zip: destination_zip,
            billable_weight_kg: billable_weight.to_f
          )
        end
      end

      # FAN-IN: recolecta respuestas válidas descartando timeouts/errores (nil)
      rates = threads.filter_map(&:value)
      sorted_rates = sort_rates(rates, sort_by)

      Quote.create!(
        origin_zip: origin_zip,
        destination_zip: destination_zip,
        weight_kg: physical_weight,
        volumetric_weight_kg: volumetric_weight.round(2),
        billable_weight_kg: billable_weight,
        rates_payload: sorted_rates
      )
    end

    private

    def default_adapters
      [
        Carriers::EstafetaAdapter.new,
        Carriers::FedexAdapter.new,
        Carriers::DhlAdapter.new
      ]
    end

    def sort_rates(rates, sort_by)
      case sort_by.to_s
      when 'fastest'
        rates.sort_by { |r| [r[:estimated_days], r[:price]] }
      else
        rates.sort_by { |r| [r[:price], r[:estimated_days]] }
      end
    end
  end
end
