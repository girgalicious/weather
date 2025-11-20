# Weather App

![Weather App Screenshot](weather.png)

Simple Rails app that shows weather for any address.

## Setup

```bash
bundle install
cp .env.example .env
# Add your GOOGLE_MAPS_API_KEY to .env
rails server
```

Visit http://localhost:3000

## What it does

- Enter an address
- Get current weather data
- Shows temperature, conditions, humidity, etc.
- Caches results for 30 minutes

## APIs used

- Google Geocoding API (address → coordinates)
- Google Weather API (coordinates → weather data)

## Tests

```bash
bundle exec rspec
```

## Tech

- Rails 8.1
- Minimal dependencies (9 gems)
- Service objects for API calls
- Memory caching
- WebMock for testing
