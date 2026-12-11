class Province < ApplicationRecord
  has_many :users, dependent: :nullify
  has_many :orders, dependent: :restrict_with_exception

  validates :name, presence: true, uniqueness: true
  validates :code, presence: true, uniqueness: true
  validates :gst_rate, :pst_rate, :hst_rate,
            presence: true,
            numericality: { greater_than_or_equal_to: 0 }

  def self.ransackable_attributes(_auth_object = nil)
    %w[id name code gst_rate pst_rate hst_rate created_at updated_at]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[users orders]
  end
end
