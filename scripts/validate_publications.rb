#!/usr/bin/env ruby

require "yaml"
require "nokogiri"
require "uri"

ROOT = File.expand_path("..", __dir__)

def data(name)
  rows = YAML.safe_load_file(File.join(ROOT, "_data", "#{name}.yml"))
  abort "#{name}.yml must contain a list of records" unless rows.is_a?(Array) && rows.all?(Hash)
  rows
end

def valid_url?(url)
  return false unless url.is_a?(String) && !url.empty?

  uri = URI.parse(url)
  return !uri.host.to_s.empty? if uri.is_a?(URI::HTTP)
  return false unless url.start_with?("../assets/", "/assets/")

  path = URI::DEFAULT_PARSER.unescape(uri.path).sub(%r{\A(?:\.\.)?/}, "")
  file = File.expand_path(path, ROOT)
  file.start_with?(File.join(ROOT, "assets/")) && File.file?(file)
rescue URI::InvalidURIError, ArgumentError
  false
end

def anchor(row)
  row.fetch("anchor", row["id"])
end

def normalized(text)
  text.to_s.gsub(/[[:space:]]+/, " ").strip
end

papers = data("publications")
featured = data("featured_publications")
workshops = data("workshops")
books = data("books_patents")
records = papers + workshops + books
topics = data("publication_taxonomy").to_h { |line| [line.fetch("id"), line.fetch("subtopics").map { |s| s.fetch("id") }] }
by_id = records.to_h { |row| [row["id"], row] }
errors = []

featured_ids = featured.map { |item| item["id"] }
errors << "Duplicate featured publications" unless featured_ids.uniq == featured_ids
featured.each do |item|
  id = item["id"]
  paper = papers.find { |p| p["id"] == id }
  unless paper
    errors << "#{id}: missing Full Publications entry for Featured"
    next
  end
  unless item["links"].is_a?(Array) && (item["links"] - paper.fetch("links", {}).keys).empty?
    errors << "#{id}: unknown featured link"
  end
  errors << "#{id}: missing featured highlight" if normalized(item["highlight_html"]).empty?
  errors << "#{id}: missing Scholar ID" if normalized(item["scholar_id"]).empty?
  errors << "#{id}: missing citation badge" unless valid_url?("/assets/img/scholar-citations/#{item['badge']}.svg")
end

{ "Full Publications" => [papers, %w[conference journal]], "Workshops" => [workshops, %w[workshop]],
  "Books and Patents" => [books, %w[chapter patent]] }.each do |section, (rows, types)|
  errors << "#{section}: empty list" if rows.empty?
  rows.each do |row|
    id = row["id"] || row["title"]
    type = row["type"]
    errors << "#{id}: wrong type for #{section}" unless types.include?(type)
    %w[id title venue].each do |key|
      errors << "#{id}: missing #{key}" if normalized(row[key]).empty?
    end
    errors << "#{id}: invalid year" unless row["year"].is_a?(Integer) && row["year"].between?(1000, 9999)
    authors = row["authors"]
    unless authors.is_a?(Array) && authors.count("Pan Zhou") == 1 && authors.all? { |a| a.is_a?(String) && !a.strip.empty? }
      errors << "#{id}: check author list"
      next
    end
    %w[corresponding equal].each do |role|
      names = row.fetch(role, [])
      errors << "#{id}: invalid #{role} authors" unless names.is_a?(Array) && (names - authors).empty?
    end

    links = row.fetch("links", {})
    errors << "#{id}: invalid links" unless links.is_a?(Hash) && links.all? { |label, url| !normalized(label).empty? && valid_url?(url) }
    if (badge = row["badge"])
      errors << "#{id}: incomplete badge" unless valid_url?(badge["image"]) && valid_url?(badge["url"]) && !normalized(badge["alt"]).empty?
    end
    if (earlier = row["earlier_workshop"])
      errors << "#{id}: invalid workshop reference" unless valid_url?(earlier["url"]) && !normalized(earlier["name"]).empty?
    end
    if (original = row["extended_from"])
      errors << "#{id}: expected a conference paper for #{original}" unless type == "journal" && by_id.dig(original, "type") == "conference"
    end
    if type == "patent"
      errors << "#{id}: missing grant date" if normalized(row["granted"]).empty?
    end
    next if rows.equal?(books)

    statuses = type == "workshop" ? %w[published non-archival] : %w[published accepted]
    errors << "#{id}: invalid publication status" unless statuses.include?(row["status"])
    next if type == "workshop" && !row.key?("research_line")

    allowed = topics[row["research_line"]]
    if allowed.nil?
      errors << "#{id}: unknown research line"
    elsif allowed.empty? ? row.key?("subtopic") : !allowed.include?(row["subtopic"])
      errors << "#{id}: invalid subtopic for #{row['research_line']}"
    end
  end
