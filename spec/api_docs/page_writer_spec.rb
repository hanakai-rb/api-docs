# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::PageWriter do
  def namespace(path) = instance_double(APIDocs::Doc::Namespace, path:)

  it "refuses two namespaces whose paths differ only in case, because they would share a page" do
    library = instance_double(APIDocs::Doc::Library, gem_name: "dry-types", version: "1.9",
      namespaces: [namespace("Dry::Types::JSON"), namespace("Dry::Types::Json"), namespace("Dry::Types")])

    Dir.mktmpdir do |dir|
      expect { described_class.new.call(library, out_dir: File.join(dir, "1.9"), versions: nil) }
        .to raise_error(ArgumentError, "dry-types 1.9: these namespaces would share a page: Dry::Types::JSON and Dry::Types::Json")
      expect(Dir.children(dir)).to be_empty
    end
  end
end
