# syntax=docker/dockerfile:1
# Production image for Coolify (or any Docker host).
# Build: docker build -t augmented-battles .
# Run:   needs DATABASE_URL, REDIS_URL, RAILS_MASTER_KEY (see DEPLOY.md)

ARG RUBY_VERSION=3.1.2

# Node + Yarn are only needed at build time to bundle the JS with webpack
FROM node:20-bullseye-slim AS node

FROM ruby:${RUBY_VERSION}-slim-bullseye AS base
WORKDIR /rails
ENV RAILS_ENV=production \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_WITHOUT="development:test" \
    RAILS_SERVE_STATIC_FILES=true \
    RAILS_LOG_TO_STDOUT=true

# Ruby 3.1.2 images are only published on Debian bullseye, which is end-of-life:
# its packages now live on archive.debian.org
RUN printf '%s\n' \
      'deb http://archive.debian.org/debian bullseye main' \
      'deb http://archive.debian.org/debian-security bullseye-security main' \
      > /etc/apt/sources.list && \
    rm -f /etc/apt/sources.list.d/*

# Ruby 3.1.2 ships RubyGems 3.3.7, too old for current nokogiri/bundler
RUN gem update --system 3.6.3 --no-document && \
    gem install bundler -v 2.6.8 --no-document

# ---------------------------------------------------------------------------
FROM base AS build

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libpq-dev pkg-config && \
    rm -rf /var/lib/apt/lists/*

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /opt/ /opt/
RUN ln -s /opt/yarn-v*/bin/yarn /usr/local/bin/yarn

COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git

COPY package.json yarn.lock ./
RUN yarn install --frozen-lockfile

COPY . .

# Rails 7.0 needs a secret_key_base to boot; a dummy one is enough to compile assets
RUN SECRET_KEY_BASE=precompile_dummy ./bin/rails assets:precompile && \
    rm -rf node_modules tmp/cache

# ---------------------------------------------------------------------------
FROM base

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libpq5 && \
    rm -rf /var/lib/apt/lists/*

COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails

RUN useradd rails --create-home --shell /bin/bash && \
    mkdir -p db log storage tmp/pids && \
    chown -R rails:rails db log storage tmp
USER rails:rails

ENTRYPOINT ["/rails/bin/docker-entrypoint"]

EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD curl -fsS http://localhost:3000/up || exit 1
CMD ["./bin/rails", "server", "-b", "0.0.0.0"]
