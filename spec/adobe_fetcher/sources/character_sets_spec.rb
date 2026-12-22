# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe AdobeFetcher::Sources::CharacterSets do
  def tree(*paths)
    JSON.generate("tree" => paths.map { |p| { "path" => p } })
  end

  let(:trees) do
    {
      "adobe-latin-charsets" => tree(
        "README.md", "index.html",
        "adobe-latin-1.html", "adobe-latin-1.txt",
        "adobe-latin-3.html", "adobe-latin-3.txt",
        "adobe-latin-4.html",
        "adobe-latin-4-combined.txt",
        "adobe-latin-4-precomposed.txt",
        "adobe-latin-5.html",
        "adobe-latin-5-combined.txt",
        "adobe-latin-5-precomposed.txt",
      ),
      "adobe-cyrillic-charsets" => tree(
        "README.md", "index.html",
        "adobe-cyrillic-1.html", "adobe-cyrillic-1.txt",
        "adobe-cyrillic-3.html",
        "adobe-cyrillic-3-combined.txt",
        "adobe-cyrillic-3-precomposed.txt",
      ),
      "adobe-greek-charsets" => tree(
        "README.md", "index.html",
        "adobe-greek-1.html", "adobe-greek-1.txt",
        "adobe-greek-2.html", "adobe-greek-2.txt",
      ),
      "adobe-arabic-charsets" => tree(
        "README.md", "index.html",
        "adobe-arabic-1.txt", "adobe-arabic-1-roman.txt",
        "adobe-arabic-5.txt", "adobe-arabic-5-roman.txt",
        "documentation/USER_GUIDE.md",
      ),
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

  it "enumerates every set once, including HTML-only sets" do
    docids = source.each_entry.map { |e| e.to_docid.to_s }

    expect(docids).to eq([
      "Adobe Publication adobe-latin-1",
      "Adobe Publication adobe-latin-3",
      "Adobe Publication adobe-latin-4",
      "Adobe Publication adobe-latin-5",
      "Adobe Publication adobe-cyrillic-1",
      "Adobe Publication adobe-cyrillic-3",
      "Adobe Publication adobe-greek-1",
      "Adobe Publication adobe-greek-2",
      "Adobe Publication adobe-arabic-1",
      "Adobe Publication adobe-arabic-5",
    ])
  end

  it "carries the set names of record" do
    titles = source.each_entry.map(&:title)

    expect(titles).to include("Adobe Latin 4", "Adobe Cyrillic 3", "Adobe Greek 1",
                              "Adobe Arabic Core (AAR1)",
                              "Adobe Arabic Extended Module (AAR5)")
  end

  it "points web_url at the GitHub Pages document and bytes_url at the data file" do
    entry = source.each_entry.find { |e| e.title == "Adobe Latin 1" }

    expect(entry.web_url)
      .to eq("https://adobe-type-tools.github.io/adobe-latin-charsets/adobe-latin-1.html")
    expect(entry.bytes_url).to eq(
      "https://raw.githubusercontent.com/adobe-type-tools/" \
      "adobe-latin-charsets/master/adobe-latin-1.txt",
    )
    expect(entry.source_repo_path).to eq("adobe-latin-1.txt")
  end

  it "cites the combined data file for a set with no single .txt" do
    entry = source.each_entry.find { |e| e.title == "Adobe Latin 4" }

    expect(entry.bytes_url).to eq(
      "https://raw.githubusercontent.com/adobe-type-tools/" \
      "adobe-latin-charsets/master/adobe-latin-4-combined.txt",
    )
    expect(entry.source_repo_path).to eq("adobe-latin-4-combined.txt")
    expect(entry.web_url)
      .to eq("https://adobe-type-tools.github.io/adobe-latin-charsets/adobe-latin-4.html")
  end

  it "lands the Arabic sets on the repository's single document page" do
    entry = source.each_entry.find { |e| e.title == "Adobe Arabic Core (AAR1)" }

    expect(entry.web_url)
      .to eq("https://adobe-type-tools.github.io/adobe-arabic-charsets/index.html")
  end

  it "ignores the set variants without warning" do
    expect { source.each_entry.to_a }.not_to output.to_stderr
  end

  it "warns about an unrecognized root-level file" do
    trees["adobe-greek-charsets"] =
      tree("adobe-greek-1.html", "adobe-greek-1.txt", "adobe-greek-extra.txt")

    expect { source.each_entry.to_a }
      .to output(/Skipping unrecognized character-set file: .*adobe-greek-extra\.txt/)
      .to_stderr
  end

  it "round-trips every entry through its Docid" do
    source.each_entry do |entry|
      docid = entry.to_docid
      expect(docid.id).to eq("#{entry.slug}-#{entry.version}")
      expect(docid.urn).to start_with("urn:adobe:publication:#{entry.slug}:")
    end
  end
end
