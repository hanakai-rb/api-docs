# frozen_string_literal: true

module FixtureGem
  # Helper behaviors. Carries a public constant, so this module is documented
  # in its own right (NOT collapsible, unlike the top-level FixtureGem).
  module Helpers
    # The tag helpers wrap their output in.
    WRAPPER_TAG = "div"

    # Behavior mixed into {FixtureGem::Widget}.
    module Mixin
      # Greets whoever is nearby.
      def greet
      end
    end

    # Empty pass-through container (no methods/constants of its own), so it
    # collapses out of the nav — exercising a node labeled by its path
    # relative to the nearest visible ancestor (Helpers).
    module Extras
      # A documented class two namespaces below its nearest visible ancestor.
      # Its links were written for another site: [the guide](/gems/dry-monads)
      # and [monads](dry-monads) are dead here; [the site](https://dry-rb.org)
      # and [the top](#top) still work.
      class Formatter
      end
    end
  end
end
