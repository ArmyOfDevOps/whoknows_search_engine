# frozen_string_literal: true

require "sinatra/base"
require "bcrypt"
require "json"
require "logger"
require "securerandom"
require_relative "lib/database"
require_relative "lib/metrics"
require_relative "lib/weather"

# ¿Who Knows? search engine, rewritten from Flask to Sinatra.
# The routes follow the course's OpenAPI specification (docs/openapi.json).
class WhoKnows < Sinatra::Base
  set :root, __dir__
  set :sessions, true
  set :session_secret, ENV.fetch("SESSION_SECRET") { SecureRandom.hex(64) }
  set :host_authorization, { permitted_hosts: [] }
  set :log, Logger.new($stdout)

  use Metrics::Middleware

  # Pages a user with a leaked password may still open
  OPEN_WHEN_BREACHED = %w[/change-password /api/change-password /api/logout /login /api/login].freeze

  helpers do
    def db
      @db ||= Database.connect
    end

    def current_user
      return nil unless session[:user_id]

      @current_user ||= db.exec_params("SELECT * FROM users WHERE id = $1", [session[:user_id]]).first
    end

    def must_change_password?
      current_user && current_user["must_change_password"] == "t"
    end

    def flash(message)
      (session[:flash] ||= []) << message
    end

    def take_flashes
      session.delete(:flash) || []
    end

    def h(text)
      Rack::Utils.escape_html(text.to_s)
    end

    def json(status_code, body)
      status status_code
      content_type :json
      body.to_json
    end

    def auth_response(status_code, message)
      json(status_code, { statusCode: status_code, message: message })
    end

    # 422 in the same format as the OpenAPI spec (HTTPValidationError)
    def missing_fields(*fields)
      missing = fields.select { |field| params[field].nil? }
      return nil if missing.empty?

      json(422, { detail: missing.map { |f| { loc: ["body", f.to_s], msg: "Field required", type: "missing" } } })
    end

    def search_pages(query, language)
      return [] if query.to_s.strip.empty?

      config = language == "da" ? "danish" : "english"
      results = db.exec_params(
        "SELECT title, url, language, last_updated, content FROM pages " \
        "WHERE language = $1 AND search_vector @@ plainto_tsquery($2::regconfig, $3) " \
        "ORDER BY ts_rank(search_vector, plainto_tsquery($2::regconfig, $3)) DESC LIMIT 30",
        [language, config, query]
      ).to_a
      log_search(query, language, results.size)
      results
    end

    def log_search(query, language, count)
      db.exec_params("INSERT INTO search_logs (query, language, results) VALUES ($1, $2, $3)",
                     [query, language, count])
      settings.log.info("search q=#{query.inspect} language=#{language} results=#{count}")
    end

    # The other numbers must work when the database is down. That is when we need them the most.
    def count_users
      Metrics::USERS.set(db.exec("SELECT COUNT(*) FROM users").getvalue(0, 0).to_i)
    rescue PG::Error => e
      settings.log.error("could not count the users: #{e.message}")
    end

    def register_error
      if params[:username].to_s.empty? then [400, "You have to enter a username"]
      elsif !params[:email].to_s.include?("@") then [400, "You have to enter a valid email address"]
      elsif params[:password].to_s.empty? then [400, "You have to enter a password"]
      elsif params[:password2] && params[:password] != params[:password2]
        [400, "The two passwords do not match"]
      elsif db.exec_params("SELECT 1 FROM users WHERE username = $1", [params[:username]]).ntuples.positive?
        [409, "The username is already taken"]
      end
    end
  end

  # Security breach: users whose password leaked must change it before they can use the site
  before do
    next unless must_change_password? && !OPEN_WHEN_BREACHED.include?(request.path_info)
    next if request.path_info.end_with?(".css", ".js", ".png")

    halt auth_response(403, "You must change your password") if request.path_info.start_with?("/api/")
    redirect "/change-password"
  end

  after do
    @db&.close
  end

  # Pages (HTML)

  get "/" do
    @query = params[:q]
    @language = params[:language] || "en"
    @results = search_pages(@query, @language)
    erb :search
  end

  get "/weather" do
    begin
      @forecast = Weather.forecast
    rescue StandardError => e
      settings.log.warn("weather failed: #{e.message}")
      @forecast = nil
    end
    erb :weather
  end

  get "/about" do
    erb :about
  end

  get "/login" do
    redirect "/" if current_user
    erb :login
  end

  get "/register" do
    redirect "/" if current_user
    erb :register
  end

  get "/change-password" do
    redirect "/login" unless current_user
    erb :change_password
  end

  # API (JSON)

  get "/api/search" do
    return json(422, { statusCode: 422, message: "The query parameter q is required" }) if params[:q].to_s.strip.empty?

    json(200, { data: search_pages(params[:q], params[:language] || "en") })
  end

  get "/api/weather" do
    json(200, { data: Weather.forecast })
  rescue StandardError => e
    settings.log.warn("weather failed: #{e.message}")
    auth_response(503, "The weather service is not available right now")
  end

  post "/api/register" do
    error = missing_fields(:username, :email, :password)
    return error if error

    code, message = register_error
    return auth_response(code, message) if code

    # The email is UNIQUE. If it is already there, nothing is saved and no row comes back.
    user = db.exec_params("INSERT INTO users (username, email, password) VALUES ($1, $2, $3) " \
                          "ON CONFLICT DO NOTHING RETURNING id",
                          [params[:username], params[:email], BCrypt::Password.create(params[:password])]).first
    return auth_response(409, "The email address is already taken") if user.nil?

    session[:user_id] = user["id"].to_i
    flash "You were successfully registered and are now logged in"
    auth_response(200, "You were successfully registered and are now logged in")
  end

  post "/api/login" do
    error = missing_fields(:username, :password)
    return error if error

    user = db.exec_params("SELECT * FROM users WHERE username = $1", [params[:username]]).first
    return auth_response(401, "Invalid username") if user.nil?
    return auth_response(401, "Invalid password") if BCrypt::Password.new(user["password"]) != params[:password]

    session[:user_id] = user["id"].to_i
    flash "You were logged in"
    auth_response(200, "You were logged in")
  end

  get "/api/logout" do
    session.delete(:user_id)
    flash "You were logged out"
    auth_response(200, "You were logged out")
  end

  post "/api/change-password" do
    return auth_response(401, "You are not logged in") unless current_user
    return auth_response(400, "You have to enter a password") if params[:password].to_s.empty?
    return auth_response(400, "The two passwords do not match") if params[:password] != params[:password2]
    if BCrypt::Password.new(current_user["password"]) == params[:password]
      return auth_response(400, "The new password must be different from the old one")
    end

    db.exec_params("UPDATE users SET password = $1, must_change_password = FALSE WHERE id = $2",
                   [BCrypt::Password.create(params[:password]), current_user["id"]])
    flash "Your password was changed"
    auth_response(200, "Your password was changed")
  end

  get "/metrics" do
    content_type "text/plain; version=0.0.4"
    count_users
    Metrics.export
  end
end
