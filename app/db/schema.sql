-- Runs at every start, so every statement must be safe to run again.

CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  email TEXT NOT NULL UNIQUE,
  password TEXT NOT NULL,
  must_change_password BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS pages (
  title TEXT PRIMARY KEY,
  url TEXT NOT NULL UNIQUE,
  language TEXT NOT NULL DEFAULT 'en' CHECK (language IN ('en', 'da')),
  last_updated TIMESTAMP,
  content TEXT NOT NULL,
  -- Full-text search column, kept up to date by Postgres itself
  search_vector TSVECTOR GENERATED ALWAYS AS (
    to_tsvector(
      CASE WHEN language = 'da' THEN 'danish'::regconfig ELSE 'english'::regconfig END,
      title || ' ' || content
    )
  ) STORED
);

-- Indexes: GIN for full-text search, B-tree for filtering on language
CREATE INDEX IF NOT EXISTS pages_search_vector_idx ON pages USING GIN (search_vector);
CREATE INDEX IF NOT EXISTS pages_language_idx ON pages (language);

-- Every search is logged, so we can see what users look for (let_them_search)
CREATE TABLE IF NOT EXISTS search_logs (
  id SERIAL PRIMARY KEY,
  query TEXT NOT NULL,
  language TEXT NOT NULL,
  results INTEGER NOT NULL,
  searched_at TIMESTAMP NOT NULL DEFAULT NOW()
);
