class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  belongs_to :province, optional: true
  has_many :orders, dependent: :destroy

  validates :name, :address, :city, :postal_code, presence: true

  def self.ransackable_attributes(_auth_object = nil)
    %w[id name email address city postal_code province_id created_at updated_at]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[province orders]
  end
end
