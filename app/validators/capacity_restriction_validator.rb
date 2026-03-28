class CapacityRestrictionValidator < ActiveModel::Validator
  def validate(record)
    return if record.user.blank? || record.room.blank?
    return if record.user.is_admin?

    max_allowed = record.user.max_capacity_allowed || 0

    if record.room.capacity > max_allowed
      record.errors.add(:base, "room capacity (#{record.room.capacity}) exceeds your allowed limit (#{max_allowed})")
    end
  end
end
