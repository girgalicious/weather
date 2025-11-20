
class Google::WeatherService < ApplicationService
  WeatherResult = Struct.new(
    :success,
    :current_temperature,
    :feels_like_temperature,
    :condition,
    :humidity,
    :wind_speed,
    :visibility,
    :uv_index,
    :high_temperature,
    :low_temperature,
    :forecast_days,
    :location_name,
    :country,
    :error_message,
    :cached,
    keyword_init: true
  ) do
    #
    def success?
      success
    end

    #
    def failure?
      !success?
    end

    #
    def cached?
      cached || false
    end

    #
    def formatted_current_temperature
      return 'N/A' unless current_temperature
      "#{current_temperature.round(1)}°F"
    end

    def formatted_temperature_range
      return 'N/A' unless high_temperature && low_temperature
      "#{high_temperature.round}°F / #{low_temperature.round}°F"
    end
  end

  API_ENDPOINT = ENV.fetch('GOOGLE_WEATHER_API_URL', 'https://weather.googleapis.com/v1')
  CACHE_DURATION = 30.minutes

  def initialize(latitude:, longitude:, postal_code: nil)
    @latitude = latitude.to_f
    @longitude = longitude.to_f
    @postal_code = postal_code
    @api_key = ENV['GOOGLE_MAPS_API_KEY']
  end

  def call
    return validation_error unless valid_inputs?

    if postal_code.present?
      cached_result = fetch_from_cache
      return cached_result if cached_result
    end

    response = make_weather_request
    result = parse_response(response)
    
    cache_result(result) if result.success? && postal_code.present?
    
    result
  rescue Faraday::Error => e
    network_error(e)
  rescue StandardError => e
    unexpected_error(e)
  end

  private

  attr_reader :latitude, :longitude, :postal_code, :api_key

  # Validates that required inputs are present and valid
  #
  #
  def valid_inputs?
    latitude.present? && 
    longitude.present? && 
    api_key.present? &&
    latitude.between?(-90, 90) &&
    longitude.between?(-180, 180)
  end

  # Creates validation error result
  #
  #
  def validation_error
    error_msg = if !latitude.present? || !longitude.present?
                  'Valid latitude and longitude coordinates required'
                elsif !latitude.between?(-90, 90) || !longitude.between?(-180, 180)
                  'Coordinates out of valid range'
                elsif api_key.blank?
                  'Google Maps API key not configured'
                end

    WeatherResult.new(
      success: false,
      error_message: error_msg
    )
  end

  # Generates cache key for postal code-based caching
  #
  #
  def cache_key
    "weather:#{postal_code}:#{Date.current.strftime('%Y%m%d')}"
  end

  # Attempts to fetch weather data from cache
  #
  #
  def fetch_from_cache
    cached_data = Rails.cache.read(cache_key)
    return nil unless cached_data

    # Return cached result with cache indicator
    WeatherResult.new(cached_data.merge(cached: true))
  end

  # Caches weather result for future requests
  #
  #
  def cache_result(result)
    Rails.cache.write(
      cache_key, 
      result.to_h.except(:cached), 
      expires_in: CACHE_DURATION
    )
  end

  # Makes HTTP request to Google Weather API
  #
  #
  def make_weather_request
    connection.get('currentConditions:lookup') do |req|
      req.params['key'] = api_key
      req.params['location.latitude'] = latitude
      req.params['location.longitude'] = longitude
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

  # Parses Google Weather API response and extracts weather data
  #
  #
  def parse_response(response)
    if response.status != 200
      return api_error("HTTP #{response.status}")
    end

    body = response.body
    
    # Google Weather API error format
    if body['error']
      error_message = body['error']['message'] || 'Unknown API error'
      return api_error(error_message)
    end

    extract_weather_data(body)
  rescue JSON::ParserError => e
    api_error('Invalid response format from Google Weather API')
  end

  # Extracts weather data from successful Google Weather API response
  #
  #
  def extract_weather_data(data)
    Rails.logger.debug "Google Weather API response: #{data.inspect}"
    
    # Handle the actual Google Weather API response structure
    current_temp_celsius = data['temperature']&.dig('degrees')
    feels_like_celsius = data['feelsLikeTemperature']&.dig('degrees')
    condition_info = data['weatherCondition'] || {}
    wind_info = data['wind'] || {}
    history = data['currentConditionsHistory'] || {}
    
    # Convert temperatures from Celsius to Fahrenheit
    current_temp_f = current_temp_celsius ? celsius_to_fahrenheit(current_temp_celsius) : nil
    feels_like_f = feels_like_celsius ? celsius_to_fahrenheit(feels_like_celsius) : nil
    high_temp_f = history.dig('maxTemperature', 'degrees') ? celsius_to_fahrenheit(history['maxTemperature']['degrees']) : nil
    low_temp_f = history.dig('minTemperature', 'degrees') ? celsius_to_fahrenheit(history['minTemperature']['degrees']) : nil

    WeatherResult.new(
      success: true,
      current_temperature: current_temp_f,
      feels_like_temperature: feels_like_f,
      condition: condition_info.dig('description', 'text') || condition_info['type'] || 'Unknown',
      humidity: data['relativeHumidity'],
      wind_speed: wind_info.dig('speed', 'value'), # km/h from API
      visibility: data.dig('visibility', 'distance'), # km from API
      uv_index: data['uvIndex'],
      high_temperature: high_temp_f,
      low_temperature: low_temp_f,
      forecast_days: [], # Google Weather currentConditions doesn't provide extended forecast
      location_name: 'Location', # API doesn't return location name in this endpoint
      country: data.dig('timeZone', 'id')&.split('/')&.first, # Extract from timezone
      cached: false
    )
  rescue StandardError => e
    Rails.logger.error "Error extracting weather data: #{e.message}"
    Rails.logger.error "Response data: #{data.inspect}"
    api_error("Failed to parse weather data: #{e.message}")
  end

  # Extracts forecast data for multiple days from Google Weather API
  # Note: currentConditions endpoint only provides current day data
  #
  #
  def extract_forecast_data(forecast_days)
    # Google Weather currentConditions API doesn't provide multi-day forecasts
    # This would require a separate call to the forecast endpoint
    []
  end

  # Converts Celsius to Fahrenheit
  #
  #
  def celsius_to_fahrenheit(celsius)
    (celsius * 9.0 / 5.0) + 32.0
  end

  # Creates error result for API failures
  #
  #
  def api_error(message)
    WeatherResult.new(
      success: false,
      error_message: "Google Weather API error: #{message}"
    )
  end

  # Creates error result for network failures
  #
  #
  def network_error(exception)
    Rails.logger.error "Weather network error: #{exception.message}"
    
    WeatherResult.new(
      success: false,
      error_message: 'Network error occurred while fetching weather data'
    )
  end

  # Creates error result for unexpected failures
  #
  #
  def unexpected_error(exception)
    Rails.logger.error "Unexpected weather error: #{exception.message}"
    Rails.logger.error exception.backtrace.join("\n")
    
    WeatherResult.new(
      success: false,
      error_message: 'An unexpected error occurred while fetching weather data'
    )
  end
end