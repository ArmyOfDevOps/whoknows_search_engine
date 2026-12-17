# frozen_string_literal: true

require "net/http"
require "json"

# Forecast for Copenhagen from Open-Meteo (free, no API key).
# The result is cached for 10 minutes, so many users only cause one call per 10 minutes.
module Weather
  URL = URI("https://api.open-meteo.com/v1/forecast?latitude=55.68&longitude=12.57" \
            "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum" \
            "&timezone=Europe%2FCopenhagen")
  CACHE_SECONDS = 600

  DESCRIPTIONS = {
    0..0 => "Clear sky", 1..3 => "Partly cloudy", 45..48 => "Fog", 51..57 => "Drizzle",
    61..67 => "Rain", 71..77 => "Snow", 80..82 => "Rain showers", 85..86 => "Snow showers",
    95..99 => "Thunderstorm"
  }.freeze

  @mutex = Mutex.new

  def self.forecast
    @mutex.synchronize do
      if @cached.nil? || Time.now - @fetched_at > CACHE_SECONDS
        @cached = fetch
        @fetched_at = Time.now
      end
      @cached
    end
  end

  def self.clear_cache
    @mutex.synchronize { @cached = nil }
  end

  def self.fetch
    response = Net::HTTP.start(URL.host, URL.port, use_ssl: true, open_timeout: 3, read_timeout: 3) do |http|
      http.get(URL.request_uri)
    end
    raise "Open-Meteo answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    { city: "Copenhagen", days: days(JSON.parse(response.body)["daily"]) }
  end

  def self.days(daily)
    daily["time"].each_with_index.map do |date, i|
      { date: date,
        description: describe(daily["weather_code"][i]),
        max_temperature: daily["temperature_2m_max"][i],
        min_temperature: daily["temperature_2m_min"][i],
        precipitation: daily["precipitation_sum"][i] }
    end
  end

  def self.describe(code)
    DESCRIPTIONS.find { |range, _| range.include?(code) }&.last || "Unknown"
  end
end
