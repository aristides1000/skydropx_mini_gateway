# frozen_string_literal: true

class Quote < ApplicationRecord
  has_many :shipments, dependent: :restrict_with_error

  validates :origin_zip, :destination_zip, presence: true
  validates :weight_kg, :volumetric_weight_kg, :billable_weight_kg,
            numericality: { greater_than: 0 }
end
