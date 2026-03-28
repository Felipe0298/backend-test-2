require 'rails_helper'

RSpec.describe 'Api::V1::Users', type: :request do
  describe 'GET /api/v1/users' do
    it 'returns all users' do
      create_list(:user, 3)

      get '/api/v1/users'

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(3)
    end
  end

  describe 'GET /api/v1/users/:id' do
    it 'returns the user' do
      user = create(:user)

      get "/api/v1/users/#{user.id}"

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['id']).to eq(user.id)
    end

    it 'returns 404 for non-existent user' do
      get '/api/v1/users/999'

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/users' do
    it 'creates a user with valid params' do
      params = { user: { name: 'John', email: 'john@example.com', department: 'Engineering', max_capacity_allowed: 10 } }

      post '/api/v1/users', params: params

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)['name']).to eq('John')
    end

    it 'returns 422 with invalid params' do
      params = { user: { name: '', email: '' } }

      post '/api/v1/users', params: params

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'returns 422 when email is duplicate' do
      create(:user, email: 'dup@example.com')
      params = { user: { name: 'Another', email: 'dup@example.com' } }

      post '/api/v1/users', params: params

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'returns 400 when root key is missing' do
      post '/api/v1/users', params: { name: 'John' }

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['error']).to be_present
    end
  end
end
