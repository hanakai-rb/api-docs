# frozen_string_literal: true

RSpec.describe APIDocs::Steps::CheckLinks do
  let(:link_check) { instance_double(APIDocs::LinkCheck, call: dead, page_count: 3) }

  context "with no dead links" do
    let(:dead) { [] }

    it "says so" do
      expect { described_class.new(link_check:).call }.to output(/3 pages, no dead internal links/).to_stdout
    end
  end

  context "with dead links" do
    let(:dead) { [APIDocs::LinkCheck::Dead.new(page: "/api/index.html", url: "/api/gone/")] }

    it "lists them and fails" do
      expect {
        described_class.new(link_check:).call
      }.to raise_error(described_class::Failed, /1 dead/).and output(%r{/api/index.html → /api/gone/}).to_stderr
    end
  end
end
