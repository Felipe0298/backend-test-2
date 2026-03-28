require 'rails_helper'

RSpec.describe RecurringReservationService do
  let(:user) { create(:user, :admin) }
  let(:room) { create(:room) }
  let(:monday) { Time.zone.now.next_occurring(:monday) }

  describe '#call' do
    context 'weekly recurring' do
      it 'creates reservations for each week until recurring_until' do
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Weekly standup',
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11),
          recurring: 'weekly',
          recurring_until: (monday + 3.weeks).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be true
        expect(result.reservations.size).to eq(4)
        expect(Reservation.count).to eq(4)

        result.reservations.each_with_index do |r, i|
          expect(r.starts_at).to eq((monday + i.weeks).change(hour: 10))
        end
      end
    end

    context 'daily recurring' do
      it 'creates reservations for each business day until recurring_until' do
        # Monday to Friday = 5 business days
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Daily standup',
          starts_at: monday.change(hour: 9),
          ends_at: monday.change(hour: 10),
          recurring: 'daily',
          recurring_until: (monday + 4.days).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be true
        expect(result.reservations.size).to eq(5)
        expect(Reservation.count).to eq(5)
      end

      it 'skips weekends for daily recurrence' do
        # Monday to next Monday = 5 weekdays (skips Sat/Sun)
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Daily standup',
          starts_at: monday.change(hour: 9),
          ends_at: monday.change(hour: 10),
          recurring: 'daily',
          recurring_until: (monday + 7.days).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be true
        days = result.reservations.map { |r| r.starts_at.wday }
        expect(days).to all(be_between(1, 5))
      end
    end

    context 'BR1 violation: overlap on one occurrence' do
      it 'creates no reservations when any occurrence overlaps' do
        # Block the 2nd week
        create(:reservation, room: room, user: create(:user),
          starts_at: (monday + 1.week).change(hour: 10),
          ends_at: (monday + 1.week).change(hour: 11))

        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Weekly meeting',
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11),
          recurring: 'weekly',
          recurring_until: (monday + 2.weeks).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(result.errors).to be_present
        expect(Reservation.where(title: 'Weekly meeting').count).to eq(0)
      end
    end

    context 'BR2 violation: duration too long' do
      it 'creates no reservations when duration exceeds 4 hours' do
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Long weekly',
          starts_at: monday.change(hour: 9),
          ends_at: monday.change(hour: 14),
          recurring: 'weekly',
          recurring_until: (monday + 1.week).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(Reservation.count).to eq(0)
      end
    end

    context 'BR3 violation: business hours' do
      it 'creates no reservations when outside business hours' do
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Early weekly',
          starts_at: monday.change(hour: 7),
          ends_at: monday.change(hour: 8),
          recurring: 'weekly',
          recurring_until: (monday + 1.week).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(Reservation.count).to eq(0)
      end
    end

    context 'BR5 violation: active reservation limit' do
      it 'creates no reservations when total would exceed limit for regular user' do
        regular_user = create(:user)
        # User already has 2 active reservations
        2.times do |i|
          r = create(:room)
          create(:reservation, user: regular_user, room: r,
            starts_at: monday.change(hour: 14 + i),
            ends_at: monday.change(hour: 15 + i))
        end

        # Try to create 3 weekly (would be 5 total, exceeds limit of 3)
        params = {
          room_id: room.id,
          user_id: regular_user.id,
          title: 'Weekly over limit',
          starts_at: monday.change(hour: 9),
          ends_at: monday.change(hour: 10),
          recurring: 'weekly',
          recurring_until: (monday + 2.weeks).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(Reservation.where(title: 'Weekly over limit').count).to eq(0)
      end
    end

    context 'atomicity' do
      it 'rolls back all reservations if the last one fails' do
        # Create a conflict only on the 3rd week
        create(:reservation, room: room, user: create(:user),
          starts_at: (monday + 2.weeks).change(hour: 10),
          ends_at: (monday + 2.weeks).change(hour: 11))

        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Atomic test',
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11),
          recurring: 'weekly',
          recurring_until: (monday + 2.weeks).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(Reservation.where(title: 'Atomic test').count).to eq(0)
      end
    end

    context 'BR5 violation: cumulative limit within batch' do
      it 'rolls back all when 4th occurrence exceeds limit for regular user' do
        regular_user = create(:user)

        params = {
          room_id: room.id,
          user_id: regular_user.id,
          title: 'Weekly over batch limit',
          starts_at: monday.change(hour: 9),
          ends_at: monday.change(hour: 10),
          recurring: 'weekly',
          recurring_until: (monday + 3.weeks).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(Reservation.where(title: 'Weekly over batch limit').count).to eq(0)
      end
    end

    context 'invalid recurring type' do
      it 'returns error for unrecognized recurring value' do
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Monthly attempt',
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11),
          recurring: 'monthly',
          recurring_until: (monday + 4.weeks).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(result.errors).to include(/invalid recurring type/i)
      end
    end

    context 'edge cases' do
      it 'creates single reservation when recurring_until equals start date' do
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Single occurrence',
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11),
          recurring: 'weekly',
          recurring_until: monday.to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be true
        expect(result.reservations.size).to eq(1)
      end

      it 'returns error when recurring_until is before starts_at' do
        params = {
          room_id: room.id,
          user_id: user.id,
          title: 'Bad range',
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11),
          recurring: 'weekly',
          recurring_until: (monday - 1.week).to_date
        }

        result = described_class.new(params).call

        expect(result.success?).to be false
        expect(result.errors).to include(/recurring_until must be on or after start date/i)
      end

      it 'returns error when required params are missing' do
        result = described_class.new({ recurring: 'weekly' }).call

        expect(result.success?).to be false
        expect(result.errors).to be_present
      end
    end
  end
end
