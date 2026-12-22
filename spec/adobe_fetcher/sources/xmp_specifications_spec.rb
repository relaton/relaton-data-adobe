# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe AdobeFetcher::Sources::XmpSpecifications do
  def tree(*paths)
    JSON.generate("tree" => paths.map { |p| { "path" => p } })
  end

  let(:listing) do
    tree(
      "README.md",
      "XMPSpecifications/XMPSpecificationPart1.pdf",
      "XMPSpecifications/XMPSpecificationPart2.pdf",
      "XMPSpecifications/XMPSpecificationPart3.pdf",
      "xmp_tagline.png",
    )
  end

  let(:source) do
    backend = Class.new do
      def initialize(listing)
        @listing = listing
      end

      def get(_url, **)
        @listing
      end
    end
    described_class.new(http: backend.new(listing))
  end

  it "enumerates the three parts as versioned publications" do
    entries = source.each_entry.to_a

    expect(entries.map { |e| e.to_docid.to_s }).to eq([
      "Adobe Publication xmp-specification-part-1",
      "Adobe Publication xmp-specification-part-2",
      "Adobe Publication xmp-specification-part-3",
    ])
    expect(entries.map(&:title)).to eq([
      "XMP Specification Part 1: Data Model, Serialization, and Core Properties",
      "XMP Specification Part 2: Additional Properties",
      "XMP Specification Part 3: Storage in Files",
    ])
    expect(entries.map(&:date)).to eq(%w[2012-04 2016 2020-01])
  end

  it "links the blob page and the raw copy of each part" do
    entry = source.each_entry.find { |e| e.version == "3" }

    expect(entry.web_url).to eq(
      "https://github.com/adobe/xmp-docs/blob/master/" \
      "XMPSpecifications/XMPSpecificationPart3.pdf",
    )
    expect(entry.bytes_url).to eq(
      "https://raw.githubusercontent.com/adobe/xmp-docs/master/" \
      "XMPSpecifications/XMPSpecificationPart3.pdf",
    )
    expect(entry.source_repo_path)
      .to eq("XMPSpecifications/XMPSpecificationPart3.pdf")
  end

  it "round-trips every entry through its Docid" do
    source.each_entry do |entry|
      docid = entry.to_docid
      expect(docid.id).to eq("xmp-specification-part-#{entry.version}")
      expect(docid.urn).to start_with("urn:adobe:publication:xmp-specification-part:v")
    end
  end
end
