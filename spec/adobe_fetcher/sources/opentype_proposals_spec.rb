# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe AdobeFetcher::Sources::OpenTypeProposals do
  def tree(*paths)
    JSON.generate("tree" => paths.map { |p| { "path" => p } })
  end

  CONDITIONS_MD = <<~MD
    ---
    title: "Two issues with GSUB/GPOS conditions"
    date: August 8, 2023
    output:
      pdf_document:
    ---
  MD

  VARCHINT_MD = <<~MD
    ---
    title: "VARC Hint Guidance for CFF2"
    date: April 2024
    author: "Skef Iterum (Adobe Inc., siterum@adobe.com)"
    ---
  MD

  MD_ONLY_MD = <<~MD
    ---
    title: "Two varComponent questions"
    date: "September 5, 2023"
    ---
  MD

  WORKING_NOTE_MD = <<~MD
    # A note without front matter
  MD

  UNTITLED_MD = <<~MD
    ---
    date: August 8, 2023
    ---
  MD

  RAW = "https://raw.githubusercontent.com/adobe-type-tools/opentype-spec-drafts/main"

  let(:listing) do
    tree(
      "README.md", "LICENSE.txt", "Makefile", "cond_fig1.svg",
      "conditions.md", "conditions.pdf",
      "varchintguide.md", "varchintguide.pdf",
      "md_only_proposal.md",
      "working_note.md",
      "WG03_new_feat_var.pdf",
      "WG03_checksum_opt_out.pdf",
      "WG03_checksum_opt_out.docx",
    )
  end

  let(:table) do
    {
      "https://api.github.com/repos/adobe-type-tools/opentype-spec-drafts/git/trees/main?recursive=1" => listing,
      "#{RAW}/conditions.md" => CONDITIONS_MD,
      "#{RAW}/varchintguide.md" => VARCHINT_MD,
      "#{RAW}/md_only_proposal.md" => MD_ONLY_MD,
      "#{RAW}/working_note.md" => WORKING_NOTE_MD,
    }
  end

  let(:source) { described_class.new(http: AdobeFetcher::Http::Fake.new(table)) }

  it "yields each Markdown proposal with its front-matter title and date" do
    entries = source.each_entry.to_a

    expect(entries.map { |e| e.to_docid.to_s }).to eq([
      "Adobe Publication conditions",
      "Adobe Publication md-only-proposal",
      "Adobe Publication varchintguide",
      "Adobe Publication opting-out-of-header-checksums",
    ])
    expect(entries.map(&:title)).to eq([
      "Two issues with GSUB/GPOS conditions",
      "Two varComponent questions",
      "VARC Hint Guidance for CFF2",
      "Opting Out of Header Checksums",
    ])
    expect(entries.map(&:date)).to eq(%w[2023-08-08 2023-09-05 2024-04 2024-01])
  end

  it "prefers the rendered PDF as the bytes, falling back to the Markdown" do
    with_pdf = source.each_entry.find { |e| e.slug == "conditions" }
    md_only = source.each_entry.find { |e| e.slug == "md-only-proposal" }

    expect(with_pdf.bytes_url).to eq("#{RAW}/conditions.pdf")
    expect(with_pdf.web_url).to eq(
      "https://github.com/adobe-type-tools/opentype-spec-drafts/blob/main/conditions.pdf",
    )
    expect(with_pdf.source_repo_path).to eq("conditions.pdf")
    expect(md_only.bytes_url).to eq("#{RAW}/md_only_proposal.md")
  end

  it "cites the PDF-only WG3 submission with its cover metadata" do
    entry = source.each_entry.find { |e| e.slug == "opting-out-of-header-checksums" }

    expect(entry.bytes_url).to eq("#{RAW}/WG03_checksum_opt_out.pdf")
    expect(entry.source_repo_path).to eq("WG03_checksum_opt_out.pdf")
  end

  it "skips a byte-identical copy of a rendered proposal" do
    slugs = source.each_entry.map(&:slug)

    expect(slugs).not_to include("wg03-new-feat-var")
  end

  it "skips a working note with no front matter, with a warning" do
    expect { source.each_entry.to_a }
      .to output(/Skipping working note with no front matter: working_note\.md/)
      .to_stderr
  end

  it "warns about an unrecognized PDF-only submission" do
    extra_listing = tree("conditions.md", "conditions.pdf", "unlisted.pdf")
    extra_table = {
      "https://api.github.com/repos/adobe-type-tools/opentype-spec-drafts/git/trees/main?recursive=1" => extra_listing,
      "#{RAW}/conditions.md" => CONDITIONS_MD,
    }
    source = described_class.new(http: AdobeFetcher::Http::Fake.new(extra_table))

    expect { source.each_entry.to_a }
      .to output(/Skipping unrecognized PDF proposal: unlisted\.pdf/).to_stderr
  end

  it "raises when a Markdown proposal's front matter carries no title to cite" do
    untitled_listing = tree("untitled.md")
    untitled_table = {
      "https://api.github.com/repos/adobe-type-tools/opentype-spec-drafts/git/trees/main?recursive=1" => untitled_listing,
      "#{RAW}/untitled.md" => UNTITLED_MD,
    }
    source = described_class.new(http: AdobeFetcher::Http::Fake.new(untitled_table))

    expect { source.each_entry.to_a }
      .to raise_error(KeyError, /untitled\.md carries no front-matter title/)
  end
end
