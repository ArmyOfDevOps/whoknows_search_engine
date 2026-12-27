# Base: Ruby plus the PostgreSQL client library
FROM ruby:4.0-slim AS base
WORKDIR /app
# hadolint ignore=DL3008
RUN apt-get update \
    && apt-get install -y --no-install-recommends libpq5 \
    && rm -rf /var/lib/apt/lists/*

# Build: compile the gems that need a C compiler (bcrypt, puma, pg)
FROM base AS build
# hadolint ignore=DL3008
RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential libpq-dev \
    && rm -rf /var/lib/apt/lists/*
ENV BUNDLE_WITHOUT="development:test"
COPY Gemfile Gemfile.lock ./
RUN bundle install

# Dev: all gems, the code is mounted from the host and reloads on change (compose.dev.yaml)
FROM build AS dev
ENV BUNDLE_WITHOUT=""
RUN bundle install
CMD ["bundle", "exec", "rerun", "--background", "--", "rackup", "-p", "8080", "-o", "0.0.0.0"]

# Prod: only Ruby, the installed gems and the app, running as a normal user.
# RACK_ENV=production stops rackup from logging every request with the IP address and the search text.
FROM base AS prod
RUN useradd --uid 1000 --create-home whoknows
ENV BUNDLE_WITHOUT="development:test" \
    APP_ENV=production \
    RACK_ENV=production
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY . .
USER 1000
EXPOSE 8080
CMD ["bundle", "exec", "rackup", "-p", "8080", "-o", "0.0.0.0"]
