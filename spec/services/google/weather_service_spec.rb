
require 'rails_helper'

RSpec.describe Google::WeatherService, type: :service do
  let(:valid_latitude) { 37.4224764 }
  let(:valid_longitude) { -122.0842499 }
  let(:postal_code) { '94043' }
  let(:api_key) { 'test_google_maps_api_key' }
  
  before do
    ENV['GOOGLE_MAPS_API_KEY'] = api_key
    Rails.cache.clear
  end

  after do
    ENV.delete('GOOGLE_MAPS_API_KEY')
    Rails.cache.clear
  end

  describe '.call' do
    subject do 
      described_class.call(
        latitude: latitude, 
        longitude: longitude, 
        postal_code: postal_code
      )
    end
    
    context 'with valid coordinates and API key' do
      let(:latitude) { valid_latitude }
      let(:longitude) { valid_longitude }
      
      before do
        stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
          .with(query: hash_including('key', 'location.latitude', 'location.longitude'))
          .to_return(
            status: 200,
            body: successful_weather_response.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end
      
      it 'returns successful result with comprehensive weather data' do
        expect(subject).to be_success
        expect(subject.current_temperature).to be_within(0.1).of(71.6)  # 22°C converted to °F
        expect(subject.condition).to eq('Sunny')  # From description.text
        expect(subject).not_to be_cached
        expect(subject.error_message).to be_nil
      end

      it 'includes forecast data structure (empty for currentConditions endpoint)' do
        expect(subject.forecast_days).to be_an(Array)
        expect(subject.forecast_days.length).to eq(0)  # currentConditions doesn't provide forecasts
      end
    end

    context 'with invalid latitude' do
      let(:latitude) { 91.0 }
      let(:longitude) { valid_longitude }
      
      it 'returns validation error' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Coordinates out of valid range')
      end
    end

    context 'without API key configured' do
      let(:latitude) { valid_latitude }
      let(:longitude) { valid_longitude }
      
      before { ENV.delete('GOOGLE_MAPS_API_KEY') }
      
      it 'returns configuration error' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Google Maps API key not configured')
      end
    end

    context 'when network error occurs' do
      let(:latitude) { valid_latitude }
      let(:longitude) { valid_longitude }
      
      before do
        stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
          .with(query: hash_including('key', 'location.latitude', 'location.longitude'))
          .to_raise(Faraday::ConnectionFailed.new('Network error'))
      end
      
      it 'handles network errors gracefully' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Network error occurred while fetching weather data')
      end
    end

    context 'with caching enabled' do
      let(:latitude) { valid_latitude }
      let(:longitude) { valid_longitude }
      
      before do
        stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
          .with(query: hash_including('key', 'location.latitude', 'location.longitude'))
          .to_return(
            status: 200,
            body: successful_weather_response.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end
      
      it 'caches results and returns cached data on subsequent requests' do
        first_result = subject
        expect(first_result).to be_success
        expect(first_result).not_to be_cached
        
        second_result = described_class.call(
          latitude: latitude, 
          longitude: longitude, 
          postal_code: postal_code
        )
        expect(second_result).to be_success
        expect(second_result).to be_cached
      end
    end

    context 'when API returns error response' do
      let(:latitude) { valid_latitude }
      let(:longitude) { valid_longitude }
      
      before do
        stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
          .with(query: hash_including('key', 'location.latitude', 'location.longitude'))
          .to_return(
            status: 200,
            body: { error: { message: 'Invalid location' } }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end
      
      it 'handles API error responses' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Google Weather API error: Invalid location')
      end
    end

    context 'when API returns 404' do
      let(:latitude) { valid_latitude }
      let(:longitude) { valid_longitude }
      
      before do
        stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
          .with(query: hash_including('key', 'location.latitude', 'location.longitude'))
          .to_return(status: 404)
      end
      
      it 'handles HTTP error statuses' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Google Weather API error: HTTP 404')
      end
    end

    context 'with boundary coordinate values' do
      context 'at north pole' do
        let(:latitude) { 90.0 }
        let(:longitude) { 0.0 }
        
        it 'accepts boundary coordinates' do
          stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
            .with(query: hash_including(
              'key' => 'test_google_maps_api_key',
              'location.latitude' => '90.0',
              'location.longitude' => '0.0'
            ))
            .to_return(
              status: 200, 
              body: successful_weather_response.to_json,
              headers: { 'Content-Type' => 'application/json' }
            )
          
          expect(subject).to be_success
        end
      end

      context 'at international date line' do
        let(:latitude) { 0.0 }
        let(:longitude) { 180.0 }
        
        it 'accepts boundary coordinates' do
          stub_request(:get, "https://weather.googleapis.com/v1/currentConditions:lookup")
            .with(query: hash_including(
              'key' => 'test_google_maps_api_key',
              'location.latitude' => '0.0',
              'location.longitude' => '180.0'
            ))
            .to_return(
              status: 200, 
              body: successful_weather_response.to_json,
              headers: { 'Content-Type' => 'application/json' }
            )
          
          expect(subject).to be_success
        end
      end
    end
  end

  describe 'result object behavior' do
    let(:successful_result) do
      described_class::WeatherResult.new(
        success: true,
        current_temperature: 72.5,
        high_temperature: 80.0,
        low_temperature: 65.0,
        cached: false
      )
    end

    it 'provides success status methods' do
      expect(successful_result).to be_success
      expect(successful_result).not_to be_failure
    end

    it 'provides formatted temperature methods' do
      expect(successful_result.formatted_current_temperature).to eq('72.5°F')
      expect(successful_result.formatted_temperature_range).to eq('80°F / 65°F')
    end
  end

  private

  def successful_weather_response
    {
      'currentTime' => '2025-11-19T18:46:12.676298583Z',
      'timeZone' => {
        'id' => 'America/New_York'
      },
      'isDaytime' => true,
      'weatherCondition' => {
        'iconBaseUri' => 'https://maps.gstatic.com/weather/v1/sunny',
        'description' => {
          'text' => 'Sunny',
          'languageCode' => 'en'
        },
        'type' => 'CLEAR'
      },
      'temperature' => {
        'degrees' => 22.0,  # Celsius - will be converted to ~71.6°F
        'unit' => 'CELSIUS'
      },
      'feelsLikeTemperature' => {
        'degrees' => 23.0,  # Celsius - will be converted to ~73.4°F
        'unit' => 'CELSIUS'
      },
      'relativeHumidity' => 65,
      'uvIndex' => 5,
      'wind' => {
        'direction' => {
          'degrees' => 299,
          'cardinal' => 'WEST_NORTHWEST'
        },
        'speed' => {
          'value' => 8,
          'unit' => 'KILOMETERS_PER_HOUR'
        }
      },
      'visibility' => {
        'distance' => 16,
        'unit' => 'KILOMETERS'
      },
      'currentConditionsHistory' => {
        'maxTemperature' => {
          'degrees' => 26.0,  # Celsius - will be converted to ~78.8°F
          'unit' => 'CELSIUS'
        },
        'minTemperature' => {
          'degrees' => 17.0,  # Celsius - will be converted to ~62.6°F
          'unit' => 'CELSIUS'
        }
      }
    }
  end
end