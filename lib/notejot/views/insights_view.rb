# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Insights view with statistics
  class InsightsView < Gtk::Box
    def initialize(data_manager)
      super(orientation: :vertical, spacing: 0)

      @data_manager = data_manager

      hexpand = true
      vexpand = true
      add_css_class('insights-view')

      setup_ui
    end

    def update_view
      entries = @data_manager.get_entries
      now = Time.now

      # Entries this year
      year_count = entries.count { |e| e.date.year == now.year }
      @year_count_label.text = year_count.to_s

      # Days journaled
      unique_days = entries.map { |e| e.date.strftime('%Y-%m-%d') }.uniq.count
      @days_count_label.text = unique_days.to_s

      # Total words
      words_count = entries.sum do |e|
        e.content.split(/\s+/).reject(&:empty?).count
      end
      @words_count_label.text = words_count.to_s

      # Total entries
      @total_count_label.text = entries.count.to_s

      # Average words per entry
      avg_words = entries.empty? ? 0 : (words_count.to_f / entries.count).round
      @avg_words_label.text = avg_words.to_s

      # Current streak
      @streak_label.text = calculate_streak(entries).to_s
    end

    private

    def setup_ui
      # Header bar
      header_bar = Adw::HeaderBar.new
      header_bar.show_start_title_buttons = false
      append(header_bar)

      # Content
      content = Gtk::Box.new(:vertical, 24)
      content.margin_start = 24
      content.margin_end = 24
      content.margin_top = 24
      content.margin_bottom = 24
      content.halign = :center
      content.valign = :center
      append(content)

      title = Gtk::Label.new('Insights')
      title.add_css_class('title-1')
      content.append(title)

      # Stats grid
      grid = Gtk::Grid.new
      grid.row_spacing = 24
      grid.column_spacing = 48
      grid.halign = :center
      content.append(grid)

      # Row 1: Entries this year, Days journaled
      @year_count_label = create_stat_card(grid, 0, 0, 'Entries This Year', 'x-office-calendar-symbolic')
      @days_count_label = create_stat_card(grid, 1, 0, 'Days Journaled', 'day-symbolic')

      # Row 2: Total words, Total entries
      @words_count_label = create_stat_card(grid, 0, 1, 'Total Words', 'quote-symbolic')
      @total_count_label = create_stat_card(grid, 1, 1, 'Total Entries', 'document-text-symbolic')

      # Row 3: Average words, Streak
      @avg_words_label = create_stat_card(grid, 0, 2, 'Avg Words/Entry', 'accessories-calculator-symbolic')
      @streak_label = create_stat_card(grid, 1, 2, 'Current Streak', 'starred-symbolic')
    end

    def create_stat_card(grid, col, row, title, icon_name)
      card = Gtk::Box.new(:vertical, 8)
      card.add_css_class('card')
      card.set_size_request(180, 120)
      card.halign = :center
      card.valign = :center

      icon = Gtk::Image.new(icon_name: icon_name, pixel_size: 32)
      icon.add_css_class('accent')
      card.append(icon)

      value_label = Gtk::Label.new('0')
      value_label.add_css_class('title-1')
      card.append(value_label)

      title_label = Gtk::Label.new(title)
      title_label.add_css_class('dim-label')
      card.append(title_label)

      grid.attach(card, col, row, 1, 1)

      value_label
    end

    def calculate_streak(entries)
      return 0 if entries.empty?

      dates = entries.map { |e| e.date.strftime('%Y-%m-%d') }.uniq.sort.reverse
      return 0 if dates.empty?

      streak = 0
      today = Time.now.strftime('%Y-%m-%d')
      yesterday = (Time.now - 86_400).strftime('%Y-%m-%d')

      # Check if today or yesterday has an entry
      return 0 unless dates.first == today || dates.first == yesterday

      current_date = Date.parse(dates.first)
      dates.each do |date_str|
        date = Date.parse(date_str)
        if date == current_date
          streak += 1
          current_date -= 1
        else
          break
        end
      end

      streak
    end
  end
end
