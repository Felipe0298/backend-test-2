module Api
  module V1
    class UsersController < BaseController
      def index
        render json: User.all
      end

      def show
        render json: User.find(params[:id])
      end

      def create
        user = User.create!(user_params)
        render json: user, status: :created
      end

      private

      def user_params
        params.require(:user).permit(:name, :email, :department, :max_capacity_allowed, :is_admin)
      end
    end
  end
end
