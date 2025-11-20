source "https://rubygems.org"

# Core Rails
gem "rails", "~> 8.1.1"

# Web server
gem "puma", ">= 5.0"

# HTTP client for API calls
gem "faraday"
gem "faraday-retry"

# Environment variables
gem "dotenv-rails"

# Reduces boot times through caching
gem "bootsnap", require: false

group :development, :test do
  # Testing framework
  gem "rspec-rails", "~> 6.0"
  
  # HTTP request mocking for tests
  gem "webmock"
end

group :test do
  # Controller testing support
  gem "rails-controller-testing"
end
