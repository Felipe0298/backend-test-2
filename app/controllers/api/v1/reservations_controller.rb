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
        reservation = Reservation.create!(reservation_params)
        render json: reservation, status: :created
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

      def reservation_params
        params.require(:reservation).permit(:room_id, :user_id, :title, :starts_at, :ends_at)
      end
    end
  end
end
