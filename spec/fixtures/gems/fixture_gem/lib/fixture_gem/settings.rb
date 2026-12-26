# frozen_string_literal: true

module FixtureGem
  # Widget settings, built on {Dry::Configurable}. Values are
  # {Dry::Types::Type types}; see also {Unknown::Gem::Thing}.
  class Settings < Dry::Struct
    include Dry::Configurable

    # Reads a setting.
    #
    # @param type [Dry::Types::Type] the setting's type
    # @return [Registry] the registry it came from
    # @raise [Dry::Struct::Error] when the setting is missing
    def read(type)
    end
  end
end
