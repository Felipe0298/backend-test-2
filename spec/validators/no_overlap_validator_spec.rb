require 'rails_helper'

RSpec.describe NoOverlapValidator do
  subject(:validator) { described_class.new }

  let(:room) { create(:room) }
  let(:user) { create(:user) }
  let(:monday) { Time.zone.now.next_occurring(:monday) }

  let!(:existing) do
    create(:reservation,
      room: room,
      user: user,
      starts_at: monday.change(hour: 10),
      ends_at: monday.change(hour: 12))
  end

  def build_reservation(**overrides)
    build(:reservation, room: room, user: user,
      starts_at: monday.change(hour: 10),
      ends_at: monday.change(hour: 12),
      **overrides)
  end

  describe '#validate' do
    it 'adds error when reservation overlaps with existing in same room' do
      record = build_reservation(starts_at: monday.change(hour: 11), ends_at: monday.change(hour: 13))
      validator.validate(record)

      expect(record.errors[:base]).to include('overlaps with an existing reservation for this room')
    end

    it 'adds error for exact same time slot' do
      record = build_reservation
      validator.validate(record)

      expect(record.errors[:base]).to include('overlaps with an existing reservation for this room')
    end

    it 'does not add error when no overlap exists' do
      record = build_reservation(starts_at: monday.change(hour: 12), ends_at: monday.change(hour: 13))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error for different room' do
      other_room = create(:room)
      record = build_reservation(room: other_room)
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error when existing reservation is cancelled' do
      existing.update_column(:cancelled_at, Time.zone.now)
      record = build_reservation
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'skips validation when room_id is blank' do
      record = build_reservation
      record.room_id = nil
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'skips validation when starts_at is blank' do
      record = build_reservation(starts_at: nil)
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'skips validation when ends_at is blank' do
      record = build_reservation(ends_at: nil)
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'excludes self by id when record is persisted' do
      existing.starts_at = monday.change(hour: 10, min: 30)
      validator.validate(existing)

      expect(existing.errors[:base]).to be_empty
    end

    it 'uses advisory lock to prevent race conditions' do
      record = build_reservation(starts_at: monday.change(hour: 11), ends_at: monday.change(hour: 13))

      expect(record.room).to receive(:with_lock).and_yield
      record.valid?
    end
  end
end
