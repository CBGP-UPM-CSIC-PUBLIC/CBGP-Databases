# Two stages, to keep the image that goes to production small (fewer packages
# for Trivy to flag and to patch): the gems are compiled in a "build" stage,
# and only the result is copied into a slim runtime image with no compilers.

# ---- build: compile the gems ------------------------------------------------
FROM ruby:3.2.4-slim AS build

RUN echo 'Acquire::ForceIPv4 "true";' > /etc/apt/apt.conf.d/99force-ipv4 && \
    apt-get update -qq && \
    apt-get install -y --no-install-recommends build-essential libyaml-dev libssl-dev && \
    rm -rf /var/lib/apt/lists/*

RUN gem install bundler:2.6.4 --no-document

WORKDIR /server
COPY Gemfile Gemfile.lock* *.gemspec /server/
RUN bundle config set --local without 'development test' && \
    bundle install --jobs=4 --retry=3 && \
    rm -rf /usr/local/bundle/cache

# ---- runtime ------------------------------------------------------------------
FROM ruby:3.2.4-slim

# RACK_ENV=production: Sinatra's production mode, and the settings come only
# from the environment (docker-compose's env_file), never from a .env file.
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    RACK_ENV=production

# What the application itself uses at run time:
#   libraptor2-0      RDF parsing (the rdf-raptor gem loads it)
#   librsvg2-bin      rsvg-convert, which turns the MCP charts into PNG images
#   fonts-dejavu-core a font for the text in those images, and in printed documents
#   python3-pypdf, python3-reportlab
#                     lib/fill_pdf.py, which fills the printable-document templates
RUN echo 'Acquire::ForceIPv4 "true";' > /etc/apt/apt.conf.d/99force-ipv4 && \
    apt-get update -qq && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends libraptor2-0 librsvg2-bin fonts-dejavu-core \
                                               python3-pypdf python3-reportlab && \
    rm -rf /var/lib/apt/lists/*

COPY --from=build /usr/local/bundle /usr/local/bundle

WORKDIR /server
COPY . /server

# Run as an ordinary user, not root. The application writes only its
# stylesheet cache (.sass-cache) and the MCP tools' pictures (mcp-images/,
# mounted from the host by docker-compose.yml) inside /server. The user id is
# fixed at 999 (what useradd gave before) so the host folder can be owned by it:
# sudo install -d -o 999 -g 999 mcp-images
RUN useradd --system --uid 999 --home-dir /server --shell /usr/sbin/nologin cbgp && \
    mkdir -p /server/mcp-images && \
    chown -R cbgp:cbgp /server
USER cbgp

EXPOSE 4567
ENTRYPOINT ["sh", "/server/entrypoint.sh"]
