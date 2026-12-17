# frozen_string_literal: true

require_relative "../lib/openapi"

RSpec.describe OpenAPI do
  # The 9 operations in the course's openapi.json
  let(:course_spec) do
    ["GET /", "GET /weather", "GET /register", "GET /login", "GET /api/search",
     "GET /api/weather", "POST /api/register", "POST /api/login", "GET /api/logout"]
  end

  it "has a route in the app for every operation in the course specification" do
    expect(described_class.routes(WhoKnows)).to include(*course_spec)
  end

  it "documents every operation in the course specification" do
    spec = described_class.generate(WhoKnows)
    course_spec.each do |operation|
      method, path = operation.split
      expect(spec["paths"][path][method.downcase]["summary"]).not_to eq("Not part of the course specification")
    end
  end
end
