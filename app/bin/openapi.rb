# frozen_string_literal: true

# Writes docs/openapi.json from the routes in app.rb:  bundle exec ruby bin/openapi.rb
require "json"
require_relative "../app"
require_relative "../lib/openapi"

path = File.join(__dir__, "..", "..", "docs", "openapi.json")
File.write(path, "#{JSON.pretty_generate(OpenAPI.generate(WhoKnows))}\n")
puts "wrote #{File.expand_path(path)}"
