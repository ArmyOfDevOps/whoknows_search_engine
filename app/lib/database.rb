# frozen_string_literal: true

require "pg"

# Opens connections to PostgreSQL and creates the tables.
module Database
  SCHEMA = File.join(__dir__, "..", "db", "schema.sql")

  def self.url
    ENV.fetch("DATABASE_URL", "postgres://whoknows:localdev@localhost:55432/whoknows_test")
  end

  def self.connect
    connection = PG.connect(url)
    connection.exec("SET client_min_messages TO warning")
    connection
  end

  def self.setup
    connection = connect
    connection.exec(File.read(SCHEMA))
  ensure
    connection&.close
  end
end
