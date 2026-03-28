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

    context 'BR5: active reservation limit via API' do
      before do
        3.times do |i|
          r = create(:room)
          create(:reservation, user: user, room: r,
            starts_at: monday.change(hour: 9 + i),
            ends_at: monday.change(hour: 10 + i))
        end
      end

      it 'returns 422 when user already has 3 active reservations' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: user.id,
            title: 'Fourth meeting',
            starts_at: monday.change(hour: 14),
            ends_at: monday.change(hour: 15)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['errors']).to include('cannot have more than 3 active reservations')
      end

      it 'returns 201 for admin with 3+ active reservations' do
        admin = create(:user, :admin)
        3.times do |i|
          r = create(:room)
          create(:reservation, user: admin, room: r,
            starts_at: monday.change(hour: 9 + i),
            ends_at: monday.change(hour: 10 + i))
        end

        params = {
          reservation: {
            room_id: room.id,
            user_id: admin.id,
            title: 'Admin fourth',
            starts_at: monday.change(hour: 14),
            ends_at: monday.change(hour: 15)
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:created)
      end
    end

    context 'BR7: recurring reservations via API' do
      let(:admin) { create(:user, :admin) }

      it 'creates all weekly occurrences' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: admin.id,
            title: 'Weekly standup',
            starts_at: monday.change(hour: 10),
            ends_at: monday.change(hour: 11),
            recurring: 'weekly',
            recurring_until: (monday + 2.weeks).to_date
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:created)
        body = JSON.parse(response.body)
        expect(body.size).to eq(3)
      end

      it 'creates all daily occurrences skipping weekends' do
        params = {
          reservation: {
            room_id: room.id,
            user_id: admin.id,
            title: 'Daily standup',
            starts_at: monday.change(hour: 9),
            ends_at: monday.change(hour: 10),
            recurring: 'daily',
            recurring_until: (monday + 4.days).to_date
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:created)
        body = JSON.parse(response.body)
        expect(body.size).to eq(5)
      end

      it 'returns 422 and creates nothing when one occurrence overlaps' do
        create(:reservation, room: room, user: create(:user),
          starts_at: (monday + 1.week).change(hour: 10),
          ends_at: (monday + 1.week).change(hour: 11))

        params = {
          reservation: {
            room_id: room.id,
            user_id: admin.id,
            title: 'Conflicting weekly',
            starts_at: monday.change(hour: 10),
            ends_at: monday.change(hour: 11),
            recurring: 'weekly',
            recurring_until: (monday + 2.weeks).to_date
          }
        }

        post '/api/v1/reservations', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        body = JSON.parse(response.body)
        expect(body['errors']).to be_present
        expect(body['errors'].first).to match(/overlaps with an existing reservation/)
        expect(Reservation.where(title: 'Conflicting weekly').count).to eq(0)
      end
    end
  end

  describe 'PATCH /api/v1/reservations/:id/cancel' do
    let(:monday_9am) { Time.zone.now.next_occurring(:monday).change(hour: 9) }

    around { |example| travel_to(monday_9am) { example.run } }

    it 'cancels reservation when more than 60 minutes before start' do
      reservation = create(:reservation, user: user, room: room,
        starts_at: monday_9am + 2.hours,
        ends_at: monday_9am + 3.hours)

      patch "/api/v1/reservations/#{reservation.id}/cancel"

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['cancelled_at']).to be_present
    end

    it 'returns 422 when less than 60 minutes before start' do
      reservation = create(:reservation, user: user, room: room,
        starts_at: monday_9am + 30.minutes,
        ends_at: monday_9am + 90.minutes)

      patch "/api/v1/reservations/#{reservation.id}/cancel"

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).to include('can only be cancelled more than 60 minutes before start time')
    end

    it 'returns 422 when already cancelled' do
      reservation = create(:reservation, :cancelled, user: user, room: room)

      patch "/api/v1/reservations/#{reservation.id}/cancel"

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['errors']).to include('is already cancelled')
    end

    it 'returns 404 for non-existent reservation' do
      patch '/api/v1/reservations/999/cancel'

      expect(response).to have_http_status(:not_found)
    end
  end
end
