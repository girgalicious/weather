
require 'rails_helper'

RSpec.describe Google::GeocodingService, type: :service do
  let(:valid_address) { "1600 Amphitheatre Parkway, Mountain View, CA" }
  let(:api_key) { "test_google_api_key" }
  
  before do
    ENV['GOOGLE_MAPS_API_KEY'] = api_key
  end

  after do
    ENV.delete('GOOGLE_MAPS_API_KEY')
  end

  describe '.call' do
    subject { described_class.call(address) }
    
    context 'with valid address and API key' do
      let(:address) { valid_address }
      
      before do
        stub_request(:get, %r{maps\.googleapis\.com/maps/api/geocode/json})
          .to_return(
            status: 200,
            body: successful_response.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end
      
      it 'returns successful result with location data' do
        expect(subject).to be_success
        expect(subject.latitude).to eq(37.4224764)
        expect(subject.longitude).to eq(-122.0842499)
        expect(subject.postal_code).to eq('94043')
        expect(subject.formatted_address).to eq('1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA')
        expect(subject.error_message).to be_nil
      end
    end

    context 'with blank address' do
      let(:address) { '' }
      
      it 'returns validation error' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Address cannot be blank')
        expect(subject.latitude).to be_nil
      end
    end

    context 'without API key configured' do
      let(:address) { valid_address }
      
      before { ENV.delete('GOOGLE_MAPS_API_KEY') }
      
      it 'returns configuration error' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Google Maps API key not configured')
      end
    end

    context 'when API returns zero results' do
      let(:address) { 'Nonexistent Address 12345' }
      
      before do
        stub_request(:get, %r{maps\.googleapis\.com/maps/api/geocode/json})
          .to_return(
            status: 200,
            body: { 'status' => 'ZERO_RESULTS' }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end
      
      it 'returns appropriate error message' do
        expect(subject).to be_failure
        expect(subject.error_message).to match(/No results found for the provided address/)
      end
    end

    context 'when network error occurs' do
      let(:address) { valid_address }
      
      before do
        stub_request(:get, %r{maps\.googleapis\.com/maps/api/geocode/json})
          .to_raise(Faraday::ConnectionFailed.new('Connection failed'))
      end
      
      it 'handles network errors gracefully' do
        expect(subject).to be_failure
        expect(subject.error_message).to eq('Network error occurred while geocoding address')
      end
    end
  end

  private

  def successful_response
    {
      'status' => 'OK',
      'results' => [{
        'geometry' => {
          'location' => {
            'lat' => 37.4224764,
            'lng' => -122.0842499
          }
        },
        'formatted_address' => '1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA',
        'address_components' => [
          {
            'long_name' => '94043',
            'short_name' => '94043',
            'types' => ['postal_code']
          }
        ]
      }]
    }
  end
end