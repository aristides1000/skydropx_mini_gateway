# frozen_string_literal: true

module Api
  module V1
    class QuotesController < ApplicationController
      def create
        quote = Quoting::ConcurrentQuoter.new.call(
          origin_zip: quote_params[:origin_zip],
          destination_zip: quote_params[:destination_zip],
          length_cm: quote_params[:length_cm],
          width_cm: quote_params[:width_cm],
          height_cm: quote_params[:height_cm],
          weight_kg: quote_params[:weight_kg],
          sort_by: quote_params[:sort_by]
        )

        return render json: { error: 'invalid_parameters' }, status: :unprocessable_content if quote.nil?

        render json: quote, status: :created
      end

      private

      def quote_params
        params.expect(quote: %i[origin_zip destination_zip length_cm width_cm height_cm weight_kg
                                sort_by])
      end
    end
  end
end
