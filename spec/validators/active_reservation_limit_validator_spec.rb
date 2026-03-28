require 'rails_helper'

RSpec.describe ActiveReservationLimitValidator do
  subject(:validator) { described_class.new }

  let(:user) { create(:user) }
  let(:monday) { Time.zone.now.next_occurring(:monday) }

  def create_future_reservation(user, hour)
    room = create(:room)
    create(:reservation, user: user, room: room,
      starts_at: monday.change(hour: hour),
      ends_at: monday.change(hour: hour + 1))
  end

  describe '#validate' do
    before do
      3.times { |i| create_future_reservation(user, 9 + i) }
    end

    it 'adds error when regular user has 3 active future reservations' do
      record = build(:reservation, user: user,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      validator.validate(record)

      expect(record.errors[:base]).to include('cannot have more than 3 active reservations')
    end

    it 'does not add error when user has fewer than 3' do
      Reservation.where(user: user).first.update_column(:cancelled_at, Time.zone.now)
      record = build(:reservation, user: user,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error for admin' do
      admin = create(:user, :admin)
      3.times { |i| create_future_reservation(admin, 9 + i) }
      record = build(:reservation, user: admin,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not count past reservations' do
      past_monday = monday - 7.days
      Reservation.where(user: user).first.update_columns(
        starts_at: past_monday.change(hour: 10),
        ends_at: past_monday.change(hour: 11))
      record = build(:reservation, user: user,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not count cancelled reservations' do
      Reservation.where(user: user).first.update_column(:cancelled_at, Time.zone.now)
      record = build(:reservation, user: user,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'skips validation when user is blank' do
      record = build(:reservation,
        starts_at: monday.change(hour: 14), ends_at: monday.change(hour: 15))
      record.user = nil
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end
  end
end
