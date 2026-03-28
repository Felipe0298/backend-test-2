Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    namespace :v1 do
      resources :users, only: %i[index show create]
      resources :rooms, only: %i[index show create]
      resources :reservations, only: %i[index show create] do
        member do
          patch :cancel
        end
      end
    end
  end
end
