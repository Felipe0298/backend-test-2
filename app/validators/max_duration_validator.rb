class MaxDurationValidator < ActiveModel::Validator
  MAX_DURATION_HOURS = 4

  def validate(record)
    return if record.starts_at.blank? || record.ends_at.blank?
    return if record.ends_at <= record.starts_at

    if record.ends_at - record.starts_at > MAX_DURATION_HOURS.hours
      record.errors.add(:base, "cannot last more than #{MAX_DURATION_HOURS} hours")
    end
  end
end
