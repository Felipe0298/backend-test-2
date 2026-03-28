class RecurringReservationService
  Result = Struct.new(:success?, :reservations, :errors, keyword_init: true)

  VALID_RECURRING_TYPES = %w[daily weekly].freeze

  def initialize(params)
    @params = params.symbolize_keys
  end

  def call
    validation_errors = validate_params
    return failure(validation_errors) if validation_errors.any?

    @base_starts_at = @params[:starts_at].to_time.in_time_zone
    @base_ends_at = @params[:ends_at].to_time.in_time_zone
    @duration = @base_ends_at - @base_starts_at

    occurrences = build_occurrences
    errors = []

    Reservation.transaction do
      errors = save_with_validation(occurrences)

      if errors.any?
        raise ActiveRecord::Rollback
      end

      return Result.new(success?: true, reservations: occurrences, errors: [])
    end

    failure(errors)
  end

  private

  def validate_params
    errors = []

    if @params[:starts_at].blank? || @params[:ends_at].blank? || @params[:recurring_until].blank?
      errors << 'starts_at, ends_at, and recurring_until are required'
      return errors
    end

    unless VALID_RECURRING_TYPES.include?(@params[:recurring])
      errors << "Invalid recurring type '#{@params[:recurring]}'. Must be 'daily' or 'weekly'"
    end

    if @params[:recurring_until].to_date < @params[:starts_at].to_date
      errors << 'recurring_until must be on or after start date'
    end

    errors
  end

  def build_occurrences
    generate_dates.map do |date|
      starts_at = date.in_time_zone.change(hour: @base_starts_at.hour, min: @base_starts_at.min)
      Reservation.new(
        room_id: @params[:room_id],
        user_id: @params[:user_id],
        title: @params[:title],
        starts_at: starts_at,
        ends_at: starts_at + @duration
      )
    end
  end

  def generate_dates
    start_date = @base_starts_at.to_date
    end_date = @params[:recurring_until].to_date
    step = @params[:recurring] == 'weekly' ? 7 : 1

    dates = []
    current = start_date
    while current <= end_date
      dates << current if business_day?(current)
      current += step.days
    end
    dates
  end

  def business_day?(date)
    (1..5).cover?(date.wday)
  end

  def save_with_validation(occurrences)
    errors = []

    occurrences.each_with_index do |reservation, index|
      if reservation.valid?
        reservation.save
      else
        reservation.errors.full_messages.each do |msg|
          errors << "Occurrence ##{index + 1} (#{reservation.starts_at.to_date}): #{msg}"
        end
      end
    end

    errors
  end

  def failure(errors)
    Result.new(success?: false, reservations: [], errors: errors)
  end
end
