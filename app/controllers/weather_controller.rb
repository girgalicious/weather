
class WeatherController < ApplicationController
  def index
  end

  def search
    @address = search_params[:address]
    
    if @address.blank?
      flash.now[:error] = 'Please enter an address'
      render :index, status: :unprocessable_content
      return
    end

    # Geocode the address
    geocoding_result = Google::GeocodingService.call(@address)
    
    unless geocoding_result.success?
      flash.now[:error] = geocoding_result.error_message
      render :index, status: :unprocessable_content
      return
    end

    # Get weather data using coordinates from geocoding
    weather_result = Google::WeatherService.call(
      latitude: geocoding_result.latitude,
      longitude: geocoding_result.longitude,
      postal_code: geocoding_result.postal_code
    )

    unless weather_result.success?
      flash.now[:error] = weather_result.error_message
      render :index, status: :unprocessable_content
      return
    end
    # Success - store results for view
    @geocoding_result = geocoding_result
    @weather_result = weather_result
    @search_successful = true

    render :index
  end

  private

  ##
  # Strong parameters for search
  #
  # @return [ActionController::Parameters] Permitted search parameters
  #
  def search_params
    params.require(:search).permit(:address)
  end
end
