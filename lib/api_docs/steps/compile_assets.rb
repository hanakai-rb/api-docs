# frozen_string_literal: true

require "fileutils"

module APIDocs
  module Steps
    # Writes build/api/assets/: the site kit's fonts, logos and JS bundle, the docs' own JS, and
    # docs.css compiled with Tailwind. It runs before the pages are rendered, because each page
    # names the assets by their published names, which hold a content hash (see AssetManifest). The
    # map of names goes to tmp/assets.json.
    #
    #   assets/css/docs-<hash>.css        assets/fonts/ (names kept)
    #   assets/js/<name>-<hash>.js        assets/logos/<name>-<hash>.svg
    #   assets/js/site-<hash>/app.js      (the kit's app.js and its chunks)
    #
    # - The kit's app.js imports its chunks by relative name, so the files keep their names, and the
    #   hash of the whole directory goes in the directory's name.
    # - The CSS compiles into assets/css/, next to assets/fonts/, so the kit's `url("../fonts/…")`s
    #   work unchanged. That is why the fonts keep their names.
    # - Tailwind finds the utility classes in our templates, our JS and the kit's header and footer,
    #   not in the rendered pages, so the CSS (and its hash) does not change when only the gems'
    #   docs change.
    class CompileAssets
      def initialize(
        build_dir: APIDocs.build_dir,
        assets_dir: APIDocs.root.join("assets"),
        kit: SiteKit.new,
        manifest: AssetManifest.new
      )
        @build_dir = Pathname(build_dir)
        @assets_dir = Pathname(assets_dir)
        @kit = kit
        @manifest = manifest
      end

      def call
        FileUtils.rm_rf(dest)
        FileUtils.mkdir_p(dest)
        FileUtils.cp_r(@kit.path("fonts"), dest.join("fonts"))

        paths = {}
        paths.merge!(copy_kit_js)
        static_logos.each { paths.merge!(publish("logos/#{it.basename}", it.binread)) }
        @assets_dir.glob("js/*.js").sort.each { paths.merge!(publish("js/#{it.basename}", it.binread)) }
        paths.merge!(publish("css/docs.css", compile_css))

        @manifest.write(paths)
        puts "✓ assets (#{paths.size} files with a content hash)"
      end

      private

      # The kit's logos that pages load as image files. The pages put the animated logos inline
      # (see SiteKit#animated_logo_html), so those are not published as files.
      def static_logos
        @kit.path("logos").glob("*.svg").reject { it.basename.to_s.end_with?(SiteKit::ANIMATED_LOGO_SUFFIX) }.sort
      end

      def dest = @build_dir.join("assets")

      # Writes one file under its fingerprinted name.
      # @return [Hash{String => String}] its plain path => its published path
      def publish(name, content)
        published = AssetManifest.fingerprint(name, content)
        dest.join(published).tap { FileUtils.mkdir_p(it.dirname) }.binwrite(content)
        {name => published}
      end

      # The kit's JS directory, copied whole to js/site-<hash>/.
      def copy_kit_js
        source = @kit.path("js")
        dir = "js/site-#{AssetManifest.dir_digest(source)}"
        FileUtils.mkdir_p(dest.join("js"))
        FileUtils.cp_r(source, dest.join(dir))

        source.glob("**/*").select(&:file?).sort.to_h { |file|
          name = file.relative_path_from(source).to_s
          ["js/site/#{name}", "#{dir}/#{name}"]
        }
      end

      # Compiles docs.css to its place in assets/css/ (so its relative font URLs hold), and returns
      # the CSS. #publish then writes it under its hashed name, and the unhashed file goes.
      def compile_css
        output = dest.join("css/docs.css")
        cmd = [
          "bundle", "exec", "tailwindcss",
          "-i", @assets_dir.join("css/docs.css").to_s,
          "-o", output.to_s,
          "--minify"
        ]
        puts cmd.join(" ")
        system(*cmd, exception: true)
        output.read.tap { output.delete }
      end
    end
  end
end
