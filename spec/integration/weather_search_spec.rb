
require 'rails_helper'

RSpec.describe 'Weather Search Integration', type: :request do
  let(:api_key) { 'test_google_maps_api_key' }
  
  before do
    ENV['GOOGLE_MAPS_API_KEY'] = api_key
    Rails.cache.clear
  end

  after do
    ENV.delete('GOOGLE_MAPS_API_KEY')
    Rails.cache.clear
  end

  describe 'complete weather search workflow' do
    context 'with successful API responses' do
      before do
        stub_request(:get, "https://maps.googleapis.com/maps/api/geocode/json")
          .with(query: hash_including('address', 'key'))
          .to_return(
            status: 200,
            body: successful_geocoding_response.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
        
        stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
          .with(query: hash_including('key', 'location.latitude', 'location.longitude'))
          .to_return(
            status: 200,
            body: successful_weather_response.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end
      
      it 'successfully processes address and displays weather data' do
        get '/'
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Weather Search')
        
        post '/weather/search', params: {
          search: { address: '1600 Amphitheatre Parkway, Mountain View, CA' }
        }
        
        expect(response).to have_http_status(:success)
        expect(response.body).to include('1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA')
        expect(response.body).to include('°F')  # Temperature display
        expect(response.body).to include('Fresh data from API')  # Cache indicator
      end
      
      it 'shows cached indicator on subsequent requests' do
        post '/weather/search', params: {
          search: { address: '1600 Amphitheatre Parkway, Mountain View, CA' }
        }
        expect(response.body).to include('Fresh data from API')
        
        post '/weather/search', params: {
          search: { address: '1600 Amphitheatre Parkway, Mountain View, CA' }
        }
        expect(response.body).to include('Data from cache')
      end
    end
    
    context 'with geocoding API failure' do
      before do
        stub_request(:get, "https://maps.googleapis.com/maps/api/geocode/json")
          .with(query: hash_including('address', 'key'))
          .to_return(
            status: 200,
            body: { status: 'ZERO_RESULTS' }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end
      
      it 'displays appropriate error message' do
        post '/weather/search', params: {
          search: { address: 'Invalid Address That Does Not Exist' }
        }
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('No results found for the provided address')
      end
    end
    
    context 'with weather API failure' do
      before do
        stub_request(:get, "https://maps.googleapis.com/maps/api/geocode/json")
          .with(query: hash_including('address', 'key'))
          .to_return(
            status: 200,
            body: successful_geocoding_response.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
        
        stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
          .with(query: hash_including('key', 'location.latitude', 'location.longitude'))
          .to_return(status: 404)
      end
      
      it 'displays weather service error' do
        post '/weather/search', params: {
          search: { address: '1600 Amphitheatre Parkway, Mountain View, CA' }
        }
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Google Weather API error: HTTP 404')
      end
    end
    
    context 'with blank address' do
      it 'displays validation error' do
        post '/weather/search', params: {
          search: { address: '' }
        }
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Please enter an address')
      end
    end
  end
  
  describe 'UI elements and accessibility' do
    it 'includes proper form labels and structure' do
      get '/'
      
      expect(response.body).to include('for="search_address"')  # Label association
      expect(response.body).to include('required')  # Required field
      expect(response.body).to include('placeholder=')  # Helpful placeholder
    end
    
    it 'includes semantic HTML structure' do
      get '/'
      
      expect(response.body).to include('<header')
      expect(response.body).to include('<form')
      expect(response.body).to include('<h1>')
    end
  end

  private
  
  def successful_geocoding_response
    {
      "results" => [
        {
          "address_components" => [
            {
              "long_name" => "94043",
              "types" => ["postal_code"]
            }
          ],
          "formatted_address" => "1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA",
          "geometry" => {
            "location" => {
              "lat" => 37.4224764,
              "lng" => -122.0842499
            }
          }
        }
      ],
      "status" => "OK"
    }
  end
  
  def successful_weather_response
    {
      "temperature" => {
        "degrees" => 22.0
      },
      "feelsLikeTemperature" => {
        "degrees" => 24.0
      },
      "weatherCondition" => {
        "description" => {
          "text" => "Sunny"
        }
      },
      "relativeHumidity" => 65,
      "wind" => {
        "speed" => {
          "value" => 10.5
        }
      },
      "visibility" => {
        "distance" => 15.0
      },
      "uvIndex" => 3,
      "currentConditionsHistory" => {
        "maxTemperature" => {
          "degrees" => 25.0
        },
        "minTemperature" => {
          "degrees" => 18.0
        }
      }
    }
  end
end