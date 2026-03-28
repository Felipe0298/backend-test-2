class ActiveReservationLimitValidator < ActiveModel::Validator
  MAX_ACTIVE_RESERVATIONS = 3

  def validate(record)
    return if record.user.blank?
    return if record.user.is_admin?

    active_count = Reservation.active
      .where(user_id: record.user_id)
      .where('starts_at > ?', Time.zone.now)
      .then { |scope| record.persisted? ? scope.where.not(id: record.id) : scope }
      .count

    if active_count >= MAX_ACTIVE_RESERVATIONS
      record.errors.add(:base, "cannot have more than #{MAX_ACTIVE_RESERVATIONS} active reservations")
    end
  end
end
