# frozen_string_literal: true

module APIDocs
  # Every catalog gem's namespace pages, in each gem's newest version. With it, a page can link to a
  # class that is in a different gem (a superclass, a mixin such as Dry::Configurable on
  # Hanami::View, a `{Ref}`, a type in a tag). Steps::RenderGems builds it in a first pass, before
  # it extracts any gem, and the Extractor consults it when a link target has no page in the gem
  # being extracted.
  #
  # Which gem's page a path links to, in order:
  #
  # 1. The gem that owns the path *by name*: the path sits under a namespace that matches the gem's
  #    name, comparing alphanumerics only (Dry::Types::Type → dry-types, ROM::SQL::Relation →
  #    rom-sql, Hanami::View → hanami-view, Hanami::Action → hanami when no hanami-action page has
  #    it). When several gems own a path that way, the one that owns the longest leading namespace
  #    wins (Hanami::View::Part → hanami-view, not hanami).
  # 2. Else, for a path that is not top-level, the one gem that has a page for it: a gem can define
  #    classes outside its own namespace (Hanami::Diagnostics in hanami-webconsole,
  #    ROM::Plugins::Relation::SQL::Postgres in rom-sql). When several gems have a page for it and
  #    none owns it by name (Hanami::Middleware::Error in hanami-router and hanami-utils), there is
  #    no link: no rule says which gem is right.
  # 3. Else no link. A top-level constant links only by name: hanami-utils defines a top-level
  #    `Boolean`, but a `@return [Boolean]` in dry-types means Ruby's true or false, not that class.
  class PageIndex
    # @param pages [Hash{String => Hash{String => String}}] gem name =>
    #   { namespace path => page URL } in the gem's newest version
    def initialize(pages = {})
      @pages = pages
      @urls = Hash.new { |h, k| h[k] = {} }
      pages.each do |gem_name, urls|
        urls.each { |path, url| @urls[path][gem_name] = url }
      end
    end

    # The index of every gem but one: a gem's own links resolve locally.
    def without(gem_name) = self.class.new(@pages.except(gem_name))

    # The page for a namespace path in the gem that it belongs to (see above), or nil.
    def url_for(path)
      path = path.delete_prefix("::")
      by_gem = @urls.fetch(path, {})
      owner = by_gem.keys.max_by { owned_depth(it, path) }
      return by_gem[owner] if owner && owned_depth(owner, path).positive?

      by_gem.values.first if by_gem.size == 1 && path.include?("::")
    end

    private

    # The number of the path's leading namespaces that the gem's name matches, or 0 when it matches
    # none. "dry-types" owns "Dry::Types" and "Dry::Types::Type" (2); "rom" owns "ROM::Relation" (1)
    # but not "Romulus" (0).
    def owned_depth(gem_name, path)
      name = normalize(gem_name)
      segments = path.split("::")
      (1..segments.size).select { normalize(segments.first(it).join) == name }.max.to_i
    end

    def normalize(str) = str.gsub(/[^a-z0-9]/i, "").downcase
  end
end
