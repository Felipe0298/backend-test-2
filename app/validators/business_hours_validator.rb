class BusinessHoursValidator < ActiveModel::Validator
  OPENING_HOUR = 9
  CLOSING_HOUR = 18
  BUSINESS_DAYS = (1..5).freeze

  def validate(record)
    return if record.starts_at.blank? || record.ends_at.blank?
    return if record.ends_at <= record.starts_at

    unless within_business_hours?(record.starts_at) && within_business_hours?(record.ends_at, closing: true)
      record.errors.add(:base, 'must be within business hours (9:00 AM - 6:00 PM, Monday-Friday)')
    end
  end

  private

  def within_business_hours?(time, closing: false)
    return false unless BUSINESS_DAYS.cover?(time.wday)

    hour_value = time.hour + (time.min / 60.0)

    if closing
      hour_value >= OPENING_HOUR && hour_value <= CLOSING_HOUR
    else
      hour_value >= OPENING_HOUR && hour_value < CLOSING_HOUR
    end
  end
end
