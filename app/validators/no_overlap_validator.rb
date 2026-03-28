class NoOverlapValidator < ActiveModel::Validator
  def validate(record)
    return if record.room_id.blank? || record.starts_at.blank? || record.ends_at.blank?

    record.room.with_lock do
      if Reservation.overlapping(record.room_id, record.starts_at, record.ends_at, exclude_id: record.id).exists?
        record.errors.add(:base, 'overlaps with an existing reservation for this room')
      end
    end
  end
end
