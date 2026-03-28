require 'rails_helper'

RSpec.describe 'Api::V1::Rooms', type: :request do
  describe 'GET /api/v1/rooms' do
    it 'returns all rooms' do
      create_list(:room, 3)

      get '/api/v1/rooms'

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(3)
    end
  end

  describe 'GET /api/v1/rooms/:id' do
    it 'returns the room' do
      room = create(:room)

      get "/api/v1/rooms/#{room.id}"

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['id']).to eq(room.id)
    end

    it 'returns 404 for non-existent room' do
      get '/api/v1/rooms/999'

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/rooms' do
    it 'creates a room with valid params' do
      params = { room: { name: 'Conference A', capacity: 10, floor: 1 } }

      post '/api/v1/rooms', params: params

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)['name']).to eq('Conference A')
    end

    it 'returns 422 with invalid params' do
      params = { room: { name: '', capacity: 0 } }

      post '/api/v1/rooms', params: params

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'returns 400 when root key is missing' do
      post '/api/v1/rooms', params: { name: 'Room A' }

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['error']).to be_present
    end
  end
end
