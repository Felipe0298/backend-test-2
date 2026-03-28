require 'rails_helper'

RSpec.describe CapacityRestrictionValidator do
  subject(:validator) { described_class.new }

  let(:monday) { Time.zone.now.next_occurring(:monday) }
  let(:large_room) { create(:room, capacity: 20) }
  let(:small_room) { create(:room, capacity: 5) }

  describe '#validate' do
    it 'adds error with capacity details when regular user exceeds capacity' do
      user = create(:user, max_capacity_allowed: 5)
      record = build(:reservation, user: user, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      validator.validate(record)

      expect(record.errors[:base]).to include('room capacity (20) exceeds your allowed limit (5)')
    end

    it 'does not add error when regular user is within capacity' do
      user = create(:user, max_capacity_allowed: 10)
      record = build(:reservation, user: user, room: small_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error when regular user is at exact capacity limit' do
      user = create(:user, max_capacity_allowed: 20)
      record = build(:reservation, user: user, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error for admin user regardless of capacity' do
      admin = create(:user, :admin, max_capacity_allowed: 5)
      record = build(:reservation, user: admin, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'skips validation when user is blank' do
      record = build(:reservation, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      record.user = nil
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'skips validation when room is blank' do
      user = create(:user, max_capacity_allowed: 5)
      record = build(:reservation, user: user,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      record.room = nil
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'handles nil max_capacity_allowed without error' do
      user = create(:user, max_capacity_allowed: nil)
      record = build(:reservation, user: user, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      validator.validate(record)

      expect(record.errors[:base]).to include(/exceeds your allowed limit/)
    end
  end
end
