# frozen_string_literal: true

require "yard"

module APIDocs
  class Extractor
    # Decides which namespaces get pages and sidebar rows, and collapses "pass-through" modules
    # (e.g. the empty `Dry` above `Dry::Inflector`).
    #
    # A module is *collapsible* if it has no public methods or constants of its own and holds child
    # namespaces. Classes are not collapsed: an empty class, such as a custom error, is still part
    # of the API.
    module Namespaces
      module_function

      def private?(obj)
        return true if obj.respond_to?(:visibility) && obj.visibility != :public

        api = obj.tag(:api)
        !!(api && api.text.to_s.strip == "private")
      end

      def own_methods?(ns)
        ns.meths(inherited: false, included: false).any? { !private?(it) }
      end

      # A `VERSION` constant does not count, so a module whose only public constant is its version
      # string can still collapse.
      def own_constants?(ns)
        ns.constants(inherited: false).any? { !private?(it) && it.name != :VERSION }
      end

      def documented?(ns)
        own_methods?(ns) || own_constants?(ns) || !ns.docstring.to_s.strip.empty?
      end

      # A docstring does not stop a module from collapsing: often the docstring was meant for
      # something else.
      def collapsible?(ns)
        ns.type == :module &&
          !own_methods?(ns) &&
          !own_constants?(ns) &&
          ns.children.any? { it.is_a?(YARD::CodeObjects::NamespaceObject) }
      end

      # The namespaces that get a page and a sidebar row: all but the private, the collapsible and
      # Ruby's own.
      def renderable(all)
        all.reject { it.is_a?(YARD::CodeObjects::Proxy) || private?(it) || collapsible?(it) || ruby_core?(it) }
      end

      # The top-level constants a bare Ruby defines (Object, String, Kernel, Comparable, …), read
      # from a `ruby --disable-gems` process: this process has loaded gems, so its own
      # Object.constants would include Dry, Hanami and the like.
      def ruby_core_constants
        @ruby_core_constants ||= IO.popen(
          [RbConfig.ruby, "--disable-gems", "-e", "puts Object.constants"], &:read
        ).split.to_set.freeze
      end

      # Whether the namespace is, or sits under, a top-level Ruby core class or module. A gem that
      # reopens one (hanami-view adds methods to String, Object and Numeric) does not own it, so it
      # gets no page, nav row or search entry.
      def ruby_core?(ns)
        top = ancestor_chain(ns).first || ns
        ruby_core_constants.include?(top.name.to_s)
      end

      # The full ancestor chain, outermost first (excludes the top-level root).
      def ancestor_chain(ns)
        chain = []
        cur = ns.namespace
        while cur && !cur.root?
          chain.unshift(cur)
          cur = cur.namespace
        end
        chain
      end

      # The sidebar tree as [{ns:, depth:, label:}] rows, in pre-order. The rows are the renderable
      # namespaces and the collapsible modules above them (headings with no page). A chain of
      # modules with one child each merges into one row with a joined path: a lone `Dry` above
      # `Dry::Inflector` becomes the root `Dry::Inflector`. A module with more than one child (e.g.
      # `Hanami::Extensions`) stays a heading above them.
      def nav_nodes(renderable_namespaces)
        pages = renderable_namespaces.map(&:path).to_set

        # The namespaces that get a row: the renderable ones, and the collapsible modules above
        # them. A collapsible module gets a row only when it is above a renderable one.
        rows = {}
        renderable_namespaces.each do |ns|
          rows[ns.path] = ns
          ancestor_chain(ns).each { |a| rows[a.path] = a if collapsible?(a) }
        end

        # Link each row to its nearest ancestor that has a row. A module between them (a private
        # one, which has no row) goes into the child's label.
        tree = rows.transform_values do |ns|
          {ns:, page: pages.include?(ns.path), label: ns.name.to_s, children: []}
        end
        roots = []
        rows.each_value do |ns|
          node = tree[ns.path]
          parent = ancestor_chain(ns).rfind { rows.key?(it.path) }
          if parent
            node[:label] = ns.path.delete_prefix("#{parent.path}::")
            tree[parent.path][:children] << node
          else
            node[:label] = ns.path
            roots << node
          end
        end

        out = []
        sort_rows(roots).each { |node| emit_row(node, 0, "", out) }
        out
      end

      def sort_rows(nodes) = nodes.sort_by { it[:ns].path.split("::") }

      # Emit a row (pre-order), merging a page-less container that has a single child into that
      # child by joining their labels; branch points and pages get their own row.
      def emit_row(node, depth, prefix, out)
        label = "#{prefix}#{node[:label]}"
        if !node[:page] && node[:children].size == 1
          emit_row(node[:children].first, depth, "#{label}::", out)
        else
          out << {ns: node[:ns], depth:, label:}
          sort_rows(node[:children]).each { |child| emit_row(child, depth + 1, "", out) }
        end
      end
    end
  end
end
