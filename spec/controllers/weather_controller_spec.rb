
require 'rails_helper'

RSpec.describe WeatherController, type: :controller do
  describe 'GET #index' do
    it 'returns successful response' do
      get :index
      expect(response).to have_http_status(:success)
      expect(response).to render_template(:index)
    end
  end

  describe 'POST #search' do
    let(:search_params) { { search: { address: address } } }
    
    context 'with valid address' do
      let(:address) { '1600 Amphitheatre Parkway, Mountain View, CA' }
      let(:geocoding_result) { build_geocoding_result }
      let(:weather_result) { build_weather_result }
      
      before do
        allow(Google::GeocodingService).to receive(:call).with(address).and_return(geocoding_result)
        allow(Google::WeatherService).to receive(:call).and_return(weather_result)
      end
      
      it 'successfully processes the search' do
        post :search, params: search_params
        
        expect(response).to have_http_status(:success)
        expect(response).to render_template(:index)
        expect(assigns(:search_successful)).to be_truthy
        expect(assigns(:address)).to eq(address)
      end
    end

    context 'with blank address' do
      let(:address) { '' }
      
      it 'returns validation error without calling services' do
        expect(Google::GeocodingService).not_to receive(:call)
        
        post :search, params: search_params
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(flash.now[:error]).to eq('Please enter an address')
      end
    end

    context 'when geocoding fails' do
      let(:address) { 'Invalid Address' }
      let(:failed_geocoding_result) do
        Google::GeocodingService::GeocodingResult.new(
          success: false,
          error_message: 'No results found for the provided address'
        )
      end
      
      before do
        allow(Google::GeocodingService).to receive(:call).with(address).and_return(failed_geocoding_result)
      end
      
      it 'displays geocoding error without calling weather service' do
        expect(Google::WeatherService).not_to receive(:call)
        
        post :search, params: search_params
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(flash.now[:error]).to eq('No results found for the provided address')
      end
    end

    context 'when weather service fails' do
      let(:address) { '1600 Amphitheatre Parkway, Mountain View, CA' }
      let(:geocoding_result) { build_geocoding_result }
      let(:failed_weather_result) do
        Google::WeatherService::WeatherResult.new(
          success: false,
          error_message: 'Google Weather API error: HTTP 404'
        )
      end
      
      before do
        allow(Google::GeocodingService).to receive(:call).with(address).and_return(geocoding_result)
        allow(Google::WeatherService).to receive(:call).and_return(failed_weather_result)
      end
      
      it 'displays weather service error' do
        post :search, params: search_params
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(flash.now[:error]).to eq('Google Weather API error: HTTP 404')
      end
    end

    context 'with nil address parameter' do
      let(:search_params) { { search: { address: nil } } }
      
      it 'handles nil address gracefully' do
        post :search, params: search_params
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(flash.now[:error]).to eq('Please enter an address')
      end
    end

    context 'with whitespace-only address' do
      let(:address) { '   ' }
      
      it 'treats whitespace as blank' do
        post :search, params: search_params
        
        expect(response).to have_http_status(:unprocessable_content)
        expect(flash.now[:error]).to eq('Please enter an address')
      end
    end

    context 'with missing search parameter' do
      it 'raises parameter missing error' do
        expect {
          post :search, params: { address: '123 Main St' }
        }.to raise_error(ActionController::ParameterMissing)
      end
    end

    context 'assignment verification' do
      let(:address) { '1600 Amphitheatre Parkway, Mountain View, CA' }
      let(:geocoding_result) { build_geocoding_result }
      let(:weather_result) { build_weather_result }
      
      before do
        allow(Google::GeocodingService).to receive(:call).with(address).and_return(geocoding_result)
        allow(Google::WeatherService).to receive(:call).and_return(weather_result)
      end
      
      it 'assigns correct instance variables for view' do
        post :search, params: search_params
        
        expect(assigns(:address)).to eq(address)
        expect(assigns(:geocoding_result)).to eq(geocoding_result)
        expect(assigns(:weather_result)).to eq(weather_result)
        expect(assigns(:search_successful)).to be_truthy
      end
    end
  end

  private

  def build_geocoding_result
    Google::GeocodingService::GeocodingResult.new(
      success: true,
      latitude: 37.4224764,
      longitude: -122.0842499,
      postal_code: '94043',
      formatted_address: '1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA'
    )
  end

  def build_weather_result
    Google::WeatherService::WeatherResult.new(
      success: true,
      current_temperature: 72.5,
      condition: 'Partly cloudy',
      cached: false
    )
  end
end