module Api
  module V1
    class BaseController < ApplicationController
      rescue_from ActiveRecord::RecordNotFound, with: :not_found
      rescue_from ActiveRecord::RecordInvalid, with: :unprocessable_record
      rescue_from ActiveRecord::RecordNotUnique, with: :conflict
      rescue_from ActionController::ParameterMissing, with: :bad_request

      private

      def not_found
        render json: { error: 'Record not found' }, status: :not_found
      end

      def unprocessable_record(exception)
        render json: { errors: exception.record.errors.full_messages }, status: :unprocessable_entity
      end

      def conflict(exception)
        render json: { error: exception.message }, status: :conflict
      end

      def bad_request(exception)
        render json: { error: exception.message }, status: :bad_request
      end
    end
  end
end
