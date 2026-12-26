# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::CheckDefoViews do
  it "passes for the real templates against the fixture kit" do
    step = described_class.new(kit: SiteKitHelpers.fixture_kit)

    expect { step.call }.to output(/✓ Defo views \(7 used by the templates/).to_stdout
  end

  it "fails, naming the attribute, when the kit's JS does not have the view" do
    Dir.mktmpdir do |dir|
      Pathname(dir).join("page.html.erb").write(%(<div data-defo-toggle-class data-defo-no-such-view></div>))
      step = described_class.new(kit: SiteKitHelpers.fixture_kit, templates_dir: dir)

      expect { step.call }.to raise_error(described_class::Failed, /no view for: data-defo-no-such-view\z/)
    end
  end
end
