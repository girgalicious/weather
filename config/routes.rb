Rails.application.routes.draw do
  root "weather#index"
  
  resources :weather, only: [:index] do
    collection do
      post :search
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
