# frozen_string_literal: true

source "https://rubygems.org"

# YARD parses the gems' documentation comments; we render all HTML ourselves.
gem "yard", "~> 0.9.44"

# Markup providers YARD uses for READMEs and markdown docstrings.
gem "redcarpet"
gem "kramdown"

# Colors the code blocks in READMEs and docstrings, the way the site colors its guides:
# commonmarker's syntax highlighter gives spans with the classes that the site kit's content.css
# styles.
gem "commonmarker", "~> 2.6"

# Renders every page from ERB templates (views, exposures, partials, layout).
gem "hanami-view", "~> 3.0.0"

gem "zeitwerk"

# stdlib logger, declared explicitly (a default gem only until Ruby 3.5).
gem "logger"

# The Tailwind v4 standalone CLI, vendored as a Ruby gem so the whole build runs under Bundler with
# no Node toolchain. Invoked via `bundle exec tailwindcss`.
gem "tailwindcss-ruby", "~> 4.0"

group :development do
  gem "rake"
  # The web server of `rake serve`.
  gem "webrick"
  gem "rspec"
  gem "standard"
  gem "standard-performance"
end
