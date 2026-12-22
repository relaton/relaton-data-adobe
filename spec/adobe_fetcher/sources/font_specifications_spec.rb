# frozen_string_literal: true

require "spec_helper"

RSpec.describe AdobeFetcher::Sources::FontSpecifications do
  AGL_README = <<~MD
    # Adobe Glyph List Specification
    ---

    *Document Version 2.9. Last updated August 21, 2019*

    ---

    ## 1. Introduction
  MD

  AFDKO_SPEC = <<~MD
    ---
    title: OpenType Feature File Specification
    layout: default
    ---

    OpenType™ Feature File Specification
    ---

    Document version 1.27
    Last updated 7 October 2024
  MD

  let(:table) do
    {
      "https://raw.githubusercontent.com/adobe-type-tools/agl-specification/master/README.md" => AGL_README,
      "https://raw.githubusercontent.com/adobe-type-tools/afdko/develop/docs/OpenTypeFeatureFileSpecification.md" => AFDKO_SPEC,
    }
  end

  let(:source) { described_class.new(http: AdobeFetcher::Http::Fake.new(table)) }

  it "reads each specification's version and date from the document itself" do
    entries = source.each_entry.to_a

    expect(entries.map { |e| e.to_docid.to_s }).to eq([
      "Adobe Publication adobe-glyph-list-specification-2.9",
      "Adobe Publication opentype-feature-file-specification-1.27",
    ])
    expect(entries.map(&:title)).to eq([
      "Adobe Glyph List Specification",
      "OpenType Feature File Specification",
    ])
    expect(entries.map(&:date)).to eq(%w[2019-08-21 2024-10-07])
  end

  it "links the blob page and the raw document" do
    entry = source.each_entry.first

    expect(entry.web_url).to eq(
      "https://github.com/adobe-type-tools/agl-specification/blob/master/README.md",
    )
    expect(entry.bytes_url).to eq(
      "https://raw.githubusercontent.com/adobe-type-tools/agl-specification/master/README.md",
    )
    expect(entry.source_repo_path).to eq("README.md")
  end

  it "raises when a document no longer states its version" do
    table = {
      "https://raw.githubusercontent.com/adobe-type-tools/agl-specification/master/README.md" => "# rewritten\n",
      "https://raw.githubusercontent.com/adobe-type-tools/afdko/develop/docs/OpenTypeFeatureFileSpecification.md" => AFDKO_SPEC,
    }
    source = described_class.new(http: AdobeFetcher::Http::Fake.new(table))

    expect { source.each_entry.to_a }
      .to raise_error(KeyError, /adobe-glyph-list-specification no longer states/)
  end
end
