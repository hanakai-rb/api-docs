# frozen_string_literal: true

require "logger"
require "yard"

module APIDocs
  # Extracts one gem@version's documentation from its source into a Doc::Library. No other class
  # uses YARD. This one uses the YARD registry (one for the whole process), parses the checkout,
  # resolves cross-refs and renders docstring markdown. The library it returns is plain data, so the
  # rendering does not use YARD.
  #
  # Make a new instance for each gem@version. `call` clears the registry: a library that an earlier
  # instance returned stays valid, but do not use the earlier instance again.
  class Extractor
    KIND_LABELS = {class: "Class", module: "Module", constant: "Constant"}.freeze

    # The longest raw-text search snippet. A longer one is cut at a word boundary.
    SNIPPET_MAX = 160

    # A constant path, as a `{Ref}` or a tag type may name a namespace: "Dry::Configurable",
    # "::Hanami::View". Not "Array<String>", not "#call".
    CONSTANT_PATH = /\A(?:::)?[A-Z]\w*(?:::[A-Z]\w*)*\z/

    # A directory that holds the files a gem's generators copy into an app (rom-rails'
    # `ApplicationModel`, hanami-minitest's `RequestTest`). They match the lib globs, but they are
    # not the gem's API, so they are not parsed. The same name is the rule in Rails and Thor
    # generators.
    TEMPLATES_DIR = "templates"

    # The files that `lib_globs` match in the current directory, except those under a templates
    # directory.
    def self.source_files(lib_globs)
      lib_globs.flat_map { Dir.glob(it) }.reject { File.dirname(it).split("/").include?(TEMPLATES_DIR) }
    end

    # @param other_gems [PageIndex] the other catalog gems' pages, for links
    #   to a class that has no page in this gem
    def initialize(source:, version:, other_gems: PageIndex.new)
      @source = source
      @version = version
      @other_gems = other_gems
      @urls = Urls.for_version(source.name, version.label)
      @github = GitHubUrls.new(repo: source.repo, ref: version.ref)
      @docstrings = Docstrings.new(resolve_ref: method(:resolve_ref))
    end

    # The first pass of a build (see PageIndex): parse only, and return the page URL of each
    # namespace that gets a page.
    # @return [Hash{String => String}] namespace path => page URL
    def page_urls(checkout_path)
      parse(checkout_path).to_h { [it.path, urls.page_url(it.path)] }
    end

    # @return [Doc::Library]
    def call(checkout_path)
      tree = SourceTree.new(source:, path: checkout_path)
      yard_namespaces = parse(checkout_path)

      # The paths that get a page. Each link is checked against them, so that no link goes to a page
      # that does not exist (for a superclass like StandardError). A target in another catalog gem
      # links through `other_gems`.
      @pages = yard_namespaces.map(&:path).to_set

      Doc::Library.new(
        gem_name: source.name,
        version: version.label,
        family: source.family,
        theme: source.theme,
        base_url: urls.base_url,
        overview_url: urls.overview_url,
        search_index_url: urls.search_index_url,
        overview: overview(tree),
        namespaces: yard_namespaces.map { namespace_doc(it) },
        nav_nodes: nav_nodes(yard_namespaces),
        search_entries: search_entries(yard_namespaces)
      )
    end

    private

    attr_reader :source, :version, :other_gems, :urls, :github, :docstrings, :pages

    # ── overview ────────────────────────────────────────────────────────────

    def overview(tree)
      readme = Readme.new(github:, dir: tree.readme_dir)
      readme_html = readme.html(tree.readme)
      Doc::Overview.new(
        description: tree.summary,
        readme_html:,
        headings: readme.headings(readme_html),
        source_url: github.tree(tree.gem_dir),
        rubygems_url: "https://rubygems.org/gems/#{tree.published_name}"
      )
    end

    # Clears the registry and parses only this gem's lib globs (without the generator templates).
    # Returns the namespaces that get a page (see Namespaces.renderable).
    def parse(checkout_path)
      YARD::Registry.clear
      YARD::Logger.instance.level = Logger::ERROR
      Dir.chdir(checkout_path) do
        YARD.parse(self.class.source_files(source.lib_globs))
      end
      Namespaces.renderable(YARD::Registry.all(:class, :module))
    end

    # ── namespaces ──────────────────────────────────────────────────────────

    def namespace_doc(ns)
      file, line = primary_file(ns)
      Doc::Namespace.new(
        path: ns.path,
        name: ns.name.to_s,
        kind: ns.type.to_s,
        kind_label: KIND_LABELS[ns.type] || ns.type.to_s.capitalize,
        url: urls.page_url(ns.path),
        superclass: superclass_link(ns),
        primary_file: file,
        source_url: source_url(file, line),
        mixins: (ns.instance_mixins + ns.class_mixins).uniq.map { link_for(it, it.path) },
        summary: summary(ns)&.then { docstrings.text(it) },
        docstring_html: docstrings.html(ns.docstring.to_s),
        children: children_links(ns),
        constants: constant_docs(ns),
        class_methods: method_docs(ns, :class),
        instance_methods: method_docs(ns, :instance)
      )
    end

    def superclass_link(ns)
      return nil unless ns.is_a?(YARD::CodeObjects::ClassObject) && ns.superclass

      link_for(ns.superclass, ns.superclass.path)
    end

    # The public child namespaces, for the "Defined under namespace" section. Their labels are bare
    # names; mixins and the superclass use full paths.
    def children_links(ns)
      ns.children
        .select { it.is_a?(YARD::CodeObjects::NamespaceObject) }
        .reject { Namespaces.private?(it) }
        .sort_by(&:name)
        .map { link_for(it, it.name.to_s) }
    end

    def constant_docs(ns)
      ns.constants(inherited: false)
        .reject { Namespaces.private?(it) }
        .sort_by(&:name)
        .map { |c|
          value_html = docstrings.code_html(c.value) if c.value && !c.value.strip.empty?
          Doc::Constant.new(name: c.name.to_s, docstring_html: docstrings.html(c.docstring.to_s), value_html:)
        }
    end

    # ── methods ─────────────────────────────────────────────────────────────

    def method_docs(ns, scope)
      ns.meths(inherited: false, included: false, scope:)
        .reject { Namespaces.private?(it) }
        .sort_by { it.name.to_s }
        .map { method_doc(it) }
    end

    def method_doc(m)
      Doc::Method.new(
        name: m.name.to_s,
        scope: m.scope.to_s,
        signature: signature(m),
        anchor: urls.method_anchor(m.name, m.scope),
        url: urls.method_url(m.namespace.path, m.name, m.scope),
        source_url: source_url(m.file, m.line),
        aliases: m.aliases.map { it.name.to_s },
        docstring_html: docstrings.html(m.docstring.to_s),
        params: m.tags(:param).map { tag_doc(Doc::Method::Param, it, name: it.name.to_s) },
        returns: return_doc(m),
        raises: m.tags(:raise).map { tag_doc(Doc::Method::Raise, it) },
        examples: m.tags(:example).map { example_doc(it) }
      )
    end

    def tag_doc(struct, tag, **extra)
      types = Array(tag.types).map { Doc::Link.new(label: it, href: type_href(tag.object.namespace, it)) }
      struct.new(types:, text_html: docstrings.inline_html(tag.text), **extra)
    end

    def return_doc(m)
      tag = m.tag(:return)
      return nil if tag.nil?
      return nil if tag.types.nil? && tag.text.to_s.strip.empty?

      tag_doc(Doc::Method::Return, tag)
    end

    def example_doc(tag)
      title = tag.name.to_s.empty? ? "Example" : "Example: #{tag.name}"
      Doc::Method::Example.new(title:, code_html: docstrings.code_html(tag.text))
    end

    # YARD gives a namespace each file that reopens it, so a class that is reopened often (e.g.
    # Hanami::Action) has dozens of files. YARD's first file is where it first saw a docstring. Use
    # the file whose path matches the object's path (Ruby's file-per-class convention), else YARD's
    # first file. Returns [file, line], or nil.
    def primary_file(ns)
      want = "#{ns.path.split("::").map { underscore(it) }.join("/")}.rb"
      ns.files.find { |file, _| file.end_with?(want) } || ns.files.first
    end

    # The definition on GitHub at the built tag. YARD's file paths are relative to the checkout
    # root, so a monorepo gem's carry its subdirectory ("core/lib/rom.rb"). nil when YARD knows no
    # file.
    def source_url(file, line)
      file && github.blob(file, line:)
    end

    def underscore(str)
      str.gsub(/([A-Z]+)([A-Z][a-z])/, '\1_\2')
        .gsub(/([a-z\d])([A-Z])/, '\1_\2')
        .downcase
    end

    def signature(m)
      sig = +((m.scope == :class) ? "." : "#")
      sig << m.name.to_s
      unless m.parameters.empty?
        sig << "(#{m.parameters.map { parameter(it) }.join(", ")})"
      end
      r = m.tag(:return)
      sig << " → #{r.types.join(", ")}" if r&.types
      sig
    end

    # One parameter, with its default when present. YARD keeps keyword names with their trailing
    # colon ("force:"), so those take no "=".
    def parameter((name, default))
      return name.to_s unless default

      name.to_s.end_with?(":") ? "#{name} #{default}" : "#{name} = #{default}"
    end

    # ── nav + search ────────────────────────────────────────────────────────

    def nav_nodes(yard_namespaces)
      Namespaces.nav_nodes(yard_namespaces).map { |node|
        path = node[:ns].path
        Doc::NavNode.new(
          path:,
          label: node[:label],
          depth: node[:depth],
          url: pages.include?(path) ? urls.page_url(path) : nil
        )
      }
    end

    # The entries for the sidebar search: each namespace that gets a page, and its public constants
    # and methods. They use the same filter for private members and the same anchors as the pages,
    # so each entry's URL goes to a page and an anchor that exist.
    def search_entries(yard_namespaces)
      yard_namespaces.flat_map { |ns|
        page_url = urls.page_url(ns.path)
        entries = [
          Doc::SearchEntry.new(
            name: ns.name.to_s, context: ns.namespace.path, type: ns.type.to_s,
            url: page_url, snippet: snippet(ns)
          )
        ]

        ns.constants(inherited: false).reject { Namespaces.private?(it) }.each do |c|
          entries << Doc::SearchEntry.new(
            name: c.name.to_s, context: ns.path, type: "constant",
            url: "#{page_url}##{c.name}", snippet: snippet(c)
          )
        end

        %i[class instance].each do |scope|
          type = (scope == :class) ? "class_method" : "instance_method"
          ns.meths(inherited: false, included: false, scope:).reject { Namespaces.private?(it) }.each do |m|
            entries << Doc::SearchEntry.new(
              name: m.name.to_s, context: ns.path, type:,
              url: urls.method_url(ns.path, m.name, m.scope), snippet: snippet(m)
            )
          end
        end

        entries
      }
    end

    # The docstring's first sentence (YARD's summary) as inline HTML, for a search result. The cut
    # (see #summary) is made in the raw text, before markdown, so a backtick or a ref that is cut
    # off shows as plain text.
    def snippet(obj)
      text = summary(obj)
      text && docstrings.snippet_html(text)
    end

    # The docstring's first sentence, as raw docstring text (markdown and `{Ref}`s), truncated; nil
    # when undocumented. Both the search snippet and the page's meta description come from it.
    def summary(obj)
      text = obj.docstring.summary.to_s.strip
      return nil if text.empty?

      (text.length > SNIPPET_MAX) ? "#{text[0, SNIPPET_MAX].sub(/\s+\S*\z/, "")}…" : text
    end

    # ── linking ─────────────────────────────────────────────────────────────

    # Does the target get a page? A method or a constant is an anchor on its namespace's page, so
    # for those this checks the namespace.
    def rendered?(obj)
      owner =
        case obj
        when YARD::CodeObjects::MethodObject, YARD::CodeObjects::ConstantObject then obj.namespace
        else obj
        end
      owner.respond_to?(:path) && pages.include?(owner.path)
    end

    def url_for(obj)
      case obj
      when YARD::CodeObjects::MethodObject
        urls.method_url(obj.namespace.path, obj.name, obj.scope)
      when YARD::CodeObjects::ConstantObject
        urls.constant_url(obj.namespace.path, obj.name)
      else
        urls.page_url(obj.path)
      end
    end

    def link_for(obj, label)
      Doc::Link.new(label:, href: href_for(obj))
    end

    # Here when the target has a page in this gem, else in another catalog gem (namespaces only),
    # else nil.
    def href_for(obj)
      return url_for(obj) if !(obj.is_a?(YARD::CodeObjects::Proxy) && !obj.type) && rendered?(obj)

      other_gems.url_for(obj.path) if obj.path.match?(CONSTANT_PATH)
    rescue
      nil
    end

    # `{Ref}` cross-links in docstrings: the target's URL when it resolves to something with a page
    # (here or in another catalog gem), nil otherwise (rendered as plain text).
    def resolve_ref(ref)
      target = YARD::Registry.resolve(nil, ref, false, false) || YARD::Registry.at(ref)
      return url_for(target) if target && rendered?(target)

      other_gems.url_for(ref) if ref.match?(CONSTANT_PATH)
    rescue
      nil
    end

    # A tag type ("Dry::Types::Type", or "Part" relative to the method's namespace) that names a
    # class with a page; nil for anything else ("Array<String>", "Boolean", "nil").
    def type_href(namespace, type)
      return nil unless type.match?(CONSTANT_PATH)

      # resolve misses a class's own name from inside it, hence the `at`.
      target = YARD::Registry.resolve(namespace, type, false, false) || YARD::Registry.at(type.delete_prefix("::"))
      return url_for(target) if target && rendered?(target)

      other_gems.url_for(target&.path || type)
    rescue
      nil
    end
  end
end
