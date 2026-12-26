# frozen_string_literal: true

module FixtureGem
  # A widget that frobnicates. Stored in a {FixtureGem::Registry}, sometimes
  # via {FixtureGem::Registry the registry}. Not to be confused with
  # {FixtureGem::Missing::Ref}.
  class Widget < Error
    include Helpers::Mixin

    # The size used when none is given.
    DEFAULT_SIZE = 3

    # @api private
    SECRET = "hidden"

    # Builds a widget of the given size.
    #
    # @param size [Integer, nil] the size to build at
    # @return [FixtureGem::Widget] the new widget
    # @raise [FixtureGem::Error] when the size is negative
    # @example Building a small widget
    #   FixtureGem::Widget.build(2)
    def self.build(size = nil)
    end

    # Stores a part.
    #
    # @example
    #   widget[:knob] = Knob.new
    def []=(key, value)
    end

    # Renders the widget somewhere.
    #
    #     widget.render(io: $stdout, **{force: true})
    def render(io:, force: false)
    end
    alias_method :draw, :render

    private

    def internals
    end
  end
end