end

records.map { |row| row["id"] }.tally.each { |id, n| errors << "duplicate ID #{id}" if n > 1 }
records.map { |row| anchor(row) }.tally.each { |key, n| errors << "duplicate anchor #{key}" if n > 1 }
records.group_by { |row| [row["title"], row["venue"], row["year"]] }.each_value do |group|
  errors << "duplicate publication #{group.first['title']}" if group.length > 1
end
abort errors.join("\n") unless errors.empty?

if ARGV.include?("--rendered")
  html = File.read(File.join(ROOT, "_site/publication/index.html"), encoding: "UTF-8")
  page = Nokogiri::HTML5(html)
  sequence = page.at_css(".publication-sequence") or abort "Missing shared numbering sequence"
  legends = page.css(".publication-legend")
  unless legends.length == 1 && legends.first.css("sup").map(&:text) == %w[c e] && page.at_css(".publication-intro .publication-legend")
    errors << "Expected one shared c/e legend above Featured Publications"
  end
  selections = page.css("#featured-publications + ol > li")
  errors << "Unexpected featured publication order" unless selections.map { |li| li["data-featured-record"] } == featured_ids
  selections.zip(featured).each do |li, item|
    next unless item

    id = item["id"]
    original = sequence.at_xpath(".//li[@data-record=$id]", nil, id: id)
    %w[title authors venue].each do |field|
      selector = ".publication-#{field}"
      shared = original&.at_css(selector)
      errors << "#{id}: inconsistent featured #{field}" unless shared && shared.inner_html == li.at_css(selector)&.inner_html
    end
    note = Nokogiri::HTML5.fragment(item["highlight_html"]).text
    errors << "#{id}: missing featured highlight" unless normalized(li.at_css(".publication-highlight")&.text) == normalized(note)
    badge = li.at_css(".scholar-citation-badge")
    unless badge && badge["href"].to_s.end_with?(":#{item['scholar_id']}") && badge.at_css("img")&.[]("src").to_s.end_with?("/#{item['badge']}.svg")
      errors << "#{id}: incorrect featured citation badge"
    end
  end
  years = papers.group_by { |paper| paper["year"] }.sort.reverse
  groups = sequence.css("[data-publication-list] > section[data-publication-year-group]")
  expected = years.map { |year, _| year.to_s }
  errors << "Unexpected publication year groups" unless groups.map { |g| g["data-year"] } == expected
  groups.each do |group|
    year = group["data-year"]
    errors << "Missing heading for #{year}" unless group.at_css("h3#publications-#{year}")
    errors << "Wrong year in #{year}" unless group.css("li").all? { |li| li["data-year"] == year }
  end

  { "full-publications" => ["[data-publication-list] .publication-item", years.flat_map(&:last)],
    "workshops" => ["#workshops + ol.biblist > li", workshops],
    "books-and-patents" => ["#books-and-patents + ol.biblist > li", books] }.each do |section, (selector, rows)|
    heading = sequence.at_css("##{section}")
    errors << "#{section}: incorrect count" unless heading&.text&.include?("(#{rows.size})")
    entries = sequence.css(selector)
    errors << "#{section}: incorrect entries or order" unless entries.map { |li| li["data-record"] } == rows.map { |r| r["id"] }
  end
  entries = sequence.css("ol.biblist > li")
  errors << "Unexpected number of items in sequence" unless entries.length == records.length
  errors << "Invalid list structure" if sequence.css("ol.biblist > :not(li)").any?
  entries.each do |li|
    id = li["data-record"]
    row = by_id.fetch(id)
    errors << "#{id}: wrong anchor" unless li["id"] == anchor(row)
    errors << "#{id}: wrong title" unless normalized(li.at_css(".publication-title")&.text) == normalized(row["title"])
    if row["highlight_html"]
      note = Nokogiri::HTML5.fragment(row["highlight_html"]).text
      errors << "#{id}: missing highlight" unless normalized(li.at_css(".publication-highlight")&.text) == normalized(note)
    end
    li.css("a").each do |link|
      url = link["href"].to_s
      valid = url.start_with?("#") ? page.at_xpath("//*[@id=$id]", nil, id: url.delete_prefix("#")) : valid_url?(url)
      errors << "#{id}: broken link #{url}" unless valid
    end
  end
  abort errors.join("\n") unless errors.empty?
  puts "Verified #{featured.size} featured entries against Full Publications and one shared c/e legend."
  puts "Verified #{entries.size} rendered records in one sequence (#{years.size} publication years)."
end

puts "Validated #{papers.size} full publications, #{workshops.size} workshops, #{books.size} books and patents."
