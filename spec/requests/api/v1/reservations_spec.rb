require 'rails_helper'

RSpec.describe 'Api::V1::Reservations', type: :request do
  let(:user) { create(:user) }
  let(:room) { create(:room) }
  let(:monday) { Time.zone.now.next_occurring(:monday) }

  describe 'GET /api/v1/reservations' do
    it 'returns all reservations' do
      create_list(:reservation, 3)

      get '/api/v1/reservations'

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(3)
    end
  end

  describe 'GET /api/v1/reservations/:id' do
    it 'returns the reservation' do
      reservation = create(:reservation)

      get "/api/v1/reservations/#{reservation.id}"

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['id']).to eq(reservation.id)
    end

    it 'returns 404 for non-existent reservation' do
      get '/api/v1/reservations/999'

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/reservations' do
    it 'creates a reservation with valid params' do
      params = {
        reservation: {
          room_id: room.id,
          user_id: user.id,
          title: 'Team standup',
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 11)
        }
      }

      post '/api/v1/reservations', params: params

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)['title']).to eq('Team standup')
    end

    it 'returns 422 with missing fields' do
      params = { reservation: { title: '' } }

      post '/api/v1/reservations', params: params

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    context 'BR1: overlap detection via API' do
      before do
        create(:reservation,
          room: room,
          user: user,
          starts_at: monday.change(hour: 10),
          ends_at: monday.change(hour: 12))
      end

      it 'returns 422 when reservation overlaps' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: user.id,
            title: 'Conflicting meeting',
            starts_at: monday.change(hour: 11),
            ends_at: monday.change(hour: 13)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['errors']).to include('overlaps with an existing reservation for this room')
      end

      it 'returns 201 when no overlap in different room' do
        other_room = create(:room)
        params = {
          reservation: {
            room_id: other_room.id,
            user_id: user.id,
            title: 'No conflict',
            starts_at: monday.change(hour: 10),
            ends_at: monday.change(hour: 12)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:created)
      end
    end

    it 'returns 400 when root key is missing' do
      post '/api/v1/reservations', params: { title: 'Test' }

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['error']).to be_present
    end

    context 'BR2: maximum duration via API' do
      it 'returns 422 when duration exceeds 4 hours' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: user.id,
            title: 'Long meeting',
            starts_at: monday.change(hour: 9),
            ends_at: monday.change(hour: 13, min: 1)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['errors']).to include('cannot last more than 4 hours')
      end

      it 'returns 201 when duration is exactly 4 hours' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: user.id,
            title: 'Full block',
            starts_at: monday.change(hour: 10),
            ends_at: monday.change(hour: 14)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:created)
      end
    end

    context 'BR3: business hours via API' do
      let(:saturday) { Time.zone.now.next_occurring(:saturday) }

      it 'returns 422 when outside business hours' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: user.id,
            title: 'Late meeting',
            starts_at: monday.change(hour: 17),
            ends_at: monday.change(hour: 19)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['errors']).to include('must be within business hours (9:00 AM - 6:00 PM, Monday-Friday)')
      end

      it 'returns 422 on weekends' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: user.id,
            title: 'Weekend meeting',
            starts_at: saturday.change(hour: 10),
            ends_at: saturday.change(hour: 11)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context 'BR4: capacity restriction via API' do
      let(:large_room) { create(:room, capacity: 20) }

      it 'returns 422 when regular user exceeds capacity' do
        limited_user = create(:user, max_capacity_allowed: 5)
        params = {
          reservation: {
            room_id: large_room.id,
            user_id: limited_user.id,
            title: 'Too big',
            starts_at: monday.change(hour: 10),
            ends_at: monday.change(hour: 11)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['errors']).to include('room capacity (20) exceeds your allowed limit (5)')
      end

      it 'returns 201 when admin books any room' do
        admin = create(:user, :admin, max_capacity_allowed: 5)
        params = {
          reservation: {
            room_id: large_room.id,
            user_id: admin.id,
            title: 'Admin meeting',
            starts_at: monday.change(hour: 10),
            ends_at: monday.change(hour: 11)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:created)
      end
    end
  end
end
