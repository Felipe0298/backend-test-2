module Api
  module V1
    class RoomsController < BaseController
      def index
        render json: Room.all
      end

      def show
        render json: Room.find(params[:id])
      end

      def create
        room = Room.create!(room_params)
        render json: room, status: :created
      end

      private

      def room_params
        params.require(:room).permit(:name, :capacity, :has_projector, :has_video_conference, :floor)
      end
    end
  end
end
