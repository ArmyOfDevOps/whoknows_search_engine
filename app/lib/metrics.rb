# frozen_string_literal: true

require "prometheus/client"
require "prometheus/client/formats/text"

# Prometheus metrics for the app. Prometheus scrapes them from GET /metrics.
module Metrics
  KNOWN_PATHS = %w[/ /weather /about /login /register /change-password /api/search /api/weather
                   /api/login /api/register /api/logout /api/change-password].freeze
  KNOWN_LANGUAGES = %w[en da].freeze

  REGISTRY = Prometheus::Client::Registry.new
  REQUESTS = REGISTRY.counter(:whoknows_http_requests_total,
                              docstring: "Number of HTTP requests",
                              labels: %i[method path status])
  DURATION = REGISTRY.histogram(:whoknows_http_request_duration_seconds,
                                docstring: "Time spent answering HTTP requests",
                                labels: [:path])
  SEARCHES = REGISTRY.counter(:whoknows_searches_total,
                              docstring: "Number of searches",
                              labels: [:language])
  USERS = REGISTRY.gauge(:whoknows_users, docstring: "Number of registered users")

  def self.export
    Prometheus::Client::Formats::Text.marshal(REGISTRY)
  end

  # Rack middleware that counts every request and measures how long it takes.
  class Middleware
    def initialize(app)
      @app = app
    end

    def call(env)
      start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      status, headers, body = @app.call(env)
      record(env, status, Process.clock_gettime(Process::CLOCK_MONOTONIC) - start)
      [status, headers, body]
    end

    private

    def record(env, status, seconds)
      path = KNOWN_PATHS.include?(env["PATH_INFO"]) ? env["PATH_INFO"] : "other"
      REQUESTS.increment(labels: { method: env["REQUEST_METHOD"], path: path, status: status.to_s })
      DURATION.observe(seconds, labels: { path: path })
      count_search(env) if status == 200 && %w[/ /api/search].include?(path)
    end

    def count_search(env)
      params = Rack::Utils.parse_query(env["QUERY_STRING"])
      return if params["q"].to_s.strip.empty?

      language = params["language"] || "en"
      SEARCHES.increment(labels: { language: KNOWN_LANGUAGES.include?(language) ? language : "other" })
    end
  end
end
