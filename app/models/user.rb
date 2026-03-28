class User < ApplicationRecord
  has_many :reservations, dependent: :destroy

  attribute :is_admin, :boolean, default: false

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true
end
