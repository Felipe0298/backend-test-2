require 'rails_helper'

RSpec.describe Reservation, type: :model do
  describe 'associations' do
    it { should belong_to(:room) }
    it { should belong_to(:user) }
  end

  describe 'validations' do
    it { should validate_presence_of(:title) }
    it { should validate_presence_of(:starts_at) }
    it { should validate_presence_of(:ends_at) }

    describe 'ends_at must be after starts_at' do
      it 'is invalid when ends_at is before starts_at' do
        reservation = build(:reservation, starts_at: 2.hours.from_now, ends_at: 1.hour.from_now)
        expect(reservation).not_to be_valid
        expect(reservation.errors[:ends_at]).to include('must be after start time')
      end

      it 'is invalid when ends_at equals starts_at' do
        time = 2.hours.from_now
        reservation = build(:reservation, starts_at: time, ends_at: time)
        expect(reservation).not_to be_valid
        expect(reservation.errors[:ends_at]).to include('must be after start time')
      end

      it 'is valid when ends_at is after starts_at' do
        monday = Time.zone.now.next_occurring(:monday)
        reservation = build(:reservation,
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11))
        expect(reservation).to be_valid
      end
    end
  end

  describe '.active' do
    it 'returns only non-cancelled reservations' do
      active = create(:reservation)
      _cancelled = create(:reservation, :cancelled)

      expect(Reservation.active).to eq([active])
    end
  end

  describe '.overlapping' do
    let(:room) { create(:room) }
    let(:other_room) { create(:room) }
    let(:monday) { Time.zone.now.next_occurring(:monday) }

    let!(:existing) do
      create(:reservation,
        room: room,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 12))
    end

    it 'returns reservation that fully contains the proposed time' do
      result = Reservation.overlapping(room.id, monday.change(hour: 10, min: 30), monday.change(hour: 11, min: 30))
      expect(result).to include(existing)
    end

    it 'returns reservation fully contained by proposed time' do
      result = Reservation.overlapping(room.id, monday.change(hour: 9), monday.change(hour: 13))
      expect(result).to include(existing)
    end

    it 'returns reservation that overlaps at the start' do
      result = Reservation.overlapping(room.id, monday.change(hour: 9), monday.change(hour: 11))
      expect(result).to include(existing)
    end

    it 'returns reservation that overlaps at the end' do
      result = Reservation.overlapping(room.id, monday.change(hour: 11), monday.change(hour: 13))
      expect(result).to include(existing)
    end

    it 'does not return reservation in a different room' do
      result = Reservation.overlapping(other_room.id, monday.change(hour: 10), monday.change(hour: 12))
      expect(result).to be_empty
    end

    it 'does not return cancelled reservations' do
      existing.update_column(:cancelled_at, Time.zone.now)
      result = Reservation.overlapping(room.id, monday.change(hour: 10), monday.change(hour: 12))
      expect(result).to be_empty
    end

    it 'does not return adjacent reservations (touching boundaries)' do
      result = Reservation.overlapping(room.id, monday.change(hour: 12), monday.change(hour: 13))
      expect(result).to be_empty
    end

    it 'excludes a reservation by id' do
      result = Reservation.overlapping(room.id, monday.change(hour: 10), monday.change(hour: 12), exclude_id: existing.id)
      expect(result).to be_empty
    end
  end

  describe 'BR1: no overlapping reservations' do
    let(:room) { create(:room) }
    let(:other_room) { create(:room) }
    let(:monday) { Time.zone.now.next_occurring(:monday) }

    before do
      create(:reservation,
        room: room,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 12))
    end

    it 'is valid when no conflict exists' do
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 12),
        ends_at: monday.change(hour: 13))
      expect(reservation).to be_valid
    end

    it 'is invalid with exact same time and room' do
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 12))
      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('overlaps with an existing reservation for this room')
    end

    it 'is invalid with partial overlap at start' do
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 9),
        ends_at: monday.change(hour: 11))
      expect(reservation).not_to be_valid
    end

    it 'is invalid with partial overlap at end' do
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 11),
        ends_at: monday.change(hour: 13))
      expect(reservation).not_to be_valid
    end

    it 'is invalid when new reservation fully contains existing' do
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 9),
        ends_at: monday.change(hour: 13))
      expect(reservation).not_to be_valid
    end

    it 'is invalid when existing fully contains new' do
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 10, min: 30),
        ends_at: monday.change(hour: 11, min: 30))
      expect(reservation).not_to be_valid
    end

    it 'is valid with same time in different room' do
      reservation = build(:reservation, room: other_room,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 12))
      expect(reservation).to be_valid
    end

    it 'is valid when existing reservation is cancelled' do
      Reservation.first.update_column(:cancelled_at, Time.zone.now)
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 12))
      expect(reservation).to be_valid
    end

    it 'is valid with adjacent reservations (touching boundaries)' do
      reservation = build(:reservation, room: room,
        starts_at: monday.change(hour: 12),
        ends_at: monday.change(hour: 13))
      expect(reservation).to be_valid
    end
  end

  describe 'BR2: maximum duration' do
    let(:monday) { Time.zone.now.next_occurring(:monday) }

    it 'is valid with exactly 4 hours' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 14))
      expect(reservation).to be_valid
    end

    it 'is valid with less than 4 hours' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 11))
      expect(reservation).to be_valid
    end

    it 'is invalid with more than 4 hours' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 14, min: 1))
      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('cannot last more than 4 hours')
    end

    it 'is invalid with exactly 5 hours' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 10),
        ends_at: monday.change(hour: 15))
      expect(reservation).not_to be_valid
    end
  end

  describe 'BR3: business hours only' do
    let(:monday) { Time.zone.now.next_occurring(:monday) }
    let(:saturday) { Time.zone.now.next_occurring(:saturday) }

    it 'is valid within business hours on a weekday' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 9),
        ends_at: monday.change(hour: 12))
      expect(reservation).to be_valid
    end

    it 'is invalid before 9:00 AM' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 8),
        ends_at: monday.change(hour: 10))
      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('must be within business hours (9:00 AM - 6:00 PM, Monday-Friday)')
    end

    it 'is invalid after 6:00 PM' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 17),
        ends_at: monday.change(hour: 19))
      expect(reservation).not_to be_valid
    end

    it 'is invalid on weekends' do
      reservation = build(:reservation,
        starts_at: saturday.change(hour: 10),
        ends_at: saturday.change(hour: 11))
      expect(reservation).not_to be_valid
    end

    it 'is valid at exact opening boundary (9:00)' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 9),
        ends_at: monday.change(hour: 10))
      expect(reservation).to be_valid
    end

    it 'is valid at exact closing boundary (ends at 18:00)' do
      reservation = build(:reservation,
        starts_at: monday.change(hour: 17),
        ends_at: monday.change(hour: 18))
      expect(reservation).to be_valid
    end
  end

  describe 'BR4: capacity restriction by user' do
    let(:monday) { Time.zone.now.next_occurring(:monday) }
    let(:large_room) { create(:room, capacity: 20) }
    let(:small_room) { create(:room, capacity: 5) }

    it 'is valid when regular user books room within their capacity' do
      user = create(:user, max_capacity_allowed: 10)
      reservation = build(:reservation, user: user, room: small_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      expect(reservation).to be_valid
    end

    it 'is valid when regular user books room at exact capacity limit' do
      user = create(:user, max_capacity_allowed: 20)
      reservation = build(:reservation, user: user, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      expect(reservation).to be_valid
    end

    it 'is invalid when regular user books room exceeding their capacity' do
      user = create(:user, max_capacity_allowed: 5)
      reservation = build(:reservation, user: user, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('room capacity (20) exceeds your allowed limit (5)')
    end

    it 'is valid when admin books any room regardless of capacity' do
      admin = create(:user, :admin, max_capacity_allowed: 5)
      reservation = build(:reservation, user: admin, room: large_room,
        starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      expect(reservation).to be_valid
    end
  end

  describe 'BR5: active reservation limit' do
    let(:user) { create(:user) }
    let(:monday) { Time.zone.now.next_occurring(:monday) }

    def create_future_reservation(user, hour)
      room = create(:room)
      create(:reservation, user: user, room: room,
        starts_at: monday.change(hour: hour),
        ends_at: monday.change(hour: hour + 1))
    end

    before do
      create_future_reservation(user, 9)
      create_future_reservation(user, 10)
      create_future_reservation(user, 11)
    end

    it 'is invalid when regular user already has 3 active future reservations' do
      reservation = build(:reservation, user: user,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('cannot have more than 3 active reservations')
    end

    it 'is valid when one of the 3 is cancelled' do
      Reservation.where(user: user).first.update_column(:cancelled_at, Time.zone.now)
      reservation = build(:reservation, user: user,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      expect(reservation).to be_valid
    end

    it 'is valid when one of the 3 is in the past' do
      past_monday = monday - 7.days
      Reservation.where(user: user).first.update_columns(
        starts_at: past_monday.change(hour: 10),
        ends_at: past_monday.change(hour: 11))
      reservation = build(:reservation, user: user,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      expect(reservation).to be_valid
    end

    it 'is valid for admin with more than 3 active reservations' do
      admin = create(:user, :admin)
      3.times { |i| create_future_reservation(admin, 9 + i) }
      reservation = build(:reservation, user: admin,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      expect(reservation).to be_valid
    end
  end

  describe 'BR6: advance cancellation' do
    let(:monday_9am) { Time.zone.now.next_occurring(:monday).change(hour: 9) }

    around { |example| travel_to(monday_9am) { example.run } }

    it 'cancels successfully when more than 60 minutes until start' do
      reservation = create(:reservation,
        starts_at: monday_9am + 2.hours,
        ends_at: monday_9am + 3.hours)
      result = reservation.cancel!

      expect(result).to be true
      expect(reservation.reload.cancelled_at).to be_present
    end

    it 'fails when less than 60 minutes until start' do
      reservation = create(:reservation,
        starts_at: monday_9am + 30.minutes,
        ends_at: monday_9am + 90.minutes)
      result = reservation.cancel!

      expect(result).to be false
      expect(reservation.errors[:base]).to include('can only be cancelled more than 60 minutes before start time')
      expect(reservation.reload.cancelled_at).to be_nil
    end

    it 'fails when exactly 60 minutes until start' do
      reservation = create(:reservation,
        starts_at: monday_9am + 60.minutes,
        ends_at: monday_9am + 2.hours)
      result = reservation.cancel!

      expect(result).to be false
      expect(reservation.reload.cancelled_at).to be_nil
    end

    it 'fails when already cancelled' do
      reservation = create(:reservation, :cancelled)
      result = reservation.cancel!

      expect(result).to be false
      expect(reservation.errors[:base]).to include('is already cancelled')
    end
  end
end
