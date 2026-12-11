class Product < ApplicationRecord
  belongs_to :category

  # Attach product image and define scaled variants for different views
  has_one_attached :image do |attachable|
    attachable.variant :thumb, resize_to_limit: [ 150, 150 ]
    attachable.variant :medium, resize_to_limit: [ 500, 500 ]
  end

  # Ensure core product attributes and numeric values are valid
  validates :name, :description, :price, :stock, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }
  validates :stock, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :on_sale, inclusion: { in: [ true, false ] }

  # Common query scopes for storefront filtering
  scope :on_sale, -> { where(on_sale: true) }
  scope :new_products, -> { where("created_at >= ?", 3.days.ago) }

  # Allow listed attributes for ActiveAdmin / Ransack search
  def self.ransackable_attributes(_auth_object = nil)
    %w[id name description price stock on_sale category_id created_at updated_at]
  end

  # Allow listed associations for ActiveAdmin / Ransack search
  def self.ransackable_associations(_auth_object = nil)
    %w[category image_attachment image_blob]
  end
end
