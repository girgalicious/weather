require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_record/railtie" if defined?(ActiveRecord)
require "action_controller/railtie"
require "action_view/railtie"

Bundler.require(*Rails.groups)

module Weather
  class Application < Rails::Application
    config.load_defaults 8.1

    # Skip unused frameworks
    config.active_record.sqlite3_production_warning = false if defined?(ActiveRecord)
    
    # API-only configuration for a minimal setup
    config.api_only = false # Keep false since we have views
    
    # Disable generators we don't need
    config.generators do |g|
      g.skip_routes false
      g.helper false
      g.assets false
    end
  end
end
