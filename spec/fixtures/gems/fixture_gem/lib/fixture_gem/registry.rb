# frozen_string_literal: true

module FixtureGem
  # Holds every known widget.
  class Registry
    # Raised when a widget is missing. YARD sees this as a constant, not a
    # class.
    NotFound = Class.new(Error)

    # Fetches a widget by name.
    def fetch(name)
    end

    # Looks up a `Symbol` name, or a {FixtureGem::Widget}.
    def lookup(name)
    end

    # Rebuilds the entire registry from scratch by scanning every configured
    # widget source directory and merging the discovered widget definitions
    # into a single canonical collection that is ready for fetching
    def rebuild
    end

    def clear
    end
  end
end
