class Room < ApplicationRecord
  has_many :reservations, dependent: :destroy

  attribute :has_projector, :boolean, default: false
  attribute :has_video_conference, :boolean, default: false

  validates :name, presence: true, uniqueness: true
  validates :capacity, presence: true, numericality: { greater_than: 0 }
end
