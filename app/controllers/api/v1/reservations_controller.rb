module Api
  module V1
    class ReservationsController < BaseController
      def index
        render json: Reservation.all
      end

      def show
        render json: Reservation.find(params[:id])
      end

      def create
        if reservation_params[:recurring].present?
          create_recurring
        else
          reservation = Reservation.create!(reservation_params)
          render json: reservation, status: :created
        end
      end

      def cancel
        reservation = Reservation.find(params[:id])

        if reservation.cancel!
          render json: reservation
        else
          render json: { errors: reservation.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private

      def create_recurring
        result = RecurringReservationService.new(reservation_params.to_h).call

        if result.success?
          render json: result.reservations, status: :created
        else
          render json: { errors: result.errors }, status: :unprocessable_entity
        end
      end

      def reservation_params
        params.require(:reservation).permit(
          :room_id, :user_id, :title, :starts_at, :ends_at,
          :recurring, :recurring_until
        )
      end
    end
  end
end
