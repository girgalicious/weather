
class Google::GeocodingService < ApplicationService
  GeocodingResult = Struct.new(
    :success,
    :latitude,
    :longitude,
    :postal_code,
    :formatted_address,
    :error_message,
    keyword_init: true
  ) do
    def success?
      success
    end

    def failure?
      !success?
    end
  end

  API_ENDPOINT = ENV.fetch('GOOGLE_GEOCODING_API_URL', 'https://maps.googleapis.com/maps/api/geocode/json')
  
  def initialize(address)
    @address = address.to_s.strip
    @api_key = ENV['GOOGLE_MAPS_API_KEY']
  end

  # Geocodes the provided address
  #
  #
  def call
    return validation_error unless valid_inputs?

    response = make_api_request
    parse_response(response)
  rescue Faraday::Error => e
    network_error(e)
  rescue StandardError => e
    unexpected_error(e)
  end

  private

  attr_reader :address, :api_key

  # Validates that required inputs are present
  #
  #
  def valid_inputs?
    address.present? && api_key.present?
  end

  # Creates validation error result
  #
  #
  def validation_error
    error_msg = if address.blank?
                  'Address cannot be blank'
                elsif api_key.blank?
                  'Google Maps API key not configured'
                end

    GeocodingResult.new(
      success: false,
      error_message: error_msg
    )
  end

  # Makes HTTP request to Google Maps API
  #
  #
  def make_api_request
    connection.get do |req|
      req.params['address'] = address
      req.params['key'] = api_key
    end
  end

  # Creates Faraday connection with retry middleware
  #
  #
  def connection
    @connection ||= Faraday.new(API_ENDPOINT) do |conn|
      conn.request :retry, {
        max: 3,
        interval: 0.5,
        backoff_factor: 2
      }
      conn.response :json
      conn.adapter Faraday.default_adapter
    end
  end

  # Parses API response and extracts geocoding data
  #
  #
  def parse_response(response)
    body = response.body

    if response.status != 200
      return api_error("HTTP #{response.status}")
    end

    case body['status']
    when 'OK'
      extract_location_data(body['results'].first)
    when 'ZERO_RESULTS'
      api_error('No results found for the provided address')
    when 'OVER_QUERY_LIMIT'
      api_error('API quota exceeded')
    when 'REQUEST_DENIED'
      api_error('API request denied - check your API key')
    when 'INVALID_REQUEST'
      api_error('Invalid request')
    else
      api_error("Unknown API status: #{body['status']}")
    end
  end

  # Extracts location data from successful API response
  #
  #
  def extract_location_data(result)
    location = result['geometry']['location']
    postal_code = extract_postal_code(result['address_components'])

    GeocodingResult.new(
      success: true,
      latitude: location['lat'],
      longitude: location['lng'],
      postal_code: postal_code,
      formatted_address: result['formatted_address']
    )
  end

  # Extracts postal code from address components
  #
  #
  def extract_postal_code(address_components)
    postal_component = address_components.find do |component|
      component['types'].include?('postal_code')
    end

    postal_component&.dig('long_name')
  end

  # Creates error result for API failures
  #
  #
  def api_error(message)
    GeocodingResult.new(
      success: false,
      error_message: "Google Maps API error: #{message}"
    )
  end

  # Creates error result for network failures
  #
  #
  def network_error(exception)
    Rails.logger.error "Geocoding network error: #{exception.message}"
    
    GeocodingResult.new(
      success: false,
      error_message: 'Network error occurred while geocoding address'
    )
  end

  # Creates error result for unexpected failures
  #
  #
  def unexpected_error(exception)
    Rails.logger.error "Unexpected geocoding error: #{exception.message}"
    Rails.logger.error exception.backtrace.join("\n")
    
    GeocodingResult.new(
      success: false,
      error_message: 'An unexpected error occurred while geocoding address'
    )
  end
end