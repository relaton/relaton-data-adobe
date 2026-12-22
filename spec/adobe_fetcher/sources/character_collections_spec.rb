# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe AdobeFetcher::Sources::CharacterCollections do
  def tree(*paths)
    JSON.generate("tree" => paths.map { |p| { "path" => p } })
  end

  let(:trees) do
    {
      "Adobe-Japan1" => tree(
        "5031.JapaneseOCF.pdf", "5097.Adobe-Japan2-0.pdf",
        "Adobe-Japan1-7.pdf", "aj17-radical-stroke.pdf", "README.md",
      ),
      "Adobe-KR" => tree(
        "5093.Adobe-Korea1-2.pdf", "Adobe-KR-9.pdf",
        "ArchaicHangul161-Bold.pdf",
      ),
      "Adobe-GB1" => tree("Adobe-GB1-6.pdf"),
      "Adobe-CNS1" => tree("Adobe-CNS1-7.pdf"),
      "Adobe-Manga1" => tree("Adobe-Manga1-0.pdf"),
    }
  end

  let(:source) do
    backend = Class.new do
      def initialize(trees)
        @trees = trees
      end

      def get(url, **)
        @trees.fetch(url[%r{adobe-type-tools/([^/]+)/}, 1])
      end
    end
    described_class.new(http: backend.new(trees))
  end

  it "enumerates the technical notes of the character-collection repos" do
    entries = source.each_entry.select(&:number)

    expect(entries.map(&:number)).to eq(%w[5031 5097 5093])
    expect(entries.map { |e| e.to_docid.to_s })
      .to eq(["Adobe TN 5031", "Adobe TN 5097", "Adobe TN 5093"])
  end

  it "enumerates the character-collection specifications as publications" do
    entries = source.each_entry.reject(&:number)

    expect(entries.map { |e| e.to_docid.to_s }).to eq([
      "Adobe Publication adobe-japan1-7",
      "Adobe Publication adobe-kr-9",
      "Adobe Publication adobe-gb1-6",
      "Adobe Publication adobe-cns1-7",
      "Adobe Publication adobe-manga1-0",
    ])
    expect(entries.map(&:title)).to include(
      "Adobe-CNS1-7 Character Collection for CID-Keyed Fonts",
    )
  end

  it "carries the citation metadata of the two requested notes" do
    korea = source.each_entry.find { |e| e.number == "5093" }
    japan2 = source.each_entry.find { |e| e.number == "5097" }

    expect(korea.title).to eq("The Adobe-Korea1-2 Character Collection")
    expect(korea.date).to eq("2012-01-12")
    expect(japan2.date).to eq("2003-05-27")
    expect(japan2.title)
      .to eq("Adobe-Japan2-0 Character Collection for CID-Keyed Fonts")
  end

  it "skips the companion artwork files with a warning" do
    expect { source.each_entry.to_a }
      .to output(/aj17-radical-stroke\.pdf/).to_stderr
  end

  it "points bytes_url at the raw copy and web_url at the blob page" do
    entry = source.each_entry.find { |e| e.number == "5093" }

    expect(entry.bytes_url)
      .to eq("https://raw.githubusercontent.com/adobe-type-tools/Adobe-KR/" \
             "master/5093.Adobe-Korea1-2.pdf")
    expect(entry.web_url)
      .to eq("https://github.com/adobe-type-tools/Adobe-KR/blob/master/" \
             "5093.Adobe-Korea1-2.pdf")
    expect(entry.source_repo_path).to eq("5093.Adobe-Korea1-2.pdf")
  end

  it "round-trips every entry through its Docid" do
    source.each_entry do |entry|
      docid = entry.to_docid
      expect(docid.id).not_to be_empty
      expect(docid.urn).to start_with("urn:adobe:")
    end
  end
end
