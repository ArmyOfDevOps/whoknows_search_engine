# frozen_string_literal: true

# Builds the OpenAPI specification from the routes Sinatra knows about,
# so the documentation can't drift away from the code.
module OpenAPI
  HTML = { "200" => { "description" => "Successful Response",
                      "content" => { "text/html" => { "schema" => { "type" => "string" } } } } }.freeze

  def self.body(type, schema)
    { type => { "schema" => { "$ref" => "#/components/schemas/#{schema}" } } }
  end

  def self.json_response(schema, extra = {})
    { "200" => { "description" => "Successful Response", "content" => body("application/json", schema) } }
      .merge(extra)
  end

  def self.form(schema)
    { "required" => true, "content" => body("application/x-www-form-urlencoded", schema) }
  end

  VALIDATION = { "422" => { "description" => "Validation Error",
                            "content" => body("application/json", "HTTPValidationError") } }.freeze

  OPERATIONS = {
    "GET /" => { "summary" => "Serve Root Page", "responses" => HTML },
    "GET /weather" => { "summary" => "Serve Weather Page", "responses" => HTML },
    "GET /register" => { "summary" => "Serve Register Page", "responses" => HTML },
    "GET /login" => { "summary" => "Serve Login Page", "responses" => HTML },
    "GET /api/search" => {
      "summary" => "Search",
      "parameters" => [
        { "name" => "q", "in" => "query", "required" => true, "schema" => { "type" => "string" } },
        { "name" => "language", "in" => "query", "required" => false,
          "schema" => { "type" => "string" }, "description" => "Language code (e.g., 'en')" }
      ],
      "responses" => json_response("SearchResponse", "422" => { "description" => "Unprocessable Entity",
                                                                "content" => body("application/json", "AuthResponse") })
    },
    "GET /api/weather" => { "summary" => "Weather", "responses" => json_response("StandardResponse") },
    "POST /api/register" => { "summary" => "Register", "requestBody" => form("RegisterForm"),
                              "responses" => json_response("AuthResponse", VALIDATION) },
    "POST /api/login" => { "summary" => "Login", "requestBody" => form("LoginForm"),
                           "responses" => json_response("AuthResponse", VALIDATION) },
    "GET /api/logout" => { "summary" => "Logout", "responses" => json_response("AuthResponse") }
  }.freeze

  def self.string_fields(*names)
    names.to_h { |name| [name, { "type" => "string" }] }
  end

  SCHEMAS = {
    "AuthResponse" => { "type" => "object",
                        "properties" => { "statusCode" => { "type" => "integer" },
                                          "message" => { "type" => "string" } } },
    "SearchResponse" => { "type" => "object", "required" => ["data"],
                          "properties" => { "data" => { "type" => "array", "items" => { "type" => "object" } } } },
    "StandardResponse" => { "type" => "object", "required" => ["data"],
                            "properties" => { "data" => { "type" => "object" } } },
    "LoginForm" => { "type" => "object", "required" => %w[username password],
                     "properties" => string_fields("username", "password") },
    "RegisterForm" => { "type" => "object", "required" => %w[username email password],
                        "properties" => string_fields("username", "email", "password", "password2") },
    "HTTPValidationError" => { "type" => "object", "properties" => { "detail" => { "type" => "array", "items" => {
      "type" => "object", "properties" => { "loc" => { "type" => "array" }, "msg" => { "type" => "string" },
                                            "type" => { "type" => "string" } }
    } } } }
  }.freeze

  # Every route in the app as "METHOD /path"
  def self.routes(app)
    app.routes.flat_map do |method, list|
      next [] if method == "HEAD"

      list.map { |pattern, *| "#{method} #{pattern}" }
    end
  end

  def self.generate(app)
    paths = Hash.new { |hash, key| hash[key] = {} }
    routes(app).each do |route|
      method, path = route.split(" ", 2)
      paths[path][method.downcase] = OPERATIONS.fetch(route) { { "summary" => "Not part of the course specification" } }
    end
    { "openapi" => "3.1.0", "info" => { "title" => "¿Who Knows?", "version" => "1.0.0" },
      "paths" => paths, "components" => { "schemas" => SCHEMAS } }
  end
end
