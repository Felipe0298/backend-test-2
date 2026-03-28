require 'rails_helper'

RSpec.describe MaxDurationValidator do
  subject(:validator) { described_class.new }

  let(:monday) { Time.zone.now.next_occurring(:monday) }

  def build_reservation(**overrides)
    build(:reservation,
      starts_at: monday.change(hour: 10),
      ends_at: monday.change(hour: 11),
      **overrides)
  end

  describe '#validate' do
    it 'adds error when duration exceeds 4 hours' do
      record = build_reservation(ends_at: monday.change(hour: 14, min: 1))
      validator.validate(record)

      expect(record.errors[:base]).to include('cannot last more than 4 hours')
    end

    it 'does not add error when duration is exactly 4 hours' do
      record = build_reservation(ends_at: monday.change(hour: 14))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end

    it 'does not add error when duration is under 4 hours' do
      record = build_reservation(ends_at: monday.change(hour: 12))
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

    it 'skips validation when ends_at is before starts_at' do
      record = build_reservation(starts_at: monday.change(hour: 12), ends_at: monday.change(hour: 10))
      validator.validate(record)

      expect(record.errors[:base]).to be_empty
    end
  end
end
