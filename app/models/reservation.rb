class Reservation < ApplicationRecord
  belongs_to :room
  belongs_to :user

  validates :title, presence: true
  validates :starts_at, presence: true
  validates :ends_at, presence: true
  validate :ends_at_after_starts_at
  validates_with NoOverlapValidator
  validates_with MaxDurationValidator
  validates_with BusinessHoursValidator
  validates_with CapacityRestrictionValidator
  validates_with ActiveReservationLimitValidator

  scope :active, -> { where(cancelled_at: nil) }

  CANCELLATION_WINDOW = 60.minutes

  def cancel!
    if cancelled_at.present?
      errors.add(:base, 'is already cancelled')
      return false
    end

    if starts_at - Time.zone.now <= CANCELLATION_WINDOW
      errors.add(:base, 'can only be cancelled more than 60 minutes before start time')
      return false
    end

    update!(cancelled_at: Time.zone.now)
    true
  end

  scope :overlapping, ->(room_id, starts_at, ends_at, exclude_id: nil) {
    active
      .where(room_id: room_id)
      .where('starts_at < ? AND ends_at > ?', ends_at, starts_at)
      .then { |scope| exclude_id ? scope.where.not(id: exclude_id) : scope }
  }

  private

  def ends_at_after_starts_at
    return if starts_at.blank? || ends_at.blank?

    if ends_at <= starts_at
      errors.add(:ends_at, 'must be after start time')
    end
  end
end
