# frozen_string_literal: true

ENV["APP_ENV"] = "test"
ENV["DATABASE_URL"] ||= "postgres://whoknows:localdev@localhost:55432/whoknows_test"

require "rack/test"
require "webmock/rspec"
require_relative "../app"

Database.setup
WhoKnows.set :search_log, Logger.new(nil)

RSpec.configure do |config|
  config.include Rack::Test::Methods

  # Every test starts with empty tables and no cached weather
  config.before do
    connection = Database.connect
    connection.exec("TRUNCATE users, pages, search_logs RESTART IDENTITY")
    connection.close
    Weather.clear_cache
  end
end
