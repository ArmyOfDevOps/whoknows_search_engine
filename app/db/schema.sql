-- Runs at every start, so every statement must be safe to run again.

CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  email TEXT NOT NULL UNIQUE,
  password TEXT NOT NULL,
  must_change_password BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS pages (
  title TEXT NOT NULL,
  url TEXT CONSTRAINT pages_url_key PRIMARY KEY,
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

-- An older database has the title as the key. But the English and the Danish page about Git have the
-- same title, so that key must go. The new key has another name, so it stays.
ALTER TABLE pages DROP CONSTRAINT IF EXISTS pages_pkey;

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
