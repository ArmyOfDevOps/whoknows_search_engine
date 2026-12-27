# frozen_string_literal: true

RSpec.describe WhoKnows do
  def app
    WhoKnows
  end

  def json
    JSON.parse(last_response.body)
  end

  def sql(query, params = [])
    connection = Database.connect
    result = connection.exec_params(query, params).to_a
    connection.close
    result
  end

  def register(username, password, password2: password, email: "#{username}@example.com")
    post "/api/register", username: username, password: password, password2: password2, email: email
  end

  def login(username, password)
    post "/api/login", username: username, password: password
  end

  def add_page(title, language, content)
    sql("INSERT INTO pages (title, url, language, content) VALUES ($1, $2, $3, $4)",
        [title, "https://#{language}.example.com/#{title}", language, content])
  end

  describe "HTML pages from the OpenAPI spec" do
    %w[/ /register /login /about].each do |path|
      it "GET #{path} returns 200" do
        get path
        expect(last_response.status).to eq(200)
        expect(last_response.content_type).to include("text/html")
      end
    end

    it "keeps the elements the simulator uses" do
      get "/"
      expect(last_response.body).to include('id="search-input"', 'id="search-button"', 'id="nav-login"')
      get "/login"
      expect(last_response.body).to include('name="username"', 'name="password"', 'id="login-button"')
    end
  end

  describe "POST /api/register" do
    it "registers, logs the user in and returns an AuthResponse" do
      register("user1", "default")
      expect(last_response.status).to eq(200)
      expect(json).to eq("statusCode" => 200, "message" => "You were successfully registered and are now logged in")
      get "/"
      expect(last_response.body).to include('id="nav-logout"', "Log out [user1]")
    end

    it "returns the right errors" do
      register("user1", "default")
      expect(register("user1", "default").status).to eq(409)
      expect(json["message"]).to eq("The username is already taken")
      expect(register("", "default").status).to eq(400)
      expect(register("meh", "x", password2: "y").status).to eq(400)
      expect(json["message"]).to eq("The two passwords do not match")
      expect(register("meh", "foo", email: "broken").status).to eq(400)
    end

    it "answers 409 when the email is already taken" do
      register("user1", "default", email: "same@example.com")
      expect(register("user2", "default", email: "same@example.com").status).to eq(409)
      expect(json["message"]).to eq("The email address is already taken")
    end

    it "returns 422 when a required field is missing" do
      post "/api/register", username: "user1"
      expect(last_response.status).to eq(422)
      expect(json["detail"].map { |d| d["loc"] }).to eq([%w[body email], %w[body password]])
    end

    it "stores a bcrypt hash, not the password" do
      register("user1", "default")
      expect(sql("SELECT password FROM users")[0]["password"]).to start_with("$2a$")
    end
  end

  describe "login and logout" do
    before { register("user1", "default") }

    it "logs in and out" do
      get "/api/logout"
      expect(json).to eq("statusCode" => 200, "message" => "You were logged out")
      login("user1", "default")
      expect(json).to eq("statusCode" => 200, "message" => "You were logged in")
    end

    it "rejects a wrong password or username with 401" do
      expect(login("user1", "wrong").status).to eq(401)
      expect(json["message"]).to eq("Invalid password")
      expect(login("user2", "wrong").status).to eq(401)
      expect(json["message"]).to eq("Invalid username")
    end
  end

  describe "GET /api/search" do
    before do
      add_page("Python", "en", "Python is a programming language")
      add_page("Python dansk", "da", "Python er et programmeringssprog")
    end

    it "returns English results in data" do
      get "/api/search", q: "python"
      expect(json["data"].map { |r| r["title"] }).to eq(["Python"])
    end

    it "returns Danish results with language=da" do
      get "/api/search", q: "programmeringssprog", language: "da"
      expect(json["data"].size).to eq(1)
    end

    it "finds two pages with the same title" do
      add_page("Git", "en", "Git is a version control system")
      add_page("Git", "da", "Git er et versionsstyringssystem")
      get "/api/search", q: "git", language: "en"
      expect(json["data"].size).to eq(1)
      get "/api/search", q: "git", language: "da"
      expect(json["data"].size).to eq(1)
    end

    it "returns 422 without q" do
      get "/api/search"
      expect(last_response.status).to eq(422)
      expect(json["statusCode"]).to eq(422)
    end

    it "does not break on SQL injection attempts" do
      get "/api/search", q: "what's ' OR '1'='1"
      expect(last_response.status).to eq(200)
      expect(json["data"]).to eq([])
    end

    it "logs every search" do
      get "/api/search", q: "python"
      expect(sql("SELECT query, results FROM search_logs")).to eq([{ "query" => "python", "results" => "1" }])
    end

    it "shows results on the search page" do
      get "/", q: "python"
      expect(last_response.body).to include("search-result-title")
    end
  end

  describe "weather" do
    let(:open_meteo) do
      { daily: { time: ["2026-12-17"], weather_code: [61], temperature_2m_max: [6.1],
                 temperature_2m_min: [2.3], precipitation_sum: [4.2] } }.to_json
    end

    it "GET /api/weather returns the forecast in data" do
      stub_request(:get, /api.open-meteo.com/).to_return(body: open_meteo)
      get "/api/weather"
      expect(json["data"]["days"][0]).to include("description" => "Rain", "max_temperature" => 6.1)
    end

    it "caches the forecast, so the weather service is only called once" do
      stub = stub_request(:get, /api.open-meteo.com/).to_return(body: open_meteo)
      3.times { get "/api/weather" }
      expect(stub).to have_been_requested.once
    end

    it "GET /weather shows the forecast" do
      stub_request(:get, /api.open-meteo.com/).to_return(body: open_meteo)
      get "/weather"
      expect(last_response.body).to include("Rain")
    end

    it "returns 503 and writes it in the log when the weather service is down" do
      stub_request(:get, /api.open-meteo.com/).to_return(status: 500)
      expect(WhoKnows.log).to receive(:warn).with("weather failed: Open-Meteo answered 500")
      get "/api/weather"
      expect(last_response.status).to eq(503)
    end

    it "waits a minute before it asks again after an error" do
      stub = stub_request(:get, /api.open-meteo.com/).to_return(status: 500)
      3.times { get "/api/weather" }
      expect(stub).to have_been_requested.once
    end

    it "keeps the old forecast when the weather service stops answering" do
      stub = stub_request(:get, /api.open-meteo.com/).to_return({ body: open_meteo }, { status: 500 })
      get "/api/weather"
      allow(Time).to receive(:now).and_return(Time.now + 601)
      get "/api/weather"
      expect(stub).to have_been_requested.twice
      expect(json["data"]["days"][0]).to include("description" => "Rain")
    end

    it "lets only one visitor wait when the weather service is slow" do
      stub_request(:get, /api.open-meteo.com/).to_return do
        sleep 1
        { body: open_meteo }
      end
      first = Thread.new { Weather.forecast(WhoKnows.log) }
      sleep 0.3
      expect(Weather.forecast(WhoKnows.log)).to be_nil
      expect(first.value[:city]).to eq("Copenhagen")
    end
  end

  describe "security breach" do
    before do
      register("leaked", "old-password")
      sql("UPDATE users SET must_change_password = TRUE WHERE username = 'leaked'")
    end

    it "forces the user to change password before using the site" do
      get "/"
      expect(last_response.location).to end_with("/change-password")
      get "/api/search", q: "python"
      expect(last_response.status).to eq(403)
    end

    it "does not accept the leaked password again" do
      post "/api/change-password", password: "old-password", password2: "old-password"
      expect(last_response.status).to eq(400)
      expect(json["message"]).to eq("The new password must be different from the old one")
      get "/"
      expect(last_response.location).to end_with("/change-password")
    end

    it "lets the user in again after the password is changed" do
      post "/api/change-password", password: "new-password", password2: "new-password"
      expect(last_response.status).to eq(200)
      get "/"
      expect(last_response.status).to eq(200)
      get "/api/logout"
      expect(login("leaked", "new-password").status).to eq(200)
    end
  end

  describe "GET /metrics" do
    it "exposes Prometheus metrics" do
      get "/api/search", q: "python"
      get "/metrics"
      expect(last_response.body).to include("whoknows_http_requests_total", "whoknows_searches_total",
                                            "whoknows_users 0.0")
    end

    it "counts searches in unknown languages as other" do
      get "/api/search", q: "python", language: "klingon"
      get "/metrics"
      expect(last_response.body).to include('whoknows_searches_total{language="other"}')
      expect(last_response.body).not_to include("klingon")
    end

    it "still works when the database is down" do
      allow(Database).to receive(:connect).and_raise(PG::ConnectionBad)
      get "/metrics"
      expect(last_response.status).to eq(200)
      expect(last_response.body).to include("whoknows_http_requests_total")
    end

    it "does not count a search with a broken % in the address" do
      get "/api/search?q=100%"
      expect(last_response.status).to eq(400)
    end
  end
end
