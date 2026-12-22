# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe AdobeFetcher::Sources::PdfLibrarySdk do
  def tree(*paths)
    JSON.generate("tree" => paths.map { |p| { "path" => p } })
  end

  let(:listing) do
    tree(
      "docs/acrobatsdk/index.html",
      "docs/pdflsdk/ReadMe-PDFL-SDK-XXI-21.0.0.7.pdf",
      "docs/pdflsdk/ReadMe-PDFL-SDK-XXI-21.0.0.pdf",
      "docs/pdflsdk/ReadMe-PDFL-SDK-XXV-25.0.pdf",
      "docs/pdflsdk/pdfldatasheet.pdf",
      "docs/pdflsdk/pdflfaq.pdf",
      "docs/pdflsdk/pdfloverview.pdf",
      "docs/pdflsdk/pdflreadme.pdf",
      "docs/pdflsdk/newdoc.pdf",
      "docs/pdfstandards/pdfreference1.7old.pdf",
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

  it "enumerates only the PDFL SDK documents, not sibling directories" do
    docids = source.each_entry.map { |e| e.to_docid.to_s }

    expect(docids).to eq([
      "Adobe Publication pdf-library-release-notes-21.0.0.7",
      "Adobe Publication pdf-library-release-notes-21.0.0",
      "Adobe Publication pdf-library-release-notes-25.0",
      "Adobe Publication pdf-library-sdk-datasheet",
      "Adobe Publication pdf-library-sdk-faq",
      "Adobe Publication pdf-library-overview-18.0.4",
      "Adobe Publication pdf-library-sdk-read-me-18.0.4",
    ])
  end

  it "carries the cover-page citation metadata of record" do
    notes = source.each_entry.find { |e| e.version == "21.0.0.7" }
    overview = source.each_entry.find { |e| e.slug == "pdf-library-overview" }
    datasheet = source.each_entry.find { |e| e.slug == "pdf-library-sdk-datasheet" }

    expect(notes.title).to eq("Adobe PDF Library SDK Release Notes")
    expect(notes.date).to eq("2024-12-05")
    expect(overview.title).to eq("Adobe PDF Library Overview")
    expect(overview.date).to eq("2020-08")
    expect(datasheet.date).to be_nil
  end

  it "skips an unrecognized document with a warning" do
    expect { source.each_entry.to_a }
      .to output(/Skipping unrecognized PDFL SDK document: .*newdoc\.pdf/).to_stderr
  end

  it "links the blob page and the raw copy" do
    entry = source.each_entry.find { |e| e.slug == "pdf-library-sdk-faq" }

    expect(entry.web_url).to eq(
      "https://github.com/adobe/dc-acrobat-sdk-docs/blob/master/docs/pdflsdk/pdflfaq.pdf",
    )
    expect(entry.bytes_url).to eq(
      "https://raw.githubusercontent.com/adobe/dc-acrobat-sdk-docs/master/docs/pdflsdk/pdflfaq.pdf",
    )
    expect(entry.source_repo_path).to eq("docs/pdflsdk/pdflfaq.pdf")
  end
end
