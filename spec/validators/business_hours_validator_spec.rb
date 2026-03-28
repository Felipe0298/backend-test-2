require 'rails_helper'

RSpec.describe BusinessHoursValidator do
  subject(:validator) { described_class.new }

  let(:monday) { Time.zone.now.next_occurring(:monday) }
  let(:saturday) { Time.zone.now.next_occurring(:saturday) }
  let(:sunday) { Time.zone.now.next_occurring(:sunday) }
  let(:friday) { Time.zone.now.next_occurring(:friday) }

  def build_reservation(**overrides)
    build(:reservation,
      starts_at: monday.change(hour: 10),
      ends_at: monday.change(hour: 11),
      **overrides)
  end

  describe '#validate' do
    it 'does not add error within business hours on Monday' do
      record = build_reservation
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error at exact boundaries (9:00-18:00)' do
      record = build_reservation(
        starts_at: monday.change(hour: 9, min: 0),
        ends_at: monday.change(hour: 18, min: 0))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error on Friday within business hours' do
      record = build_reservation(
        starts_at: friday.change(hour: 14),
        ends_at: friday.change(hour: 16))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'adds error when starts_at is before 9:00' do
      record = build_reservation(starts_at: monday.change(hour: 8, min: 59))
      validator.validate(record)

      expect(record.errors[:base]).to include('must be within business hours (9:00 AM - 6:00 PM, Monday-Friday)')
    end

    it 'adds error when ends_at is after 18:00' do
      record = build_reservation(
        starts_at: monday.change(hour: 17),
        ends_at: monday.change(hour: 18, min: 1))
      validator.validate(record)

      expect(record.errors[:base]).to include('must be within business hours (9:00 AM - 6:00 PM, Monday-Friday)')
    end

    it 'adds error on Saturday' do
      record = build_reservation(
        starts_at: saturday.change(hour: 10),
        ends_at: saturday.change(hour: 11))
      validator.validate(record)

      expect(record.errors[:base]).to include('must be within business hours (9:00 AM - 6:00 PM, Monday-Friday)')
    end

    it 'adds error on Sunday' do
      record = build_reservation(
        starts_at: sunday.change(hour: 10),
        ends_at: sunday.change(hour: 11))
      validator.validate(record)

      expect(record.errors[:base]).to include('must be within business hours (9:00 AM - 6:00 PM, Monday-Friday)')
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

    it 'skips validation when ends_at is before starts_at' do
      record = build_reservation(
        starts_at: monday.change(hour: 12),
        ends_at: monday.change(hour: 10))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end
  end
end
