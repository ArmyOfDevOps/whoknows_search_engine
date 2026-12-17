# frozen_string_literal: true

# Scrapes the pages in scraper/urls.txt and saves them in the pages table.
#   bundle exec ruby bin/scrape.rb           scrape and index all pages
#   bundle exec ruby bin/scrape.rb --report  show the top searches that found nothing

require "net/http"
require "nokogiri"
require_relative "../lib/database"

URLS_FILE = File.join(__dir__, "..", "scraper", "urls.txt")
USER_AGENT = "WhoKnowsBot/1.0 (+https://github.com/ArmyOfDevOps/whoknows_search_engine)"

def fetch(url)
  uri = URI(url)
  response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
    http.get(uri.request_uri, "User-Agent" => USER_AGENT)
  end
  raise "#{response.code} from #{url}" unless response.is_a?(Net::HTTPSuccess)

  response.body.force_encoding("UTF-8")
end

def parse(html)
  doc = Nokogiri::HTML(html)
  title = doc.at_css("h1")&.text&.strip || doc.title
  paragraphs = doc.css("#mw-content-text p").map { |p| p.text.gsub(/\[\d+\]/, "").strip }.reject(&:empty?)
  [title, paragraphs.join("\n")[0, 20_000]]
end

def save(db, title, url, language, content)
  db.exec_params(<<~SQL, [title, url, language, content])
    INSERT INTO pages (title, url, language, last_updated, content) VALUES ($1, $2, $3, NOW(), $4)
    ON CONFLICT (url) DO UPDATE SET title = $1, language = $3, last_updated = NOW(), content = $4
  SQL
end

def scrape(db)
  lines = File.readlines(URLS_FILE, chomp: true).reject { |l| l.start_with?("#") || l.strip.empty? }
  lines.each do |line|
    language, url = line.split(" ", 2)
    title, content = parse(fetch(URI::DEFAULT_PARSER.escape(url)))
    save(db, title, url, language, content)
    puts "saved #{language} #{title} (#{content.length} characters)"
    sleep 1 # be polite to the website
  rescue StandardError => e
    warn "skipped #{url}: #{e.message}"
  end
end

def report(db)
  rows = db.exec(<<~SQL)
    SELECT query, language, COUNT(*) AS searches FROM search_logs WHERE results = 0
    GROUP BY query, language ORDER BY searches DESC LIMIT 20
  SQL
  rows.each { |row| puts "#{row['searches'].rjust(5)}  #{row['language']}  #{row['query']}" }
end

db = Database.connect
Database.setup
ARGV.include?("--report") ? report(db) : scrape(db)
db.close
