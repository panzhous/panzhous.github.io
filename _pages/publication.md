---
layout: page
permalink: /publication/
title: Publication
nav: true
nav_order: 2
publication_explorer: true
---

<div class="publication-catalog">
<div class="publication-intro">
  <a href="https://scholar.google.com/citations?user={{ site.scholar_userid }}&amp;hl=en" target="_blank" rel="noopener noreferrer">Google Scholar profile</a>
  <div class="publication-legend">
    <span><sup>c</sup> Corresponding author</span>
    <span><sup>e</sup> Equal contribution</span>
  </div>
</div>

<h2 class="h5" id="featured-publications"><strong>Featured Publications</strong></h2>
<ol class="biblist">
  {% for feature in site.data.featured_publications %}
    {% assign entry = site.data.publications | where: 'id', feature.id | first %}
    {% include publication_entry.liquid paper=entry featured=feature %}
  {% endfor %}
</ol>

<div class="publication-sequence">
<h2 class="h5" id="full-publications"><strong>Full Publications ({{ site.data.publications.size }})</strong></h2>

<section class="publication-explorer" data-publication-explorer>
<div class="publication-controls" hidden>
  <div class="publication-filter-panels">
    <div class="publication-filter-dropdown" data-filter-dropdown>
      <button
        class="publication-filter-trigger"
        type="button"
        aria-haspopup="true"
        aria-expanded="false"
        aria-label="Research topic: All"
        data-filter-trigger
      >
        <span data-filter-label>All</span>
        <span class="publication-filter-chevron" aria-hidden="true"></span>
      </button>
      <div class="publication-filter-menu" role="group" aria-label="Research topic">
        <button class="publication-filter-option" type="button" data-research-line-filter="all" aria-pressed="true">All</button>
        {% for research_line in site.data.publication_taxonomy %}
          <button
            class="publication-filter-option"
            type="button"
            data-research-line-filter="{{ research_line.id }}"
            aria-pressed="false"
          >{{ research_line.label }}</button>
        {% endfor %}
      </div>
    </div>

    <div class="publication-subtopics" data-publication-subtopics hidden>
      {% for research_line in site.data.publication_taxonomy %}
        {% if research_line.subtopics.size > 0 %}
          <div
            class="publication-filter-dropdown"
            data-subtopic-group="{{ research_line.id }}"
            data-filter-dropdown
            hidden
          >
            <button
              class="publication-filter-trigger"
              type="button"
              aria-haspopup="true"
              aria-expanded="false"
              aria-label="Subtopic: All"
              data-filter-trigger
            >
              <span data-filter-label>All</span>
              <span class="publication-filter-chevron" aria-hidden="true"></span>
            </button>
            <div class="publication-filter-menu" role="group" aria-label="{{ research_line.label }} subtopics">
              <button class="publication-filter-option" type="button" data-subtopic-filter="all" aria-pressed="true">All</button>
              {% for subtopic in research_line.subtopics %}
                <button
                  class="publication-filter-option"
                  type="button"
                  data-subtopic-filter="{{ subtopic.id }}"
                  aria-pressed="false"
                >{{ subtopic.label }}</button>
              {% endfor %}
            </div>
          </div>
        {% endif %}
      {% endfor %}
    </div>
  </div>

  <div class="publication-status" aria-live="polite">
    <span data-publication-count></span>
  </div>
</div>

<div class="publication-list" data-publication-list>
{% assign years = site.data.publications | group_by: 'year' | sort: 'name' | reverse %}
{% for group in years %}
<section class="publication-year-group" data-publication-year-group data-year="{{ group.name }}" aria-labelledby="publications-{{ group.name }}">
  <h3 id="publications-{{ group.name }}" class="publication-year h4"><a id="{{ group.name }}"></a>{{ group.name }}</h3>
  <ol class="biblist">
    {% for entry in group.items %}
      {% include publication_entry.liquid paper=entry filterable=true %}
    {% endfor %}
  </ol>
</section>
{% endfor %}
</div>
</section>

<h2 class="h5" id="workshops"><strong>Workshops ({{ site.data.workshops.size }})</strong></h2>
<ol class="biblist">
  {% for entry in site.data.workshops %}
    {% include publication_entry.liquid paper=entry %}
  {% endfor %}
</ol>

<h2 class="h5" id="books-and-patents"><strong>Books and Patents ({{ site.data.books_patents.size }})</strong></h2>
<ol class="biblist">
  {% for entry in site.data.books_patents %}
    {% include publication_entry.liquid paper=entry %}
  {% endfor %}
</ol>
</div>
</div>
