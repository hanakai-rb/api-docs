# frozen_string_literal: true

module APIDocs
  module Steps
    # Fails the build when an internal link in the built HTML has no target (see LinkCheck). It runs
    # after `rake build`, in CI and by hand.
    class CheckLinks
      Failed = Class.new(StandardError)

      # Dead links to list before "and N more".
      SHOWN = 50

      def initialize(link_check: LinkCheck.new)
        @link_check = link_check
      end

      def call
        dead = @link_check.call
        if dead.empty?
          puts "✓ links (#{@link_check.page_count} pages, no dead internal links)"
          return
        end

        dead.first(SHOWN).each { warn "  ✗ #{it.page} → #{it.url}" }
        warn "  … and #{dead.size - SHOWN} more" if dead.size > SHOWN
        raise Failed, "#{dead.size} dead internal link(s)"
      end
    end
  end
end
